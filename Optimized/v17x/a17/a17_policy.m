function pol = a17_policy(cfg, arm, s, which)
% a17_policy  Actor of a trained RL arm, seed or draw s: 'rf', 'rx1', 'rx2', 'ex', 'exf', 'al', or
% 'nr2fix' (the stored Amendment 16 checkpoint).
%   which 'last' (default): out.a2c, the network after the final episode; every verdict uses it
%   (section 2a). 'best' (section 7a only): out.abest, the validation-best network.
    if nargin < 4, which = 'last'; end
    if strcmp(arm, 'nr2fix')
        f = fullfile(cfg.ds, 'rs', 'ckpt', sprintf('train_fix_seed_%d.mat', s));
    else
        f = fullfile(cfg.out, 'ckpt', arm, sprintf('train_%d.mat', s));
    end
    assert(exist(f, 'file') == 2, 'A17:ckpt', 'missing %s', f);
    S = load(f);
    switch which
        case 'last', pol = S.out.a2c;
        case 'best'
            assert(isfield(S.out, 'abest'), 'A17:ckpt', 'no validation-best network in %s', f);
            pol = S.out.abest;
        otherwise, error('A17:ckpt', 'unknown network %s', which);
    end
end
