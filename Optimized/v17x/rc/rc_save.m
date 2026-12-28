function rc_save(f, S)
% rc_save  Saves the fields of S to f through a temporary name, renamed when complete, so that a
% crash during a save cannot leave a broken file that a restart takes for a finished one.
    tmp = [f '.tmp'];
    save(tmp, '-struct', 'S', '-mat');
    [ok, msg] = movefile(tmp, f, 'f');
    assert(ok, 'RC:save', 'rename failed: %s', msg);
end
