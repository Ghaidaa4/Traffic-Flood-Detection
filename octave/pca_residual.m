function [r, X] = pca_residual(G, mu, sd, V, k)
  % PCA_RESIDUAL  Subspace method (Lecture 2): squared distance of each second's
  % log-rate vector from the top-k principal components of the frozen model.
  R = rates(G, 1, 'backward', 1);  R(isnan(R)) = 0;
  X = log10(1 + max(R, 0));
  Z = (X - mu) ./ sd;
  P = V(:, 1:k);
  Res = Z - (Z * P) * P';
  r = sum(Res.^2, 2);
end
