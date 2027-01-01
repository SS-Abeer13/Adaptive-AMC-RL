function mx_freeze(root)
% mx_freeze  Collects all searches into Dataset/mx/mx_rules.mat and writes the hash list of the rules, the
% learners, the refit models and the logs (Dataset/mx/mx_frozen.sha256).
%   root: another folder in place of Dataset/mx (the dry run of the tests only).
    cfg = mx_paths();
    if nargin, cfg.mxout = root; cfg.mxlogs = fullfile(root, 'logs'); end
    list = fullfile(cfg.mxout, 'mx_frozen.sha256');
    assert(~exist(list, 'file'), 'MX:freeze', 'already frozen; not overwritten');
    jobs = mx_jobs();
    rules = struct('job', {}, 'x', {}, 'score', {}, 'ended', {}, 'info', {});
    for i = 1:numel(jobs)
        S = load(fullfile(cfg.mxout, ['search_' jobs{i} '.mat']));
        rules(i) = struct('job', jobs{i}, 'x', S.best, 'score', S.score, 'ended', S.ended, 'info', S.info);
    end
    f = fullfile(cfg.mxout, 'mx_rules.mat');
    rc_save(f, struct('rules', rules));
    % the same settings as text, for the statistics script
    J = struct('job', {rules.job}, 'score', {rules.score}, 'ended', {rules.ended}, 'x', {rules.x});
    j = fullfile(cfg.mxout, 'mx_rules.json');
    fid = fopen(j, 'w'); fprintf(fid, '%s', jsonencode(J)); fclose(fid);
    files = {f, j};
    d = {fullfile(cfg.mxout, 'models'), fullfile(cfg.mxout, 'refit', 'run1'), fullfile(cfg.mxout, 'refit', 'run2'), ...
         fullfile(cfg.mxout, 'refit', 'run3'), fullfile(cfg.mxout, 'refit', 'run4'), cfg.mxlogs};
    for i = 1:numel(d)
        x = [dir(fullfile(d{i}, '*.joblib')); dir(fullfile(d{i}, '*.mat')); dir(fullfile(d{i}, '*.json'))];
        assert(~isempty(x), 'MX:freeze', 'nothing in %s', d{i});
        files = [files, sort(fullfile(d{i}, {x.name}))]; %#ok<AGROW>
    end
    fid = fopen([list '.tmp'], 'w');
    for i = 1:numel(files)
        rel = strrep(files{i}(numel(cfg.mxout) + 2:end), '\', '/');
        fprintf(fid, '%s *%s\n', d_sha256(files{i}), rel);
    end
    fclose(fid);
    [ok, msg] = movefile([list '.tmp'], list, 'f'); assert(ok, 'MX:freeze', 'rename failed: %s', msg);
    fprintf('mx: %d rules and %d files frozen\n', numel(rules), numel(files));
end
