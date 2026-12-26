get_datadir()
T_SKIP = 0;
EXP_FIT_RANGE = [0.05 0.3];
FIT_OBJECTIVE = 'curve';
datapath    = '../data/analyzed_video_data/';
simfolder   = '/Users/noah/CRABLab/ant github/AntBridge/data/matlab_sim_data';
time_field  = 'Time';
proto_field = 'NumBridges';
join_file   = '../external_data/individual_join_tracking.csv';
cov_field   = 'BowlFraction';
len_field   = 'MaxDist';
raft_params = {'P_rr', 'P_rl'}; % rafting parameters

uf = load([datapath 'exp_underfill.mat']);                     underfill    = uf.data;
of = load([datapath 'exp_overfill_long_trials_removed.mat']);  overfill     = of.data;
oa = load([datapath 'exp_overfill.mat']);                      overfill_all = oa.data;

% sim sweep + best-fitting parameter set, chosen separately per condition
% overfill restricted to the lowest rafting-parameter values
files = dir(fullfile(simfolder, '*.mat'));
results = struct;
for k = 1:numel(files)
    tokens = strsplit(files(k).name(1:end-4), '>');
    type = tokens{3};
    S = load(fullfile(simfolder, files(k).name));
    if ~isfield(results, type); results.(type) = {}; end
    results.(type){end+1} = S;
end
[best, results] = select_best_params(results, underfill, overfill, ...
    'Objective', FIT_OBJECTIVE, 'RaftParams', raft_params);

% experimental sets reported below; simcond = which best-fit set each uses
data    = {underfill, overfill, overfill_all};
labels  = {'Underfill', 'Overfill (<= 2 h)', 'Overfill (all)'};
simcond = {'underfill', 'overfill', 'overfill'};
nC      = numel(data);

%% best-fit parameter sets
section('Best-fit ABM parameter sets');
for c = 1:2
    fprintf('  %s (set %d):\n', labels{c}, best.(simcond{c}));
    disp(results.([simcond{c} '_avgnt']){best.(simcond{c})}.params);
end

%% peak number of proto-bridges
section('Peak number of proto-bridges');
pk = cell(1, nC); tp = cell(1, nC);
for c = 1:nC
    pk{c} = trial_vals(data{c}.Data, proto_field, @max);
    tp{c} = trial_peak_time(data{c}.Data, proto_field, time_field);
    pk{c} = pk{c}(~isnan(pk{c}));
    tp{c} = tp{c}(~isnan(tp{c}));
    fprintf('  %-18s %.2f +/- %.2f (n = %d), peak at %.1f +/- %.1f min\n', ...
        labels{c}, mean(pk{c}), std(pk{c}), numel(pk{c}), ...
        mean(tp{c})/60, std(tp{c})/60);
end
fprintf('\n');
for c = 2:nC
    welch(sprintf('Peak count, Underfill vs %s', labels{c}), pk{1}, pk{c}, '');
    welch(sprintf('Peak time,  Underfill vs %s', labels{c}), tp{1}/60, tp{c}/60, ' min');
end

%% completion time
section('Completion time (min)');
for c = 1:nC
    t = data{c}.Stats.CompletionTimesSec(:) / 60;
    fprintf('  %-18s %.2f +/- %.2f (n = %d), CV = %.3f\n', labels{c}, ...
        mean(t), std(t), numel(t), std(t, 'omitnan') / mean(t, 'omitnan'));
end

section('Completion time of every trial (min)');
for c = 1:nC
    D = data{c}.Data;
    fprintf('  %s (n = %d):\n', labels{c}, numel(D));
    for i = 1:numel(D)
        tr = getel(D, i);
        fname = '';
        if isfield(tr, 'FileName'); fname = tr.FileName; end
        fprintf('    %2d  %-40s %7.1f\n', i, fname, tr.CompletionTime / 60);
    end
end

%% ABM vs experiment timing
section('ABM vs experiment: completion time (min)');
for c = 1:nC
    sim  = results.([simcond{c} '_avgnt']){best.(simcond{c})}.completion_times(:) / 60;
    exp_ = data{c}.Stats.CompletionTimesSec(:) / 60;
    fprintf('  %s (best-fit %s set %d)\n', labels{c}, simcond{c}, best.(simcond{c}));
    fprintf('    sim: %.2f +/- %.2f (n = %d)\n', mean(sim),  std(sim),  numel(sim));
    fprintf('    exp: %.2f +/- %.2f (n = %d)\n', mean(exp_), std(exp_), numel(exp_));
    welch('    sim vs exp', sim, exp_, ' min');
end

