function ps_check_freeze(i)
% ps_check_freeze  Added after STOP 1 (paper/proposals/PS_addition_1.md): scores frozen rule i once on its
% calibration traces and compares with the score its search stored. Changes no rule, grid or test.
% Run one rule per fresh MATLAB, after ps_freeze and before any pass:
%   python ps/ps_run.py test "ps_check_freeze(1)" ... "ps_check_freeze(14)"
% The two scores must be identical; any difference is an error. Prints no score.
    cfg = ps_paths(); rc_mem('start'); a17_require_freeze(cfg);
    f = fullfile(cfg.psout, 'ps_rules.mat');
    fid = fopen(fullfile(cfg.psout, 'ps_rules.sha256'), 'r'); assert(fid > 0, 'PS:check', 'ps_rules is not frozen');
    want = fscanf(fid, '%64s', 1); fclose(fid);
    assert(strcmp(d_sha256(f), want), 'PS:check', 'ps_rules.mat does not match its hash');
    Z = load(f);
    assert(numel(Z.rules) == size(ps_jobs(), 1), 'PS:check', 'number of frozen rules differs from ps_jobs');
    r = Z.rules(i);
    P = ps_point(cfg, r.point);
    TR = ps_calib(cfg, P, P.n_cal);
    e = P.envC; e.(['ps_' r.rule]) = r.x;
    [ack, rx] = ps_score(TR, e, r.rule);
    if strcmp(r.ver, 'ack'), now_score = ack; else, now_score = rx; end
    same = isequal(now_score, r.score);
    fid = fopen(fullfile(cfg.psout, sprintf('check_freeze_%02d.txt', i)), 'w');
    fprintf(fid, '%s %s %s search %.17g again %.17g identical %d\n', r.name, r.point, r.rule, r.score, now_score, same);
    fclose(fid);
    assert(same, 'PS:check', 'rule %d (%s, %s): the score differs from its search score', i, r.name, r.point);
    fprintf('ps check %d %s %s: identical\n', i, r.name, r.point);
    rc_mem('end');
end
