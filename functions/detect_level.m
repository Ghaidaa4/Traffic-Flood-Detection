function [alarm, score, thr] = detect_level(rate, k, w)
% LEVEL DETECTOR. rate: bytes/s (column); k: robust sigmas above baseline; w: smoothing window (s).
% Baseline = median and MAD of the smoothed rate, so floods hardly distort it.
if nargin < 3, w = 5; end
rate = rate(:);
score = filter(ones(w,1)/w, 1, rate);      % causal moving average
score(1:w-1) = score(w);                   % remove start-up transient
m   = median(score);
s   = max(1.4826*median(abs(score - m)), 1000);   % MAD sigma, floored at 1 kB/s
thr = m + k*s;
alarm = score > thr;
end
