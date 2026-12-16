function [score, on] = detect_level(G, t_on, t_off)
  % DETECT_LEVEL  Level alarm. G: grid counters [sent recv psent precv], 1 s step.
  %   score = total rate (sent + received) in Mbit/s, backward difference.
  %   Alarm switches on above t_on and off below t_off (hysteresis).
  R = rates(G(:, 1:2), 1, 'backward', 1);
  score = (R(:, 1) + R(:, 2)) * 8e-6;
  score(isnan(score)) = 0;
  on = hysteresis(score, score, t_on, t_off);
end

function on = hysteresis(s_on, level, t_on, t_off)
  on = false(size(level)); active = false;
  for i = 1:numel(level)
    if ~active && s_on(i) > t_on
      active = true;
    elseif active && level(i) < t_off
      active = false;
    end
    on(i) = active;
  end
end
