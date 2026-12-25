function y = a17_bits_equal(n1, n2)
% a17_bits_equal  Two dlnetworks have bit-identical learnables (as rs/rs_train.m).
    L1 = n1.Learnables; L2 = n2.Learnables;
    y = height(L1) == height(L2);
    for k = 1:height(L1)
        if ~y, return; end
        v1 = extractdata(L1.Value{k}); v2 = extractdata(L2.Value{k});
        y = isequal(class(v1), class(v2)) && isequal(size(v1), size(v2)) && ...
            isequal(typecast(v1(:), 'uint32'), typecast(v2(:), 'uint32'));
    end
end
