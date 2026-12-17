% RUN_ALL  Octave engine, BSCS 3330 Mission B (Team 2).
% Rebuilds the Octave results from the raw logs with one command.
% Run from the project folder (the one holding session1/, session2/, octave/):
%     run_all
% Reads   : session1/netlog.csv, session2/netlog.csv, sessionN/key.csv,
%           python/thresholds.json (detector settings frozen after Session 0)
% Writes  : results/octave_results.csv (compared with Python by run_all.py)
%           figures/octave_sessionN_roc.png
clear; clc;
addpath(fullfile(pwd, 'octave'));          % put this folder first on the path
thr = jsondecode(fileread(fullfile('python', 'thresholds.json')));
mu = thr.pca_mu(:)';  sd = thr.pca_sd(:)';  V = thr.pca_V;  k = thr.pca_k;
gap = thr.merge_gap_s;  minlen = thr.min_len_s;
if ~exist('results', 'dir'), mkdir('results'); end
if ~exist('figures', 'dir'), mkdir('figures'); end
out = cell(0, 2);                          % rows: {name, value}

for sn = 1:2
  name = sprintf('session%d', sn);
  f = fullfile(name, 'netlog.csv');
  if ~exist(f, 'file'), continue; end
  fprintf('--- %s\n', name);
  [t, C, t0s] = read_log(f);
  out(end+1, :) = {[name '.rows'], numel(t)};
  out(end+1, :) = {[name '.duration_s'], t(end)};

  % Lectures 4-5: a cumulative counter must never go backwards
  m = {'linear', 'spline', 'pchip'};
  for i = 1:3
    [~, Gf] = resample_counters(t, C, 0.1, m{i});
    d = diff(Gf);
    out(end+1, :) = {[name '.monotonicity.' m{i} '.negative_steps'], sum(d(:) < 0)};
    fprintf('%-7s negative steps on a 0.1 s grid: %d\n', m{i}, sum(d(:) < 0));
  end
  [tg, G] = resample_counters(t, C, thr.grid_step_s, thr.interp_method);

  % Lecture 7: simulated 32-bit wrap and its repair
  c  = (G(:, 2) - G(1, 2)) + (2^32 - 50e6);
  cw = mod(c, 2^32);  cu = unwrap32(cw);
  out(end+1, :) = {[name '.wrap.wraps_found'], sum(diff(cw) < 0)};
  out(end+1, :) = {[name '.wrap.max_rate_error_after_repair_Bps'], max(abs(diff(cu) - diff(c)))};

  % The three detectors, with the frozen settings
  [L, onL] = detect_level(G, thr.level_on_mbps, thr.level_off_mbps);
  [S, onS] = detect_slope(G, thr.slope_on_mbps_per_s, thr.level_off_mbps, ...
                          thr.slope_smooth_s, thr.slope_latch_s);
  P = pca_residual(G, mu, sd, V, k);
  ev = {alarm_events(onL, tg, gap, minlen), alarm_events(onS, tg, gap, minlen), ...
        alarm_events(P > thr.pca_on, tg, gap, minlen)};
  dn = {'level', 'slope', 'pca'};  sc = {L, S, P};
  for j = 1:3
    out(end+1, :) = {[name '.events_found.' dn{j}], rows(ev{j})};
  end
  fprintf('events found: level %d, slope %d, pca %d\n', rows(ev{1}), rows(ev{2}), rows(ev{3}));

  % Scoring against the Red Team key (Lecture 6: AUC by the trapezoid rule)
  kf = fullfile(name, 'key.csv');
  if exist(kf, 'file')
    K = read_key(kf, t0s);
    lab = false(size(tg));
    for i = 1:rows(K), lab = lab | (tg >= K(i, 1) & tg <= K(i, 2)); end
    figure('visible', 'off');  hold on;
    for j = 1:3
      [fpr, tpr, auc] = roc_auc(sc{j}, lab);
      out(end+1, :) = {[name '.auc.' dn{j}], auc};
      fa = 0;
      for e = 1:rows(ev{j})
        a = tg(ev{j}(e, 1));  b = tg(ev{j}(e, 2));
        if ~any(b >= K(:, 1) & a <= K(:, 2)), fa = fa + 1; end
      end
      out(end+1, :) = {[name '.false_alarms_per_hour.' dn{j}], round(100 * fa / (tg(end) / 3600)) / 100};
      plot(fpr, tpr);
      fprintf('AUC %-5s = %.4f   false alarms per hour = %.2f\n', dn{j}, auc, fa / (tg(end) / 3600));
    end
    plot([0 1], [0 1], 'k:');  xlabel('False positive rate');  ylabel('True positive rate');
    legend('level', 'slope', 'pca', 'location', 'southeast');  title(['ROC, ' name ' (Octave)']);
    try
      print(fullfile('figures', ['octave_' name '_roc.png']), '-dpng');
    catch
      fprintf('(could not save the ROC picture here; numbers are unaffected)\n');
    end
    close;
  else
    fprintf('no key.csv yet (blind phase)\n');
  end
end

% Lecture 2: PCA of Session 1's log-rates, variance explained by PC 1
[t, C] = read_log(fullfile('session1', 'netlog.csv'));
[~, G] = resample_counters(t, C, 1, 'pchip');
[~, X] = pca_residual(G, mu, sd, V, k);
Z = (X - mean(X)) ./ std(X);
lam = sort(eig(cov(Z)), 'descend');
out(end+1, :) = {'pca_variance_explained_pc1', lam(1) / sum(lam)};

fid = fopen(fullfile('results', 'octave_results.csv'), 'w');
fprintf(fid, 'quantity,value\n');
for i = 1:rows(out), fprintf(fid, '%s,%.10g\n', out{i, 1}, out{i, 2}); end
fclose(fid);
fprintf('Saved results/octave_results.csv (%d numbers). Now run python3 python/run_all.py for the comparison table.\n', rows(out));
