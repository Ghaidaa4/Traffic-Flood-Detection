% run_all.m - Member 3 (level detector, integration, ROC). Rebuilds every number and figure
% of this part from the raw data, with no manual step.   Run from this folder:   run_all
% Inputs : data/raw/<session>/netlog.csv  (raw, never edited). The Red Team keys are hard-coded below.
% Outputs: out/ (tables .csv, figures .png, log run_all_log.txt)
clear; clc; close all;
addpath('functions');
if ~exist('out', 'dir'), mkdir('out'); end
diary off; if exist('out/run_all_log.txt', 'file'), delete('out/run_all_log.txt'); end
diary('out/run_all_log.txt');
try, set(0, 'defaultfigurevisible', 'off'); catch, end

% ---------------- frozen detector settings (chosen from the quiet baseline, never from a key) ----------------
K = 6;        % alarm threshold = median + K * robust sigma of the smoothed rate
W = 5;        % smoothing window, seconds (causal moving average)
GAP = 10;     % merge alarms closer than GAP seconds
MINLEN = 10;  % drop events shorter than MINLEN seconds
sessions = {'session1', 'session2'};
STEPS = [1 2 5 10];                 % sampling steps for the integration convergence study (s)

% ---------------- Red Team keys, HARD-CODED (start_s, end_s = seconds since the first log row) ----------------
KEYS.session1 = [ 271.0  430.0;
                  538.0  584.0;
                  793.0  995.0;
                 1210.0 1341.0;
                 1672.0 1814.0;
                 2117.0 2231.0 ];
KEYS.session2 = [ 207.0  321.0;
                  560.0  961.0;
                 1158.0 1282.0;
                 1458.0 1579.0;
                 1758.0 1799.0;
                 2055.0 2119.0 ];

fprintf('run_all started. Octave %s\n\n', version());
fprintf('=== 0. Hand checks ===\n');
test_functions;

summary = {};                       % rows: session, floods, detected, false alarms, FA/h, median delay, AUC

