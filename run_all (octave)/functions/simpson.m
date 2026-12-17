function I = simpson(t, f)
% Composite Simpson rule on a uniform grid. If the number of segments is odd,
% Simpson is used on all but the last segment and the trapezoid on the last one.
t = t(:); f = f(:);
n = numel(t) - 1;
if n < 1, I = 0; return; end
h = t(2) - t(1);
if mod(n,2) == 1
  I = simpson(t(1:end-1), f(1:end-1)) + 0.5*h*(f(end-1) + f(end));
  return
end
I = h/3*(f(1) + 4*sum(f(2:2:end-1)) + 2*sum(f(3:2:end-2)) + f(end));
end
