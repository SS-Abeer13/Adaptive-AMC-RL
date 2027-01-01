function tab = mx_nominal(cfg)
% mx_nominal  The frozen Nominal-table of NS for the count at the ACK, after checking its hash.
    f = fullfile(cfg.nsout, 'ns_rules.mat');
    fid = fopen(fullfile(cfg.nsout, 'ns_rules.sha256'), 'r'); want = fscanf(fid, '%64s', 1); fclose(fid);
    assert(strcmp(d_sha256(f), want), 'MX:nominal', 'ns_rules.mat does not match its hash');
    Z = load(f); tab = Z.rules(strcmp({Z.rules.ver}, 'ack')).x;
end
