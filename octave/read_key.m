function K = read_key(path, t0s)
  % READ_KEY  Red Team key (start,end,type with clock times HH:MM:SS) as
  % [start end] in seconds from the start of the log.
  fid = fopen(path, 'r');  fgetl(fid);  K = zeros(0, 2);
  while true
    L = fgetl(fid);
    if ~ischar(L), break; end
    if isempty(strtrim(L)), continue; end
    p = strsplit(L, ',');  se = zeros(1, 2);
    for j = 1:2
      v = sscanf(p{j}, '%d:%d:%d');
      se(j) = 3600*v(1) + 60*v(2) + v(3) - t0s;
    end
    K(end+1, :) = se;
  end
  fclose(fid);
end
