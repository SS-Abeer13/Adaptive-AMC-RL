function d_make_lut()
% d_make_lut  Writes tbs_lut.csv: TBS(MCS, N_RB = env.total_RB) for MCS 0..14, plus the CQI bounds,
% from the NR2 environment, so that train_d.py computes every candidate's payload exactly as
% the evaluator does (min(TBS(MCS, total_RB), B)). Asserted against tbsFromMCSandRB_v17.
    cfg = d_config(); addpath(cfg.v17); addpath(cfg.v17x);
    env = d_env(cfg);
    m = (0:14)';
    tbs = arrayfun(@(x) tbsFromMCSandRB_v17(x, env.total_RB), m);
    assert(all(tbs == round(tbs)), 'TBS not integer');
    fid = fopen(fullfile(cfg.d, 'tbs_lut.csv'), 'w');
    fprintf(fid, 'mcs,tbs_total_rb,total_rb,min_cqi,max_cqi\n');
    for k = 1:numel(m), fprintf(fid, '%d,%d,%d,%d,%d\n', m(k), tbs(k), env.total_RB, env.min_CQI, env.max_CQI); end
    fclose(fid);
    fprintf('tbs_lut.csv written (total_RB = %d, CQI %d..%d)\n', env.total_RB, env.min_CQI, env.max_CQI);
end
