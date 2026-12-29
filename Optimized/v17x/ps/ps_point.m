function P = ps_point(cfg, point)
% ps_point  Environments and stored rules of one operating point.
%   P.envC : calibration environment. main: that of the stored searches (rc_calib_traces);
%            g2, g3: a17_point, so the packet sizes are the final ones.
%   P.envE : evaluation environment of the rules (main: of the stored Fixed rule)
%   P.fixed_off : stored Fixed offset.  P.stored : the stored rules (name, ptype, env)
%   P.n_cal, P.min_cell : calibration traces and decisions below which a cell is not searched
    A = a17_point(point);
    P = struct('point', point, 'o', A.o);
    rule = @(n) A.rules(strcmp({A.rules.name}, n));
    if strcmp(point, 'main')
        [~, P.envC] = rc_calib_traces(cfg, 0);
        P.stored = [rule('Fixed'), rule('Context-joint-500')];
        P.envE = P.stored(1).env; P.fixed_off = P.stored(1).env.fixed_offset;
        P.n_cal = 500; P.min_cell = 200;
    else
        P.envC = A.env; P.envE = A.env; P.fixed_off = A.base_off;
        P.stored = rule('Combined');
        P.n_cal = 200; P.min_cell = 80;
    end
end
