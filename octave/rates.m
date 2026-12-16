function R = rates(G, k, scheme, h)
  % RATES  Rate from a uniformly sampled counter (Lecture 7).
  %   step H = k*h. forward/backward error O(H), centered O(H^2).
  %   Values that cannot be computed at the ends are NaN.
  H = k * h;
  R = NaN(size(G));
  switch scheme
    case 'forward'
      R(1:end-k, :) = (G(1+k:end, :) - G(1:end-k, :)) / H;
    case 'backward'
      R(1+k:end, :) = (G(1+k:end, :) - G(1:end-k, :)) / H;
    case 'centered'
      R(1+k:end-k, :) = (G(1+2*k:end, :) - G(1:end-2*k, :)) / (2*H);
    otherwise
      error('scheme must be forward, backward or centered');
  end
end
