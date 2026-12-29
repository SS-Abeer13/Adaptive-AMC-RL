function T = ps_table72(tab36)
% ps_table72  The stored 36-cell table (slack bin, delay, speed, busy) on the finer time ranges.
% Slack = D - age with D = 10: ages 0; 1; 2; 3-4 are slack bin 3, ages 5-7 bin 2, ages 8-9 bin 1.
    T = tab36([3 3 3 3 2 1], :, :, :);
end