for s = 1:numel(sessions)
  SESSION = sessions{s};
  fprintf('\n=== %s ===\n', upper(SESSION));
  rawf = ['data/raw/' SESSION '/netlog.csv'];
  if ~exist(rawf, 'file'), fprintf('No raw file %s: session skipped.\n', rawf); continue; end

  % ---- load and check (Lecture 1: time x 4 counter matrix) ----
  D = dlmread(rawf, ',', 1, 1);     % skip header row and ISO-time column
  t = D(:,2);  C = D(:,3:6);        % elapsed_s ; sent, recv, pkts sent, pkts recv
  tot = C(:,1) + C(:,2);            % total bytes, cumulative
  dt = diff(t);
  fprintf('rows %d, duration %.1f s, step min/median/max %.3f/%.3f/%.3f s, monotone counters: %d\n', ...
          rows(D), t(end), min(dt), median(dt), max(dt), all(all(diff(C) >= 0)));

  % ---- rates (Lecture 7: backward difference) and level detector ----
  rate = diff(tot) ./ dt;  tr = t(2:end);
  [alarm, score, thr] = detect_level(rate, K, W);
  ev = events_from_alarm(alarm, tr, GAP, MINLEN);
  fprintf('threshold %.0f B/s; %d events detected\n', thr, rows(ev));

  % ---- detections table (volume = exact counter difference) ----
  det = zeros(rows(ev), 5);
  for i = 1:rows(ev)
    ia = find(tr >= ev(i,1), 1);  ib = find(tr <= ev(i,2), 1, 'last');
    det(i,:) = [ev(i,1) ev(i,2) ev(i,2)-ev(i,1) (tot(ib+1)-tot(ia))/1e6 max(rate(ia:ib))/1e6];
  end
  fid = fopen(['out/' SESSION '_detections.csv'], 'w');
  fprintf(fid, 'start_s,end_s,duration_s,volume_MB,peak_MBps\n');
  fprintf(fid, '%.1f,%.1f,%.1f,%.2f,%.2f\n', det');  fclose(fid);
  dlmwrite(['out/' SESSION '_score.csv'], [tr score], ',', 'precision', '%.3f');

  % ---- figure 1: rate, threshold, detected events ----
  try
    figure; plot(tr, rate/1e6, 'Color', [0.7 0.7 0.7]); hold on; plot(tr, score/1e6, 'b');
    plot([tr(1) tr(end)], [thr thr]/1e6, 'r--');
    for i = 1:rows(ev), plot(ev(i,:), [0 0], 'g', 'LineWidth', 4); end
    xlabel('time since first row (s)'); ylabel('rate (MB/s)'); legend('1 s rate', 'smoothed', 'threshold', 'detected', 'Location', 'northeast');
    title(['Level detector, ' SESSION]); print(['out/fig_rate_' SESSION '.png'], '-dpng'); close;
  catch err, fprintf('(figure skipped: %s)\n', err.message); end

  % ---- everything below needs the Red Team key ----
  key = KEYS.(SESSION);             % hard-coded key (no file to read)
  T_hours = tr(end) / 3600;

  % ---- incident table, delays, false alarms (all detections overlapping a flood count as hits) ----
  hit = false(rows(det), 1);  delays = nan(rows(key), 1);
  fid = fopen(['out/' SESSION '_incident_table.csv'], 'w');
  fprintf(fid, 'flood,key_start_s,key_end_s,n_detections,first_detected_s,delay_s,volume_MB,peak_MBps\n');
  for i = 1:rows(key)
    j = find(det(:,1) <= key(i,2) & det(:,2) >= key(i,1));
    if isempty(j)
      fprintf('Flood %d (%.0f-%.0f s): MISSED\n', i, key(i,1), key(i,2));
      fprintf(fid, '%d,%.0f,%.0f,0,,,,\n', i, key(i,1), key(i,2));
    else
      hit(j) = true;  delays(i) = det(j(1),1) - key(i,1);
      fprintf('Flood %d (%.0f-%.0f s): %d detection(s), first at %.0f s, delay %+.1f s, volume %.1f MB\n', ...
              i, key(i,1), key(i,2), numel(j), det(j(1),1), delays(i), sum(det(j,4)));
      fprintf(fid, '%d,%.0f,%.0f,%d,%.0f,%.1f,%.2f,%.2f\n', i, key(i,1), key(i,2), numel(j), det(j(1),1), delays(i), sum(det(j,4)), max(det(j,5)));
    end
  end
  fclose(fid);
  nfound = sum(~isnan(delays));  nfa = sum(~hit);  mdel = median(delays(~isnan(delays)));
  fprintf('Detected %d of %d floods; false-alarm events: %d = %.1f per hour; median delay %+.1f s\n', ...
          nfound, rows(key), nfa, nfa/T_hours, mdel);

  % ---- per-second ROC and AUC by the trapezoid rule (Lecture 6) ----
  truth = false(size(tr));
  for i = 1:rows(key), truth(tr > key(i,1) & tr <= key(i,2)) = true; end
  [fpr, tpr, auc] = roc_curve(score, truth);
  fprintf('Level detector AUC (per second) = %.4f   (flood seconds: %d of %d)\n', auc, sum(truth), numel(truth));
  dlmwrite(['out/' SESSION '_roc.csv'], [fpr tpr], ',', 'precision', '%.6f');
  try
    figure; plot(fpr, tpr, 'b'); hold on; plot([0 1], [0 1], 'k:'); grid on;
    xlabel('false positive rate (per second)'); ylabel('true positive rate (per second)');
    title(sprintf('ROC, level detector, %s (AUC %.3f)', SESSION, auc)); print(['out/fig_roc_' SESSION '.png'], '-dpng'); close;
  catch err, fprintf('(figure skipped: %s)\n', err.message); end

  % ---- reconciliation: integrated rate vs exact counter difference (Lecture 6; 1 s grid, Lecture 4-5) ----
  tg = (0:floor(t(end)))';  Cg = interp1(t, tot, tg, 'linear');   % linear keeps the counter monotone
  rg = diff(Cg);  trg = tg(2:end);
  fid = fopen(['out/' SESSION '_reconcile.csv'], 'w');
  fprintf(fid, 'flood,exact_MB,trapz_MB,trapz_err_pct,simpson_MB,simpson_err_pct\n');
  fprintf('Reconciliation (1 s grid):\nflood  exact_MB   trapz_MB  err_%%   simpson_MB  err_%%\n');
  for i = 1:rows(key)
    ia = find(trg >= key(i,1), 1);  ib = find(trg <= key(i,2), 1, 'last');
    if isempty(ia) || isempty(ib) || ib - ia < 2, continue; end
    ex = Cg(ib+1) - Cg(ia+1);  Vt = trapz(trg(ia:ib), rg(ia:ib));  Vs = simpson(trg(ia:ib), rg(ia:ib));
    fprintf('%4d  %9.2f  %9.2f  %6.3f  %9.2f  %6.3f\n', i, ex/1e6, Vt/1e6, 100*(Vt-ex)/ex, Vs/1e6, 100*(Vs-ex)/ex);
    fprintf(fid, '%d,%.2f,%.2f,%.4f,%.2f,%.4f\n', i, ex/1e6, Vt/1e6, 100*(Vt-ex)/ex, Vs/1e6, 100*(Vs-ex)/ex);
  end
  fclose(fid);

  % ---- convergence study: coarser sampling step h, trapezoid and Simpson volume error ----
  fid = fopen(['out/' SESSION '_convergence.csv'], 'w');
  fprintf(fid, 'flood,step_s,trapz_err_pct,simpson_err_pct\n');
  fprintf('Convergence study (error of integrated volume vs sampling step h):\nflood  h_s  trapz_err_%%  simpson_err_%%\n');
  for i = 1:rows(key)
    for h = STEPS
      th = (ceil(key(i,1)):h:floor(key(i,2)))';
      if numel(th) < 4, continue; end
      Ch = interp1(t, tot, [th(1); th], 'linear');  rh = diff(Ch) / h;   % backward-difference rate at step h
      ex = Ch(end) - Ch(2);                                              % exact bytes from th(1) to th(end)
      Vt = trapz(th, rh);  Vs = simpson(th, rh);
      fprintf('%4d  %3d  %9.3f  %11.3f\n', i, h, 100*(Vt-ex)/ex, 100*(Vs-ex)/ex);
      fprintf(fid, '%d,%d,%.4f,%.4f\n', i, h, 100*(Vt-ex)/ex, 100*(Vs-ex)/ex);
    end
  end
  fclose(fid);

  summary(end+1,:) = {SESSION, rows(key), nfound, nfa, nfa/T_hours, mdel, auc};
end

% ---------------- summary over sessions ----------------
if ~isempty(summary)
  fid = fopen('out/summary.csv', 'w');
  fprintf(fid, 'session,floods,detected,false_alarm_events,false_alarms_per_hour,median_delay_s,AUC_per_second\n');
  fprintf('\n=== Summary ===\nsession   floods detected falsealarms FA/hour medianDelay_s AUC\n');
  for i = 1:rows(summary)
    fprintf(fid, '%s,%d,%d,%d,%.2f,%.1f,%.4f\n', summary{i,:});
    fprintf('%-9s %6d %8d %11d %7.2f %13.1f %6.4f\n', summary{i,:});
  end
  fclose(fid);
end
fprintf('\nrun_all finished. Results are in the out/ folder.\n');
diary off;
