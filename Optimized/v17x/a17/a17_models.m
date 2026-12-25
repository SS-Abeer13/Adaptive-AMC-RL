function M = a17_models(cfg)
% a17_models  Tuned PA and NQ models per draw, from the committed Dataset/a17/tuning_a17.csv.
%   M.L1np.res{k}, M.L1np.full{k}, M.N1{k}, M.N2{k}
    tf = fullfile(cfg.out, 'tuning_a17.csv');
    assert(exist(tf, 'file') == 2, 'A17:tuning', 'tune first: %s missing', tf);
    [st, out] = system(sprintf('git -C "%s" ls-files --error-unmatch "%s"', cfg.repo, tf));
    assert(st == 0, 'A17:tuning', 'tuning_a17.csv is not committed: %s', out);
    [st, out] = system(sprintf('git -C "%s" diff --quiet -- "%s"', cfg.repo, tf));
    assert(st == 0, 'A17:tuning', 'tuning_a17.csv has uncommitted changes: %s', out);
    T = readtable(tf, 'TextType', 'string');
    mdir = fullfile(cfg.out, 'tuning_models');
    for i = 1:height(T)
        tag = char(T.tag(i)); k = T.draw(i);
        switch char(T.learner(i))
            case 'L1np', M.L1np.(char(T.actions(i))){k} = d_load_model(fullfile(mdir, [tag '_trees.mat']));
            case {'N1', 'N2'}, M.(char(T.learner(i))){k} = load(fullfile(mdir, [tag '_net.mat']));
        end
    end
end
