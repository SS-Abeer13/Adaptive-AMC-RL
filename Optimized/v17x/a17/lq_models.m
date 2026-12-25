function m = lq_models(cfg, point, k, ntraces, mdir)
% lq_models  Section 6d: L2-full fitted on one stored exploration log with the Amendment 15
% settings (lq_fit.py), loaded with d_load_model's export-equivalence check.
%   point 'main' | 'g2' | 'g3', draw k, ntraces [] (whole log) or 50/125/250.
    if nargin < 4, ntraces = []; end
    if nargin < 5, mdir = fullfile(cfg.out, 'lq_models'); end
    tag = sprintf('LQ_%s_draw%d', point, k);
    if ~isempty(ntraces), tag = sprintf('LQ_%s_n%d_draw%d', point, ntraces, k); end
    f = fullfile(mdir, [tag '_trees.mat']);
    if ~exist(f, 'file')
        cmd = sprintf('"%s" "%s" --point %s --draw %d --out "%s" --tag %s', cfg.py_fit, fullfile(cfg.a17, 'lq_fit.py'), point, k, mdir, tag);
        if ~isempty(ntraces), cmd = sprintf('%s --ntraces %d', cmd, ntraces); end
        [st, out] = system(cmd); assert(st == 0, 'A17:fit', 'lq_fit.py failed:\n%s', out);
    end
    m = d_load_model(f);
end