section('Completion time of every simulation run, best-fit sets (min)');
for c = 1:2
    sim_ct = results.([simcond{c} '_avgnt']){best.(simcond{c})}.completion_times;
    fprintf('  %s, set %d (n = %d):\n', labels{c}, best.(simcond{c}), numel(sim_ct));
    for i = 1:numel(sim_ct)
        fprintf('    %2d  %7.1f\n', i, sim_ct(i) / 60);
    end
end

%% scaling exponents
section('Early-regime scaling exponent of bridge length');
for c = 1:nC
    [b, used] = scaling_exponents(data{c}.Data, data{c}.Stats.CompletionTimesSec(:), ...
                                  len_field, time_field, EXP_FIT_RANGE, T_SKIP);
    if isempty(b)
        fprintf('  %-18s no trials with enough points in the window\n', labels{c});
    else
        fprintf('  %-18s %.3f +/- %.3f (n = %d), range [%.3f, %.3f]\n', ...
            labels{c}, mean(b), std(b), numel(b), min(b), max(b));
    end
end

%% joining GLMM
% binomial GLMM: probability of joining a bridge vs distance from rim (cm),
% video (trial) as random intercept, fit separately per fill type.
section('Binomial GLMM: P(join) ~ distance from rim + (1 | trial)');
J = readtable(join_file, 'VariableNamingRule', 'preserve');
J.joined_bin = double(strcmpi(strtrim(string(J.joined)), 'yes'));
J.trial      = categorical(string(J.video));
J.dist       = J.distance_cm;
J.fill       = lower(strtrim(string(J.fill_type)));

% drop rows with missing outcome or distance
bad = ismissing(string(J.joined)) | strtrim(string(J.joined)) == "" | isnan(J.dist);
if any(bad); fprintf('  (dropped %d rows with missing joined/distance)\n', sum(bad)); end
J = J(~bad, :);

fills = {'underfill', 'overfill'};
for c = 1:numel(fills)
    Jc = J(J.fill == fills{c}, :);
    glme = fitglme(Jc, 'joined_bin ~ 1 + dist + (1|trial)', ...
        'Distribution', 'Binomial', 'Link', 'logit', 'FitMethod', 'Laplace');
    fe = glme.Coefficients;
    i  = strcmp(fe.Name, 'dist');
    b  = fe.Estimate(i);  se = fe.SE(i);
    z  = b / se;
    p1 = normcdf(-z);                 % one-tailed, H1: beta > 0
    p2 = 2 * normcdf(-abs(z));        % two-tailed, for reference
    fprintf('  %-10s beta = %.3f/cm (SE %.3f), OR/cm = %.3f, z = %.2f, p = %.2g (one-tailed), %.2g (two-tailed); n = %d ants, %d trials\n', ...
        fills{c}, b, se, exp(b), z, p1, p2, height(Jc), numel(categories(removecats(Jc.trial))));
end
fprintf('\n');

%% completion rate (Fisher)
section('Completion rate: underfill vs overfill (Fisher exact, two-tailed)');
% {label, [overfill completed, overfill total], [underfill completed, underfill total]}
rate_sets = { ...
    'All observed outcomes (overfill confirmed up to 12 h)', [11 12], [19 31]; ...
    'Completed within 2 h (same window for both)',            [ 7 12], [19 31]};
for k = 1:size(rate_sets, 1)
    o = rate_sets{k, 2};  u = rate_sets{k, 3};
    tbl = [o(1), o(2) - o(1);      % overfill:  completed, failed
           u(1), u(2) - u(1)];     % underfill: completed, failed
    [~, p, st] = fishertest(tbl);
    fprintf('  %s\n', rate_sets{k, 1});
    fprintf('    overfill %d/%d (%.0f%%), underfill %d/%d (%.0f%%)\n', ...
        o(1), o(2), 100 * o(1) / o(2), u(1), u(2), 100 * u(1) / u(2));
    fprintf('    Fisher exact: p = %.3f, odds ratio = %.2f, 95%% CI [%.2f, %.2f]\n', ...
        p, st.OddsRatio, st.ConfidenceInterval(1), st.ConfidenceInterval(2));
end

%% spread of normalized-time trajectories
% Rough measure of timescale invariance: variance across trials of bridge
% length at each t/t*, averaged over t/t* in [0, 1]. Smaller = trajectories
% collapse more tightly once time is rescaled.
section('Spread of length vs normalized time (mean across-trial variance over t/t* in [0,1])');

% experiments: underfill, overfill (<= 2 h), overfill (all trials)
for c = 1:nC
    X  = data{c}.Stats.NormTimeLengthCurves;              % trials x time, length in [0,1]
    v  = var(X, 0, 1, 'omitnan');                         % variance at each t/t*
    mv = mean(v, 'omitnan');
    fprintf('  %-18s exp: mean var = %.4f, RMS SD = %.2f cm (n = %d trials)\n', ...
        labels{c}, mv, sqrt(mv) * 6, size(X, 1));
end

