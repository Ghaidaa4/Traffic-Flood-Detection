% test_functions.m - hand checks for Appendix A / Section 3. Run:  test_functions
addpath('functions');
[~,~,auc] = roc_curve([0.1 0.4 0.35 0.8], [0 0 1 1]);
fprintf('AUC hand case: got %.4f, expected 0.7500\n', auc);
t = (0:1:2)';  I = simpson(t, t.^2);
fprintf('Simpson of x^2 on [0,2]: got %.6f, expected %.6f\n', I, 8/3);
