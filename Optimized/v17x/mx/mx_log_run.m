function D = mx_log_run(env, o, n, seeds, model)
% mx_log_run  Logs n traces as relog_one of d1/run_d1_relog.m does. seeds: struct with tr, crn, exp, and
% size (mixed sizes only; leave the field out for 12000-bit packets). model: [] for the logging rule
% (Fixed -2, half random offsets), else a value model that controls the link (half random offsets).
    g = env.gamma; bonus = env.ontime_bonus; mpen = env.miss_pen; sc = env.shape_c; rpen = env.resid_pen;
    C = cell(n, 1);
    for j = 1:n
        rng(seeds.tr + j, 'twister');
        [Strue, ~, meta] = generateChannel_v17(o.simTime, env);
        obsS = cqiFeedback_v17(Strue, env, meta.delays);
        meta.trace_id = j;
        rng(seeds.crn + j, 'twister');
        U = rand(o.simTime, env.N);
        e = env;
        if isfield(seeds, 'size'), e.mx_sizes = mx_sizes(seeds.size + j, seeds.choices, env.N); end
        pol = struct(); pol.s_exp = RandStream('twister', 'Seed', seeds.exp + j);
        pol.trace_id = j; pol.base_offset = -2;
        if ~isempty(model), pol.model = model; end
        [~, ~, ~, ~, inf] = evalPolicy_mxlog('log_explore', pol, Strue, obsS, e, meta, U);
        R = mx_per_trace(inf, j, g, bonus, mpen, sc, rpen, -2);
        % two fields more than the stored logs: the size of each decision's packet, and on a user's last
        % decision the size of the packet held at the end of the trace (0: none), as bits_end
        R.size_pre = single(inf.mx_size.dec);
        assert(numel(R.size_pre) == numel(R.t), 'MX:log', 'sizes out of step');
        R.size_end = nan(numel(R.t), 1, 'single');
        last = R.terminal == 1;
        R.size_end(last) = single(inf.mx_size.end(R.u(last)));
        C{j} = R;
    end
    D = mx_vertcat(C);
end
