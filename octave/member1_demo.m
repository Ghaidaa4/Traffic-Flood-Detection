% MEMBER1_DEMO  Member 1's Octave part (interpolation, differentiation,
% level and slope alarms). Run from the project folder:  member1_demo
% Member 2 can call these lines from run_all.m.
D = csvread('session1/netlog.csv', 1, 1);     % skip header and ISO column
t = D(:, 2);  C = D(:, 3:6);                  % elapsed_s, 4 counters

% Lectures 4-5: monotonicity of the three methods on a 0.1 s grid
m = {'linear', 'spline', 'pchip'};
for i = 1:3
  [~, Gf] = resample_counters(t, C, 0.1, m{i});
  d = diff(Gf);
  fprintf('%-7s negative steps: %6d   worst rate: %12.1f B/s\n', ...
          m{i}, sum(d(:) < 0), min(d(:)) / 0.1);
end
[tg, G] = resample_counters(t, C, 1, 'pchip');

% Lecture 7: step study on the received counter
for k = [1 5 10]
  R = rates(G(:, 2), k, 'backward', 1) * 8e-6;
  fprintf('h = %2d s: peak download rate %7.3f Mbit/s\n', k, max(R));
end

% Lecture 7: simulated 32-bit wrap and its repair
c  = (G(:, 2) - G(1, 2)) + (2^32 - 50e6);
cw = mod(c, 2^32);
cu = unwrap32(cw);
fprintf('wraps found: %d, max rate error after repair: %g B/s\n', ...
        sum(diff(cw) < 0), max(abs(diff(cu) - diff(c))));

% The two alarms (thresholds frozen after Session 1, same as Python)
[L, onL] = detect_level(G, 1.0, 0.3);
[S, onS] = detect_slope(G, 1.0, 0.3, 5, 30);
fprintf('level alarm on for %d s, slope alarm on for %d s\n', sum(onL), sum(onS));
