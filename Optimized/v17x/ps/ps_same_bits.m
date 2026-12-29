function ok = ps_same_bits(a, b)
% ps_same_bits  Bit-identical comparison, NaN equal to NaN (copy of the local function of rc/rc_repeat.m).
    ok = strcmp(class(a), class(b)) && isequal(size(a), size(b));
    if ~ok, return; end
    if isstruct(a)
        fn = fieldnames(a); ok = isequal(fn, fieldnames(b));
        for i = 1:numel(a)
            for k = 1:numel(fn)
                if ~ok, return; end
                ok = ps_same_bits(a(i).(fn{k}), b(i).(fn{k}));
            end
        end
    elseif isfloat(a)
        na = isnan(a(:)); ok = isequal(na, isnan(b(:)));
        if ~ok, return; end
        word = 'uint64'; if isa(a, 'single'), word = 'uint32'; end
        x = a(:); y = b(:);
        ok = isequal(typecast(x(~na), word), typecast(y(~na), word));
    else
        ok = isequal(a, b);
    end
end