% simulations: best-fit set for each condition, across runs
for c = 1:2
    S  = results.([simcond{c} '_avgnt']){best.(simcond{c})};
    X  = S.norm_lengths;
    nR = numel(S.completion_times);
    if iscell(X)
        X = cell2mat(cellfun(@(r) r(:)', X(:), 'UniformOutput', false));
    elseif size(X, 1) ~= nR && size(X, 2) == nR
        X = X';                                           % rows = runs
    end
    tn   = S.norm_time(:)';
    m    = min(numel(tn), size(X, 2));
    keep = tn(1:m) >= 0 & tn(1:m) <= 1;
    v    = var(X(:, keep), 0, 1, 'omitnan');
    mv   = mean(v, 'omitnan');
    fprintf('  %-18s sim: mean var = %.4f, RMS SD = %.2f cm (n = %d runs, set %d)\n', ...
        labels{c}, mv, sqrt(mv) * 6, size(X, 1), best.(simcond{c}));
end

%% constant-P_B (non-preferential) vs best-fit ABM timing
% Two-tailed Welch tests on simulated completion times, constant-P_B runs vs
% the distance-dependent best-fit set, per condition. Loading and run
% matching follow fit_and_plot_abm.m. Positive t = constant P_B slower.
section('ABM completion time: constant P_B vs distance-dependent P_B (min)');
NONPREF_DIR   = fullfile(simfolder, 'nonpref');
NONPREF_INDEX = [];   % [] = auto-match best-fit params (as in fit_and_plot_abm.m)

nonpref = struct;
npfiles = dir(fullfile(NONPREF_DIR, '*.mat'));
for k = 1:numel(npfiles)
    tokens = strsplit(npfiles(k).name(1:end-4), '>');
    type = tokens{3};
    if ~isfield(nonpref, type); nonpref.(type) = {}; end
    nonpref.(type){end+1} = load(fullfile(NONPREF_DIR, npfiles(k).name));
end

conds = {'underfill', 'overfill'};
for c = 1:2
    P  = results.([conds{c} '_avgnt']){best.(conds{c})};
    NP = pick_nonpref(nonpref.([conds{c} '_avgnt']), P.params, NONPREF_INDEX);

    [ctP,  okP,  nanP,  lastP]  = sim_completion(P);
    [ctNP, okNP, nanNP, lastNP] = sim_completion(NP);

    fprintf('  %s (best-fit set %d)\n', conds{c}, best.(conds{c}));
    print_ct('distance-dependent', ctP,  okP,  nanP,  lastP);
    print_ct('constant P_B',       ctNP, okNP, nanNP, lastNP);
    welch('    all runs with a completion time', ctNP, ctP, ' min');
    if sum(okNP) >= 2 && sum(okP) >= 2
        welch('    excl. no completion / last frame', ctNP(okNP), ctP(okP), ' min');
    else
        fprintf('    excl. no completion / last frame: too few runs to test\n');
    end
end

%% Bridge orientation relative to the nest (KS vs uniform)
% points come from collect_bridge_points.m
scriptDir  = fileparts(mfilename('fullpath'));
pointsFile = fullfile(scriptDir, '..', 'data', 'bridge_screenshots', ...
                      'bridge_angle_points.mat');
S    = load(pointsFile, 'pts');
keys = fieldnames(S.pts);
ang  = cellfun(@(k) angle_diff(S.pts.(k)), keys);   % radians, in [0, pi]

U  = ang(startsWith(keys, 'underfill_bridges_'));
O  = ang(startsWith(keys, 'overfill_bridges_'));
OL = ang(startsWith(keys, 'overfill_long_bridges_'));

groups = { ...
    'Underfill',           U; ...
    'Overfill',            O; ...
    'Overfill incl. long', [O; OL]};

unif = makedist('Uniform', 'lower', 0, 'upper', pi);

fprintf('\n=== KS test: bridge-home angle vs uniform on [0, pi] ===\n');
for g = 1:size(groups, 1)
    x = groups{g, 2};
    n = numel(x);
    if n < 2
        fprintf('  %-20s n = %d, too few to test\n', groups{g, 1}, n);
        continue
    end
    [~, p, D] = kstest(x, 'CDF', unif);
    fprintf('  %-20s n = %2d   D = %.3f   p = %.3f   mean = %5.1f deg\n', ...
        groups{g, 1}, n, D, p, rad2deg(mean(x)));
end


%% helpers
function section(title)
fprintf('\n=== %s ===\n', title);
end

function welch(label, x, y, unit)
% Two-tailed Welch t-test, printed on one line.
[~, p, ci, stats] = ttest2(x, y, 'Vartype', 'unequal');
fprintf('  %s: t(%.1f) = %.2f, p = %.3f, 95%% CI of difference [%.2f, %.2f]%s\n', ...
    label, stats.df, stats.tstat, p, ci(1), ci(2), unit);
end

function [h, p, ksstat] = test_uniform(data, a, b, alpha)
if nargin < 4
    alpha = 0.05;
end
data = data(:);           % column vector
data = data(~isnan(data));
[h, p, ksstat] = kstest(data, 'CDF', [data, (data - a) / (b - a)], 'Alpha', alpha);
end

function v = trial_vals(D, field, fn)
v = nan(numel(D), 1);
for i = 1:numel(D)
    tr = getel(D, i);
    y = tr.(field); y = y(~isnan(y));
    if ~isempty(y); v(i) = fn(y); end
end
end

function t = trial_peak_time(D, field, time_field)
t = nan(numel(D), 1);
for i = 1:numel(D)
    tr = getel(D, i);
    y = tr.(field)(:); tt = tr.(time_field)(:);
    [~, j] = max(y);
    t(i) = tt(j);
end
end

function [b, used] = scaling_exponents(D, tc_sec, len_field, time_field, win, t_skip)
% Early-regime power-law exponent per trial.
%   D          : trials (struct array or cell)
%   tc_sec     : completion time of each trial (sec), same order as D
%   win        : rescaled-time window, default [0.05 0.3]
%   t_skip     : initial time to discard (sec), default 60
if nargin < 5 || isempty(win);    win = [0.05 0.3]; end
if nargin < 6 || isempty(t_skip); t_skip = 60;      end
assert(numel(tc_sec) == numel(D), 'completion times must align with trials');

b = []; used = [];
for i = 1:numel(D)
    if isnan(tc_sec(i)); continue; end
    tr = getel(D, i);
    L = tr.(len_field)(:); t = tr.(time_field)(:);

    ok = ~isnan(L) & ~isnan(t) & t > t_skip;     % remove first minute
    L = L(ok); t = t(ok);
    if isempty(L); continue; end

    L = L - min(L);                              % subtract min of remaining trajectory
    tau = t / tc_sec(i);                         % rescaled time (t from trial start)

    keep = tau >= win(1) & tau <= win(2) & L > 0;  % L > 0 drops the frame(s) at the min
    if sum(keep) < 10; continue; end

    c = polyfit(log(tau(keep)), log(L(keep)), 1);
    b(end+1,1) = c(1);    %#ok<AGROW>
    used(end+1,1) = i;    %#ok<AGROW>
end
end

function el = getel(D, i)
if iscell(D); el = D{i}; else; el = D(i); end
end

function S = pick_nonpref(sims, bestParams, idx)
% Same rule as fit_and_plot_abm.m: explicit index, the only run, or the
% run whose params equal the best-fit params.
if ~isempty(idx)
    S = sims{idx};
elseif numel(sims) == 1
    S = sims{1};
else
    m = find(cellfun(@(s) isequal(s.params, bestParams), sims));
    if ~isscalar(m)
        error('Could not match a constant-P_B run to the best-fit params (%d matches). Set NONPREF_INDEX.', numel(m));
    end
    S = sims{m};
end
end

function [ct, valid, nNaN, nLast] = sim_completion(S)
% Completion times (min) per run; valid = completed before the final frame.
ct = S.completion_times(:);
t  = S.raw_time(:);  t = t(~isnan(t));
dt = median(diff(t));
isNaN  = isnan(ct);
isLast = ~isNaN & ct >= t(end) - 0.5 * dt;   % within half a frame of the end
valid  = ~isNaN & ~isLast;
nNaN   = sum(isNaN);
nLast  = sum(isLast);
ct     = ct / 60;
end

function print_ct(label, ct, ok, nNaN, nLast)
fprintf('    %-20s all: %.2f +/- %.2f (n = %d) | excl.: %.2f +/- %.2f (n = %d); %d no completion, %d on last frame\n', ...
    label, mean(ct, 'omitnan'), std(ct, 'omitnan'), sum(~isnan(ct)), ...
    mean(ct(ok)), std(ct(ok)), sum(ok), nNaN, nLast);
end

function v = trial_vals_precompletion(D, field, fn)
% Like trial_vals, but only over frames 1:CompletionFrame (inclusive).
v = nan(numel(D), 1);
for i = 1:numel(D)
    tr = getel(D, i);
    cf = tr.CompletionFrame;
    y  = tr.(field)(:);
    if isempty(cf) || cf < 1, continue; end
    y = y(1:min(cf, numel(y)));
    y = y(~isnan(y));
    if ~isempty(y); v(i) = fn(y); end
end
end

function d = angle_diff(p)
% Unsigned angle at the food between bridge base and home, in [0, pi]
vb = p.bridge - p.food;
vh = p.home   - p.food;
d  = abs(atan2(vb(1) * vh(2) - vb(2) * vh(1), dot(vb, vh)));
end