function m = lq_models(cfg, point, k, ntraces, fit, mdir)
% lq_models  Section 6d: L2-full fitted on one stored exploration log with the Amendment 15
% settings (lq_fit.py), loaded with d_load_model's export-equivalence check.
%   point 'main' | 'g2' | 'g3', draw k, ntraces [] (whole log) or 50/125/250.
%   fit true (lq_fit_all only): fit the model if its file is missing. Otherwise a missing file is
%   an error, so no model can be made after A17_objects.sha256 was written.
    if nargin < 4, ntraces = []; end
    if nargin < 5, fit = false; end
    if nargin < 6, mdir = fullfile(cfg.out, 'lq_models'); end
    tag = sprintf('LQ_%s_draw%d', point, k);
    if ~isempty(ntraces), tag = sprintf('LQ_%s_n%d_draw%d', point, ntraces, k); end
    f = fullfile(mdir, [tag '_trees.mat']);
    if ~exist(f, 'file')
        assert(fit, 'A17:nofit', 'missing %s: run lq_fit_all before the object list; evaluation never fits', f);
        cmd = sprintf('"%s" "%s" --point %s --draw %d --out "%s" --tag %s', cfg.py_fit, fullfile(cfg.a17, 'lq_fit.py'), point, k, mdir, tag);
        if ~isempty(ntraces), cmd = sprintf('%s --ntraces %d', cmd, ntraces); end
        [st, out] = system(cmd); assert(st == 0, 'A17:fit', 'lq_fit.py failed:\n%s', out);
    end
    m = d_load_model(f);
end
