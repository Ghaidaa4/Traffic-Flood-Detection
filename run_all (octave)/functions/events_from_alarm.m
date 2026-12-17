function ev = events_from_alarm(alarm, tr, gap, minlen)
% Turn a 0/1 alarm per second into [start end] events (seconds).
% Merge events closer than 'gap' s; drop events shorter than 'minlen' s.
d = diff([0; alarm(:); 0]);
s = find(d == 1);  e = find(d == -1) - 1;
ev = zeros(0,2);
for i = 1:numel(s)
  if ~isempty(ev) && tr(s(i)) - ev(end,2) < gap
    ev(end,2) = tr(e(i));
  else
    ev(end+1,:) = [tr(s(i)) tr(e(i))];
  end
end
if ~isempty(ev), ev = ev(ev(:,2) - ev(:,1) >= minlen, :); end
end
