function rc_write_list(f, paths)
% rc_write_list  Writes the SHA-256 list of the files in paths to f through a temporary name, renamed
% when complete, so that a crash cannot leave a partial list that counts as finished.
    tmp = [f '.tmp'];
    fid = fopen(tmp, 'w'); assert(fid > 0, 'RC:list', 'cannot write %s', tmp);
    for i = 1:numel(paths)
        [~, n, x] = fileparts(paths{i}); fprintf(fid, '%s *%s%s\n', d_sha256(paths{i}), n, x);
    end
    assert(fclose(fid) == 0, 'RC:list', 'cannot close %s', tmp);
    [ok, msg] = movefile(tmp, f, 'f');
    assert(ok, 'RC:list', 'rename failed: %s', msg);
end
