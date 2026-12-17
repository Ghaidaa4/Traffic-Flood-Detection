function [fpr, tpr, auc, thr] = roc_curve(score, truth)
% ROC per sample (here: per second). AUC by the trapezoid rule (Lecture 6).
score = score(:); truth = truth(:) > 0;
P = sum(truth); N = sum(~truth);
thr = [inf; sort(unique(score), 'descend')];
tpr = zeros(size(thr)); fpr = tpr;
for i = 1:numel(thr)
  a = score >= thr(i);
  tpr(i) = sum(a & truth) / P;
  fpr(i) = sum(a & ~truth) / N;
end
auc = trapz(fpr, tpr);
end
