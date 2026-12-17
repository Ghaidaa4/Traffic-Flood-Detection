function ev = alarm_events(on, tg, gap, minlen)
  % ALARM_EVENTS  0/1 alarm per second -> rows [start_index end_index].
  % Alarms closer than gap seconds are merged; events shorter than minlen dropped.
  idx = find(on(:));  ev = zeros(0, 2);
  if isempty(idx), return; end
  s = idx(1);  e = idx(1);
  for i = idx(2:end)'
    if tg(i) - tg(e) <= gap
      e = i;
    else
      ev(end+1, :) = [s e];  s = i;  e = i;
    end
  end
  ev(end+1, :) = [s e];
  keep = (tg(ev(:, 2)) - tg(ev(:, 1)) + 1) >= minlen;
  ev = ev(keep, :);
end
