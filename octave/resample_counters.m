function [tg, G] = resample_counters(t, C, h, method)
  % RESAMPLE_COUNTERS  Put cumulative counters on a uniform grid (Lectures 4-5).
  %   t: N x 1 times (s), C: N x 4 counters, h: grid step (s),
  %   method: 'linear', 'spline' or 'pchip'. Use 'pchip' for real work:
  %   it keeps a counter monotone (a spline can make it go backwards).
  tg = (0:h:t(end))';
  G  = interp1(t, C, tg, method);
end
