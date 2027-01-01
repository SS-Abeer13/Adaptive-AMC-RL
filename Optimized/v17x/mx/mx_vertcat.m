function D = mx_vertcat(C)
% MX: the local function vertcat_struct of d1/run_d1_relog.m, unchanged.
    f = fieldnames(C{1}); D = struct();
    off = 0;
    for k = 1:numel(C)
        C{k}.next_row(C{k}.next_row > 0) = C{k}.next_row(C{k}.next_row > 0) + off;   % global row index
        off = off + numel(C{k}.t);
    end
    for q = 1:numel(f)
        D.(f{q}) = vertcat(cellfun(@(c) c.(f{q}), C, 'UniformOutput', false));
        D.(f{q}) = vertcat(D.(f{q}){:});
    end
end
