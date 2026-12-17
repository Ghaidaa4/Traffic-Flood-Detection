% make_key_session2.m - writes the session 2 key file from the numbers the Red Team shared.
% Run once:  make_key_session2
key = [207 321; 560 961; 1158 1282; 1458 1579; 1758 1799; 2055 2119];   % start_s, end_s
if ~exist('data/key', 'dir'), mkdir('data/key'); end
fid = fopen('data/key/session2_key.csv', 'w');
fprintf(fid, 'start_s,end_s\n');
fprintf(fid, '%.1f,%.1f\n', key');
fclose(fid);
disp('Wrote data/key/session2_key.csv');
