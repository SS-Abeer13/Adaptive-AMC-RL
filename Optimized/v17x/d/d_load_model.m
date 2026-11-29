function m = d_load_model(trees_mat)
% d_load_model  Loads an L1/L2 model exported by train_d.py and checks that the MATLAB tree walk
% (evalPolicy_d.m:dq_value) reproduces scikit-learn's predictions (max abs diff <= 1e-9).
    S = load(trees_mat);
    m = S.trees_export;
    if isstruct(m.trees)
        tc = cell(1, numel(m.trees)); for k = 1:numel(m.trees), tc{k} = m.trees(k); end
        m.trees = tc;
    end
    X = S.X_equiv; p = zeros(size(X, 1), 1);
    for i = 1:size(X, 1)
        v = m.baseline;
        for k = 1:numel(m.trees)
            t = m.trees{k}; idx = 1;
            while ~t.is_leaf(idx)
                if X(i, t.feat(idx)) <= t.th(idx), idx = t.left(idx); else, idx = t.right(idx); end
            end
            v = v + t.val(idx);
        end
        p(i) = v;
    end
    d = max(abs(p - S.P_pred_sk(:)));
    assert(d <= 1e-9, 'D:equiv', 'tree export differs from scikit-learn: %.3e (%s)', d, trees_mat);
end
