function lq_fit_all()
% lq_fit_all  Phase 4, section 6d: every LQ fit of the stage, made before A17_objects.sha256 is
% written: LQ-G2 and LQ-G3 (draws 1-4) and the data-size refits of the main scenario (the first 50,
% 125 and 250 traces of each draw). Existing files are kept. Evaluation never fits (lq_models).
    cfg = a17_paths(); a17_require_freeze(cfg);
    for point = {'g2', 'g3'}
        for k = cfg.draws
            lq_models(cfg, point{1}, k, [], true);
        end
    end
    for n = cfg.data_sizes
        for k = cfg.draws
            lq_models(cfg, 'main', k, n, true);
        end
    end
    fprintf('lq_fit_all: %d models present\n', numel(cfg.draws) * (2 + numel(cfg.data_sizes)));
end
