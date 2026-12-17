% m3_score_vs_key.m - run ONLY after the detections are frozen and the key is shared.
% Needs data/key/<SESSION>_key.csv: header line, then start_s,end_s (numbers only).
%     SESSION = 'session1';  m3_score_vs_key
if ~exist('SESSION', 'var'), SESSION = 'session1'; end
addpath('functions');
key = dlmread(['data/key/' SESSION '_key.csv'], ',', 1, 0);
det = dlmread(['out/' SESSION '_detections.csv'], ',', 1, 0);
SC  = dlmread(['out/' SESSION '_score.csv'], ',');
tr = SC(:,1);  score = SC(:,2);
T_hours = tr(end) / 3600;

hit = false(rows(det),1);  delays = [];
for i = 1:rows(key)
  j = find(det(:,1) <= key(i,2) & det(:,2) >= key(i,1));   % ALL detections that overlap this flood
  if isempty(j)
    fprintf('Flood %d (%.0f-%.0f s): MISSED\n', i, key(i,1), key(i,2));
  else
    hit(j) = true;  delays(end+1) = det(j(1),1) - key(i,1);
    fprintf('Flood %d (%.0f-%.0f s): %d detection(s), first at %.0f s, delay %+.1f s, volume %.1f MB\n', ...
            i, key(i,1), key(i,2), numel(j), det(j(1),1), det(j(1),1)-key(i,1), sum(det(j,4)));
  end
end
fprintf('[%s] Detected %d of %d floods; false-alarm events: %d = %.1f per hour\n', ...
        SESSION, numel(delays), rows(key), sum(~hit), sum(~hit)/T_hours);
if ~isempty(delays), fprintf('Median detection delay = %+.1f s\n', median(delays)); end

truth = false(size(tr));
for i = 1:rows(key), truth(tr > key(i,1) & tr <= key(i,2)) = true; end
[fpr, tpr, auc] = roc_curve(score, truth);
fprintf('[%s] Level detector AUC (per second) = %.4f\n', SESSION, auc);
figure; plot(fpr, tpr); grid on;
xlabel('False positive rate (per second)'); ylabel('True positive rate (per second)');
title(['ROC, level detector, ' SESSION]); print(['out/roc_level_' SESSION '.png'], '-dpng');
