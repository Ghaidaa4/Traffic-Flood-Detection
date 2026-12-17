function [fpr, tpr, auc] = roc_auc(score, label)
  % ROC_AUC  ROC by sweeping the threshold over every score value; AUC by the
  % trapezoid rule (Lecture 6).
  [s, o] = sort(score(:), 'descend');
  y = double(label(o));  y = y(:);
  P = sum(y);  N = sum(1 - y);
  tps = cumsum(y);  fps = cumsum(1 - y);
  last = [diff(s) ~= 0; true];
  tpr = [0; tps(last) / P];
  fpr = [0; fps(last) / N];
  auc = trapz(fpr, tpr);
end
