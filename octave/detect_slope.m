function [score, on] = detect_slope(G, t_on, t_off, w, latch)
  % DETECT_SLOPE  Rate-of-change alarm (Lecture 7), in Mbit/s per second.
  %   1) total rate, 2) causal moving average of w s, 3) its backward
  %   difference over w s, 4) latched: largest rise in the last latch s.
  %   On above t_on; stays on while the level stays above t_off.
  R = rates(G(:, 1:2), 1, 'backward', 1);
  r = (R(:, 1) + R(:, 2)) * 8e-6;  r(isnan(r)) = 0;
  rs = filter(ones(w, 1) / w, 1, r);           % causal average
  s = zeros(size(rs));
  s(w+1:end) = (rs(w+1:end) - rs(1:end-w)) / w;
  s = max(s, 0);
  score = zeros(size(s));
  for i = 1:numel(s)
    score(i) = max(s(max(1, i-latch+1):i));
  end
  on = false(size(r)); active = false;
  for i = 1:numel(r)
    if ~active && score(i) > t_on
      active = true;
    elseif active && r(i) < t_off
      active = false;
    end
    on(i) = active;
  end
end
