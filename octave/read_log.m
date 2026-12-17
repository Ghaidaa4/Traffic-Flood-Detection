function [t, C, t0s] = read_log(path)
  % READ_LOG  Read a raw netlog.csv. t: elapsed seconds, C: N x 4 counters
  % [bytes_sent bytes_recv packets_sent packets_recv], t0s: clock time of the
  % first row in seconds after midnight (to place the Red Team key).
  D = dlmread(path, ',', 1, 1);           % skip header row and ISO-time column
  t = D(:, 2);  C = D(:, 3:6);
  fid = fopen(path, 'r');  fgetl(fid);  first = fgetl(fid);  fclose(fid);
  hh = str2double(first(12:13)); mm = str2double(first(15:16)); ss = str2double(first(18:19));
  t0s = 3600*hh + 60*mm + ss;
end
