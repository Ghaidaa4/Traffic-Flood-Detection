% m3_reconcile.m - Lecture 6: integrated rates vs the exact counter difference, per flood.
% Needs the key (data/key/<SESSION>_key.csv). Run after m3_score_vs_key.
%     SESSION = 'session1';  m3_reconcile
if ~exist('SESSION', 'var'), SESSION = 'session1'; end
addpath('functions');
D   = dlmread(['data/raw/' SESSION '/netlog.csv'], ',', 1, 1);
t   = D(:,2);  tot = D(:,3) + D(:,4);
key = dlmread(['data/key/' SESSION '_key.csv'], ',', 1, 0);

tg  = (0:floor(t(end)))';                 % uniform 1 s grid (Lecture 4-5)
Cg  = interp1(t, tot, tg, 'linear');      % linear keeps the counter monotone
rg  = diff(Cg);                           % bytes/s on the 1 s grid (backward difference)
trg = tg(2:end);

fprintf('Flood  exact_MB   trapz_MB  err_%%    simpson_MB  err_%%\n');
for i = 1:rows(key)
  ia = find(trg >= key(i,1), 1);  ib = find(trg <= key(i,2), 1, 'last');
  if isempty(ia) || isempty(ib) || ib - ia < 2, continue; end
  exact = Cg(ib+1) - Cg(ia+1);            % exact bytes between trg(ia) and trg(ib)
  Vtr = trapz(trg(ia:ib), rg(ia:ib));
  Vsi = simpson(trg(ia:ib), rg(ia:ib));
  fprintf('%4d  %9.2f  %9.2f  %6.3f  %9.2f  %6.3f\n', i, exact/1e6, Vtr/1e6, ...
          100*(Vtr-exact)/exact, Vsi/1e6, 100*(Vsi-exact)/exact);
end
