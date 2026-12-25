function chosen_mcs = mlpq_best_mcs(net, obs19, ref_u, minC, maxC, cand_offsets, bits_rem, n_rb, base_off)
% mlpq_best_mcs  Section 5: argmax of the neural value model over the action set, with the
% candidates, merging and tie rule of evalPolicy_d.m:dq_best_mcs. net: mu, sd (1x22), w1, b1,
% w2, b2, w3, b3 (single), as train_a17_nn.py writes them.
    cand_cqi = max(minC, min(maxC, ref_u + cand_offsets));
    cand_mcs = max(0, min(14, cand_cqi - 1));
    distinct_mcs = sort(unique(cand_mcs), 'ascend');
    max_q = -Inf; chosen_mcs = distinct_mcs(1);
    for k = 1:numel(distinct_mcs)
        mc = distinct_mcs(k);
        dl = cand_offsets(cand_mcs == mc) - base_off;
        [~, ix] = min(abs(dl) + 1e-6 * (dl > 0)); d = dl(ix);
        ub = min(tbsFromMCSandRB_v17(mc, n_rb), bits_rem);
        x = (single([obs19, d, mc, ub]) - net.mu) ./ net.sd;
        h = max(0, net.w1 * x(:) + net.b1(:));
        h = max(0, net.w2 * h + net.b2(:));
        q = double(net.w3 * h + net.b3(:));
        if q > max_q + 1e-12
            max_q = q; chosen_mcs = mc;
        end
    end
end
