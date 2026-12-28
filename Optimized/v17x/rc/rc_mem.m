function rc_mem(label)
% rc_mem  Prints the memory of this MATLAB process (D15-8 and D15-9: watch for growth).
    u = memory;
    fprintf('rc memory %s: MATLAB %.0f MB, %s\n', label, u.MemUsedMATLAB / 2^20, datestr(now, 'HH:MM:SS'));
end
