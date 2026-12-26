get_datadir();
datapath    = '../data/analyzed_video_data/';
output_root = '../data/NT_curves/';
field       = 'BowlFraction';

conditions = {'underfill', 'overfill'};
for c = 1:numel(conditions)
    cond = conditions{c};
    export_NT([datapath 'exp_' cond '.mat'], [output_root cond], field);
end

function export_NT(matfile, output_path, field)
    S = load(matfile);
    trials = S.data.Data;
    n = numel(trials);

    N = cell(1, n);
    T = cell(1, n);
    for i = 1:n
        cf   = trials{i}.CompletionFrame;
        N{i} = reshape(trials{i}.(field)(1:cf), 1, []);
        T{i} = reshape(trials{i}.Time(1:cf), 1, []);
        writematrix(N{i}, sprintf('%s_N_%d.csv', output_path, i));
        writematrix(T{i}, sprintf('%s_T_%d.csv', output_path, i));
    end

    endTimes = cellfun(@(t) t(end), T);
    [~, longest] = max(endTimes);
    Tavg = T{longest};

    Ninterp = zeros(n, numel(Tavg));
    for i = 1:n
        v = interp1(T{i}, N{i}, Tavg, 'linear');
        v(Tavg < T{i}(1))   = N{i}(1);
        v(Tavg > T{i}(end)) = N{i}(end);
        Ninterp(i, :) = v;
    end

    writematrix(mean(Ninterp, 1), sprintf('%s_N_avg.csv', output_path));
    writematrix(Tavg,             sprintf('%s_T_avg.csv', output_path));
end