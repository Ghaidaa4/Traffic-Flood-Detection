% m3_blind_detect.m - Blue Team, BLIND. Run BEFORE opening the Red Team's key.
% Choose the session first, then run:
%     SESSION = 'session1';  m3_blind_detect
%     SESSION = 'session2';  m3_blind_detect
if ~exist('SESSION', 'var'), SESSION = 'session1'; end
addpath('functions');
K = 6;  W = 5;  GAP = 10;  MINLEN = 10;   % FROZEN settings, identical for both sessions. Never tune them on a key.

D = dlmread(['data/raw/' SESSION '/netlog.csv'], ',', 1, 1);  % skip header row and ISO-time column
t = D(:,2);                  % elapsed_s
C = D(:,3:6);                % bytes sent, bytes recv, packets sent, packets recv
tot  = C(:,1) + C(:,2);      % total bytes (cumulative counter)
rate = diff(tot) ./ diff(t); % bytes/s, backward difference
tr   = t(2:end);             % time stamp of each rate

[alarm, score, thr] = detect_level(rate, K, W);
ev = events_from_alarm(alarm, tr, GAP, MINLEN);
fprintf('[%s] threshold = %.0f B/s; %d events found\n', SESSION, thr, rows(ev));

if ~exist('out', 'dir'), mkdir('out'); end
fid = fopen(['out/' SESSION '_detections.csv'], 'w');
fprintf(fid, 'start_s,end_s,duration_s,volume_MB,peak_MBps\n');
for i = 1:rows(ev)
  ia = find(tr >= ev(i,1), 1);  ib = find(tr <= ev(i,2), 1, 'last');
  vol  = tot(ib+1) - tot(ia);            % exact: counter difference
  peak = max(rate(ia:ib));
  fprintf(fid, '%.1f,%.1f,%.1f,%.2f,%.2f\n', ev(i,1), ev(i,2), ev(i,2)-ev(i,1), vol/1e6, peak/1e6);
  fprintf('  %2d: %7.1f - %7.1f s   %6.1f s   %8.1f MB\n', i, ev(i,1), ev(i,2), ev(i,2)-ev(i,1), vol/1e6);
end
fclose(fid);
dlmwrite(['out/' SESSION '_score.csv'], [tr score], ',', 'precision', '%.3f');
fprintf('Saved out/%s_detections.csv and out/%s_score.csv. FREEZE them now (send to the team chat).\n', SESSION, SESSION);
