function Z = ns_ps_rules(cfg)
% ns_ps_rules  The frozen rules of the PS check, after checking their hash.
    f = fullfile(cfg.psout, 'ps_rules.mat');
    fid = fopen(fullfile(cfg.psout, 'ps_rules.sha256'), 'r'); assert(fid > 0, 'NS:ps', 'ps_rules.sha256 missing');
    want = fscanf(fid, '%64s', 1); fclose(fid);
    assert(strcmp(d_sha256(f), want), 'NS:ps', 'ps_rules.mat does not match its hash');
    Z = load(f);
end
