% m3_score_vs_key.m - run ONLY after the detections are frozen and the key is shared.
% Needs data/key/session1_key.csv with a header line and two columns: start_s,end_s
clear; clc; addpath('functions');
key = dlmread('data/key/session1_key.csv', ',', 1, 0);
det = dlmread('out/session1_detections.csv', ',', 1, 0);
SC  = dlmread('out/session1_score.csv', ',');
tr = SC(:,1);  score = SC(:,2);
T_hours = tr(end) / 3600;

hit = false(rows(det),1);
for i = 1:rows(key)
  j = find(det(:,1) <= key(i,2) & det(:,2) >= key(i,1), 1);
  if isempty(j)
    fprintf('Flood %d (%.0f-%.0f s): MISSED\n', i, key(i,1), key(i,2));
  else
    hit(j) = true;
    fprintf('Flood %d (%.0f-%.0f s): detected %.0f-%.0f s, delay %+.1f s, volume %.1f MB\n', ...
            i, key(i,1), key(i,2), det(j,1), det(j,2), det(j,1)-key(i,1), det(j,4));
  end
end
fprintf('Detected %d of %d floods; false-alarm events: %d = %.1f per hour\n', ...
        sum(hit), rows(key), sum(~hit), sum(~hit)/T_hours);

truth = false(size(tr));
for i = 1:rows(key), truth(tr > key(i,1) & tr <= key(i,2)) = true; end
[fpr, tpr, auc] = roc_curve(score, truth);
fprintf('Level detector AUC (per second) = %.4f\n', auc);
figure; plot(fpr, tpr); grid on;
xlabel('False positive rate (per second)'); ylabel('True positive rate (per second)');
title('ROC, level detector'); print('out/roc_level.png', '-dpng');
