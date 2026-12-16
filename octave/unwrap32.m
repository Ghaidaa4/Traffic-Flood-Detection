function cu = unwrap32(cw)
  % UNWRAP32  Repair a 32-bit counter wrap before differentiating (Lecture 7).
  %   Each negative jump means the counter passed 2^32: add 2^32 from there on.
  cw = cw(:);
  fix = [0; cumsum(diff(cw) < 0)] * 2^32;
  cu = cw + fix;
end
