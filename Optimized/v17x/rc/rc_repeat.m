function rc_repeat(tag)
% rc_repeat  Repeat check after the four passes: traces 50, 100, ..., 500 of one bank are computed
% again in a fresh MATLAB; every stored field must be bit-identical (NaN equals NaN). Prints pass or
% fail only. 'selftest' tests the comparison itself.
    if strcmp(tag, 'selftest'), selftest(); return; end
    rc_mem('start'); cfg = rc_paths(); a17_require_freeze(cfg); a17_assert_seeds(cfg); a17_gates('objects');
    [C, P, bank] = rc_schemes(tag);
    o = P.o; env = P.env; b0 = min(env.burn_in, o.simTime - 1);
    n_bad = 0;
    for j = 50:50:cfg.bank.n
        L = load(fullfile(cfg.rcout, ['bank_' tag], sprintf('trace_%03d.mat', j)));
        [S, obsS, meta, U] = a17_bank_trace(bank, env, o, j);
        R = rc_run_trace(C, S, obsS, meta, U, b0, bank.dec + 100*j);
        n_bad = n_bad + ~same_bits(R, L.R);
    end
    assert(n_bad == 0, 'RC:repeat', 'repeat check FAIL on %s', tag);
    f = fullfile(cfg.rcout, ['repeat_' tag '.txt']);
    fid = fopen([f '.tmp'], 'w'); fprintf(fid, 'PASS: traces 50:50:%d bit-identical\n', cfg.bank.n); fclose(fid);
    [ok, msg] = movefile([f '.tmp'], f, 'f'); assert(ok, 'RC:repeat', 'rename failed: %s', msg);
    fprintf('rc repeat %s: PASS\n', tag);
    rc_mem('end');
end

function ok = same_bits(a, b)
    ok = strcmp(class(a), class(b)) && isequal(size(a), size(b));
    if ~ok, return; end
    if isstruct(a)
        fn = fieldnames(a); ok = isequal(fn, fieldnames(b));
        for i = 1:numel(a)
            for k = 1:numel(fn)
                if ~ok, return; end
                ok = same_bits(a(i).(fn{k}), b(i).(fn{k}));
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

function selftest()
    a = struct('name', {'x', 'y'}, 'value', {0.5, NaN}, 'pkt', {single([1 NaN; 2 3]), single(zeros(0, 9))});
    b = a; assert(same_bits(a, b), 'RC:repeat', 'selftest: equal structs differ');
    b = a; b(1).value = 0.5 + eps(0.5); assert(~same_bits(a, b), 'RC:repeat', 'selftest: last bit missed');
    b = a; b(1).value = -0; c = a; c(1).value = 0; assert(~same_bits(b, c), 'RC:repeat', 'selftest: signed zero missed');
    b = a; b(2).value = 1; assert(~same_bits(a, b), 'RC:repeat', 'selftest: NaN against number missed');
    b = a; b(1).pkt(2, 1) = 4; assert(~same_bits(a, b), 'RC:repeat', 'selftest: packet log missed');
    b = a; b(1).pkt = double(b(1).pkt); assert(~same_bits(a, b), 'RC:repeat', 'selftest: class missed');
    b = a; b(2).name = 'z'; assert(~same_bits(a, b), 'RC:repeat', 'selftest: name missed');
    fprintf('rc repeat selftest: PASS\n');
end
