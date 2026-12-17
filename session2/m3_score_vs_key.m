% m3_score_vs_key.m - run ONLY after the detections are frozen and the key is shared.
% Keys are hardcoded (no CSV read). Run with:
%   SESSION = 'session1'; m3_score_vs_key
%   SESSION = 'session2'; m3_score_vs_key
if ~exist('SESSION', 'var'), SESSION = 'session1'; end
addpath('functions');

% Hardcoded keys: [start_s, end_s]
if strcmp(SESSION, 'session1')
  key = [
    271.0,  430.0;
    538.0,  584.0;
    793.0,  995.0;
    1210.0, 1341.0;
    1672.0, 1814.0;
    2117.0, 2231.0
  ];
elseif strcmp(SESSION, 'session2')
  key = [
    207.0,  321.0;
    560.0,  961.0;
    1158.0, 1282.0;
    1458.0, 1579.0;
    1758.0, 1799.0;
    2055.0, 2119.0
  ];
else
  error('Unknown SESSION: %s', SESSION);
end

det = dlmread(['out/' SESSION '_detections.csv'], ',', 1, 0);
SC  = dlmread(['out/' SESSION '_score.csv'], ',');
tr = SC(:,1);  score = SC(:,2);
T_hours = tr(end) / 3600;

hit = false(rows(det),1);  delays = [];
for i = 1:rows(key)
  j = find(det(:,1) <= key(i,2) & det(:,2) >= key(i,1), 1);
  if isempty(j)
    fprintf('Flood %d (%.0f-%.0f s): MISSED\n', i, key(i,1), key(i,2));
  else
    hit(j) = true;  delays(end+1) = det(j,1) - key(i,1);
    fprintf('Flood %d (%.0f-%.0f s): detected %.0f-%.0f s, delay %+.1f s, volume %.1f MB\n', ...
            i, key(i,1), key(i,2), det(j,1), det(j,2), det(j,1)-key(i,1), det(j,4));
  end
end
fprintf('[%s] Detected %d of %d floods; false-alarm events: %d = %.1f per hour\n', ...
        SESSION, sum(hit), rows(key), sum(~hit), sum(~hit)/T_hours);
if ~isempty(delays), fprintf('Median detection delay = %+.1f s\n', median(delays)); end

truth = false(size(tr));
for i = 1:rows(key), truth(tr > key(i,1) & tr <= key(i,2)) = true; end
[fpr, tpr, auc] = roc_curve(score, truth);
fprintf('[%s] Level detector AUC (per second) = %.4f\n', SESSION, auc);
figure; plot(fpr, tpr); grid on;
xlabel('False positive rate (per second)'); ylabel('True positive rate (per second)');
title(['ROC, level detector, ' SESSION]); print(['out/roc_level_' SESSION '.png'], '-dpng');
