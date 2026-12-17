% m3_blind_detect.m - Blue Team, BLIND. Run this BEFORE opening the Red Team's key.
% Run from the project folder:  m3_blind_detect
clear; clc; addpath('functions');
K = 6;  W = 5;  GAP = 10;  MINLEN = 10;   % FROZEN settings: never change them after seeing the key

D = dlmread('data/raw/session1/netlog.csv', ',', 1, 1);  % skip header row and ISO-time column
t = D(:,2);                  % elapsed_s
C = D(:,3:6);                % bytes sent, bytes recv, packets sent, packets recv
tot  = C(:,1) + C(:,2);      % total bytes (cumulative counter)
rate = diff(tot) ./ diff(t); % bytes/s, backward difference
tr   = t(2:end);             % time stamp of each rate

[alarm, score, thr] = detect_level(rate, K, W);
ev = events_from_alarm(alarm, tr, GAP, MINLEN);
fprintf('threshold = %.0f B/s; %d events found\n', thr, rows(ev));

if ~exist('out', 'dir'), mkdir('out'); end
fid = fopen('out/session1_detections.csv', 'w');
fprintf(fid, 'start_s,end_s,duration_s,volume_MB,peak_MBps\n');
for i = 1:rows(ev)
  ia = find(tr >= ev(i,1), 1);  ib = find(tr <= ev(i,2), 1, 'last');
  vol  = tot(ib+1) - tot(ia);            % exact: counter difference
  peak = max(rate(ia:ib));
  fprintf(fid, '%.1f,%.1f,%.1f,%.2f,%.2f\n', ev(i,1), ev(i,2), ev(i,2)-ev(i,1), vol/1e6, peak/1e6);
  fprintf('  %2d: %7.1f - %7.1f s   %6.1f s   %8.1f MB\n', i, ev(i,1), ev(i,2), ev(i,2)-ev(i,1), vol/1e6);
end
fclose(fid);
dlmwrite('out/session1_score.csv', [tr score], ',', 'precision', '%.3f');
fprintf('Saved out/session1_detections.csv and out/session1_score.csv. FREEZE them now (send to the team chat).\n');
