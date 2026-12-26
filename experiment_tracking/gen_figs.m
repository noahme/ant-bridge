get_datadir()
SIM_DIR = '../data/matlab_sim_data';
NONPREF_DIR = fullfile(SIM_DIR, 'nonpref');  % constant-P_B runs
EXP_DIR = '../data/analyzed_video_data/';

RAFT_PARAMS = {'P_rr', 'P_rl'};
NONPREF_INDEX = [];

MAKE_PLOTS   = true;
SAVE_FIGURES = false;
OUT_DIR = '../figures';

UNDERFILL_SUBSET = [2 3 4 6 7 11 13];  % trials shown in Figs. 3A and S1A
TRIAL_GROUPS = {1:5, 6:10, 11:16};
S2_BOWL_SCALE = 6; % 1 plots the 0-1 length fraction on y axis

RED    = [1 0 0];
BLUE   = [0 0 1];
ORANGE = [0.85 0.55 0.10];

%% load data
results = load_sim_results(SIM_DIR);

underfill = load_exp(EXP_DIR, 'exp_underfill'); % .Data, .Stats
overfill = load_exp(EXP_DIR, 'exp_overfill_long_trials_removed'); % long trials removed
overfill_all = load_exp(EXP_DIR, 'exp_overfill'); % all overfill trials

%% selecting best param set
[best, results, fit] = select_best_params(results, underfill, overfill, ...
    'RaftParams', RAFT_PARAMS, 'Objective', 'curve', 'Rank', 1, ...
    'Horizon', 3600*2, 'FillValue', 1);

print_fit_summary(results, best, underfill.Stats, overfill.Stats);

%% figures
uSim = results.underfill_avgnt{best.underfill};
oSim = results.overfill_avgnt{best.overfill};
figs = struct();

% Fig. 3: normalized bridge extension, individual trials
ylab3 = 'Normalized bridge extension';
p = [exp_panel(underfill, 'MaxDist', false, UNDERFILL_SUBSET, false, 1, [0 100], ylab3), ...
     exp_panel(overfill,  'MaxDist', false, [],               false, 1, [0 100], ylab3)];
[figs.Fig3, ax] = assemble(p, 2, 1, 'Fig 3', [14 20]);
title(ax(1), 'Underfill');
title(ax(2), 'Overfill');
axi = add_inset(ax(2), exp_panel(overfill_all, 'MaxDist', false, [], false, 1), [0.55 0.10 0.40 0.40]);
xlabel(axi, ''); ylabel(axi, '');

% Fig. 8: mean bridge length, experiment vs ABM
p = [comparison_panel(underfill, uSim, true, RED), ...
     comparison_panel(overfill,  oSim, true, RED)];
[figs.Fig8, ax] = assemble(p, 1, 2, 'Fig 8', [26 11]);
title(ax(1), 'Underfill');
title(ax(2), 'Overfill');
xlabel(ax(1), 'Normalized time');
xlabel(ax(2), 'Normalized time');
add_legend(ax(2), {BLUE, RED}, {'Experiment', 'Agent-based simulation'}, 'northwest');
axi = add_inset(ax(1), comparison_panel(underfill, uSim, false, RED), [0.47 0.06 0.50 0.40]);
ylabel(axi, '');
axi = add_inset(ax(2), comparison_panel(overfill,  oSim, false, RED), [0.47 0.06 0.50 0.40]);
ylabel(axi, '');

% Fig. S1: bowl coverage
p = [exp_panel(underfill,    'BowlFraction', false, UNDERFILL_SUBSET, false, 1, [0 100]), ...
     exp_panel(underfill,    'BowlFraction', true,  UNDERFILL_SUBSET, false, 1, [0 100]), ...
     exp_panel(overfill,     'BowlFraction', false, [],               false, 1, [0 100]), ...
     exp_panel(overfill_all, 'BowlFraction', true,  [],               false, 1)];
[figs.FigS1, ax] = assemble(p, 2, 2, 'Fig S1', [22 18]);
add_inset(ax(3), exp_panel(overfill_all, 'BowlFraction', false, [], false, 1), [0.50 0.50 0.46 0.46]);

% Fig. S2: individual underfill experiments
p = gobjects(1, 6);
for g = 1:3
    p(g)   = exp_panel(underfill, 'MaxDist',      false, TRIAL_GROUPS{g}, false, 6,             [0 100]);
    p(g+3) = exp_panel(underfill, 'BowlFraction', false, TRIAL_GROUPS{g}, false, S2_BOWL_SCALE, [0 100]);
end
figs.FigS2 = assemble(p, 2, 3, 'Fig S2', [30 16]);

% Fig. S3: individual simulations
p = gobjects(1, 6);
for g = 1:3
    p(g)   = sim_traj_panel(uSim, false, 'min', TRIAL_GROUPS{g});
    p(g+3) = sim_traj_panel(oSim, false, 'min', TRIAL_GROUPS{g});
end
figs.FigS3 = assemble(p, 2, 3, 'Fig S3', [30 16]);

% Figs. S4, S5: one-at-a-time parameter sensitivity around the best fits
MAKE_RAW_TIME_VERSIONS = false;                % also make raw-time companions
ANCHOR_FIELDS = {'r', 'J', 'P', 'T', 'P_rr', 'P_rl'};  % parameters that define a run
PANEL_PARAMS  = {'P', 'P_rl', 'P_rr', 'J'};   % panel order; add 'r' for K

sens = struct();
sens.tol       = 1e-9;
sens.yScale    = 6;                           % normalized length -> cm
sens.labelFont = 14;
sens.axisFont  = 15;
sens.symbols   = struct('P', 'P_w', 'P_rl', 'P_t', 'P_rr', 'P_r', 'J', 'J', 'r', 'K');

sensU = sens;
sensU.anchor = pick_fields(uSim.params, ANCHOR_FIELDS);
sensU.params = PANEL_PARAMS;
sensO = sens;
sensO.anchor = pick_fields(oSim.params, ANCHOR_FIELDS);
sensO.params = PANEL_PARAMS(~ismember(PANEL_PARAMS, RAFT_PARAMS));  % rafting has no effect on overfill

figs.FigS4 = sensitivity_figure(results.underfill_avgnt, underfill.Stats, true, 'Fig S4', sensU);
figs.FigS5 = sensitivity_figure(results.overfill_avgnt,  overfill.Stats,  true, 'Fig S5', sensO);
if MAKE_RAW_TIME_VERSIONS
    figs.FigS4_raw = sensitivity_figure(results.underfill_avgnt, underfill.Stats, false, 'Fig S4 (raw time)', sensU);
    figs.FigS5_raw = sensitivity_figure(results.overfill_avgnt,  overfill.Stats,  false, 'Fig S5 (raw time)', sensO);
end

% Fig. S6: with vs without preferential joining
nonpref = load_sim_results(NONPREF_DIR);
uNP = pick_nonpref(nonpref.underfill_avgnt, uSim.params, NONPREF_INDEX);
oNP = pick_nonpref(nonpref.overfill_avgnt,  oSim.params, NONPREF_INDEX);
spec = {overfill, oSim, oNP, false; overfill, oSim, oNP, true; ...
        underfill, uSim, uNP, false; underfill, uSim, uNP, true};
p = gobjects(1, 4);
for k = 1:4
    p(k) = comparison_panel(spec{k, 1}, spec{k, 2}, spec{k, 4}, RED);
    sim_overlay(spec{k, 3}, spec{k, 4}, ORANGE);
end
[figs.FigS6, ax] = assemble(p, 2, 2, 'Fig S6', [22 18]);
xlabel(ax(2), 'Normalized time');
xlabel(ax(4), 'Normalized time');
add_legend(ax(1), {BLUE, RED, ORANGE}, ...
    {'Experiment', 'Simulation', 'Simulation, constant P_B'}, 'southeast');

if SAVE_FIGURES
    if exist(OUT_DIR, 'dir') ~= 7, mkdir(OUT_DIR); end
    for fn = fieldnames(figs)'
        exportgraphics(figs.(fn{1}), fullfile(OUT_DIR, [fn{1} '.pdf']), 'ContentType', 'vector');
    end
end

%% log log fig
TAU_MIN   = 0.05; % left edge of the normalized-time axis for plot
REF_SLOPE = 0.5; % dotted guide line slope; [] to hide
Y_SCALE   = 6; % normalized length -> cm
COL_EXP   = [0.20 0.45 0.80];
COL_ABM   = [0.85 0.20 0.20];
COL_GP    = [0.93 0.78 0.20];
COL_OC    = [0.55 0.10 0.10];
OC_FILE   = '../external_data/occupancy_chain.csv';
tauGrid   = logspace(log10(TAU_MIN), 0, 400);

% experiment
nE   = numel(overfill.Data);
Lexp = nan(nE, numel(tauGrid));
for i = 1:nE
    if iscell(overfill.Data), tr = overfill.Data{i}; else, tr = overfill.Data(i); end
    t = tr.Time(:);  L = tr.MaxDist(:);
    ok = ~isnan(L) & ~isnan(t) & t > 0;
    t = t(ok);  L = L(ok);
    L = L - min(L);
    tau = t / tr.CompletionTime;
    [tau, iu] = unique(tau);  L = L(iu);
    Lexp(i, :) = interp1(tau, L, tauGrid);
end

% ABM
ct   = oSim.completion_times(:);
nS   = numel(ct);
Lsim = nan(nS, numel(tauGrid));
for k = 1:nS
    if iscell(oSim.lengths)
        L = oSim.lengths{k}(:);
    elseif size(oSim.lengths, 1) == nS
        L = oSim.lengths(k, :)';
    else
        L = oSim.lengths(:, k);
    end
    t = oSim.raw_time(:);
    m = min(numel(t), numel(L));  t = t(1:m);  L = L(1:m);
    ok = ~isnan(L) & ~isnan(t) & t > 0;
    t = t(ok);  L = L(ok);
    tau = t / ct(k);
    [tau, iu] = unique(tau);  L = L(iu);
    Lsim(k, :) = interp1(tau, L, tauGrid);
end

meanExp = mean(Lexp, 1, 'omitnan') * Y_SCALE;
meanSim = mean(Lsim, 1, 'omitnan') * Y_SCALE;
meanExp(meanExp <= 0) = NaN;
meanSim(meanSim <= 0) = NaN;

% growth process model
GP_s     = (0.259 / 2)^2 * pi;
GP_c     = 0.259 * 0.67;
GP_R     = 7;
GP_H0    = 0;
GP_tmax  = 5000;
GP_H_end = 6;
GP_N     = 50;
gp_odefun    = @(t, H) growth_rate(t, H, GP_N, GP_c, GP_s, GP_R);
gp_event_fun = @(t, H) hit_R_event(t, H, GP_H_end);
gp_opts  = odeset('Events', gp_event_fun, 'RelTol', 1e-8, 'AbsTol', 1e-10, 'MaxStep', 0.01);
[tGP, HGP] = ode45(gp_odefun, [0 GP_tmax], GP_H0, gp_opts);
[tauGP, iu] = unique(tGP / tGP(end)); % t* = time to reach H_end
curveGP = interp1(tauGP, HGP(iu), tauGrid); % already in cm

% occupancy chain
M   = readmatrix(OC_FILE);
tOC = M(1, :);
LOC = M(3, :) * Y_SCALE;
ok  = ~isnan(tOC) & ~isnan(LOC);
tOC = tOC(ok);  LOC = LOC(ok);
jEnd  = find(LOC >= max(LOC) - 1e-9, 1); % first time the chain reaches full length
tauOC = tOC / tOC(jEnd);
[tauOC, iu] = unique(tauOC);  LOC = LOC(iu);
curveOC = interp1(tauOC, LOC, tauGrid);
curveOC(curveOC <= 0) = NaN;

% figure
fig = figure('Name', 'Overfill growth, log-log', 'NumberTitle', 'off', ...
             'Color', 'w', 'Units', 'centimeters', 'Position', [2 2 12 11]);
ax = axes(fig);  hold(ax, 'on');
if ~isempty(REF_SLOPE)
    plot(ax, tauGrid, 0.4 * Y_SCALE * tauGrid .^ REF_SLOPE, ':', ...
         'Color', [0.6 0.6 0.6], 'LineWidth', 1.5);
end
plot(ax, tauGrid, curveOC, '-', 'Color', COL_OC,  'LineWidth', 2);
plot(ax, tauGrid, curveGP, '-', 'Color', COL_GP,  'LineWidth', 2);
plot(ax, tauGrid, meanSim, '-', 'Color', COL_ABM, 'LineWidth', 2);
plot(ax, tauGrid, meanExp, '-', 'Color', COL_EXP, 'LineWidth', 2);
hold(ax, 'off');

allY = [meanExp meanSim curveGP curveOC];  allY = allY(allY > 0);
set(ax, 'XScale', 'log', 'YScale', 'log', 'FontSize', 15, 'LineWidth', 1.5, ...
        'Box', 'off', 'TickDir', 'out', ...
        'XTick', [TAU_MIN 0.25 0.5 0.75 1], 'YTick', 1:6);
xlim(ax, [TAU_MIN 1]);
ylim(ax, [0.9 * min(allY), Y_SCALE]);
xlabel(ax, 'Normalized Time $t / t^{*}$', 'Interpreter', 'latex', 'FontSize', 20);
ylabel(ax, 'Bridge Length (cm)', 'FontSize', 20);
figs.FigGrowthLogLog = fig;
fprintf('Log-log growth figure: %d experimental trials, %d simulations\n', nE, nS);

%% functions
function results = load_sim_results(folder)
files = dir(fullfile(folder, '*.mat'));
results = struct;
for k = 1:numel(files)
    tokens = strsplit(files(k).name(1:end-4), '__');
    type = tokens{3};
    if ~isfield(results, type)
        results.(type) = {};
    end
    results.(type){end+1} = load(fullfile(folder, files(k).name));
end
end

function d = load_exp(dirPath, name)
S = load([dirPath name '.mat']);
d = S.data;
end

function print_fit_summary(results, best, underfill_stats, overfill_stats)
u = results.underfill_avgnt{best.underfill};
o = results.overfill_avgnt{best.overfill};
fprintf('best underfill params (%d):\n', best.underfill)
disp(u.params)
fprintf('best overfill params (%d):\n', best.overfill)
disp(o.params)
end

% panel makers
function fig = exp_panel(D, field, plotMean, trials, normTime, yScale, xl, ylab)
if nargin < 8
    switch field
        case 'MaxDist',      ylab = 'Distance (cm)';
        case 'BowlFraction', ylab = 'Fraction of bowl coverage';
    end
end
plotExpData(D.Data, field, ylab, '', true, plotMean, trials, [0 0 1], ...
            'min', 200000, 27, 15, normTime, yScale);
if nargin >= 7 && ~isempty(xl)
    xlim(xl);
end
fig = gcf;
end

function sim_overlay(S, normTime, color)
if normTime
    plotSimData(false, 6, '', S, 'norm_time', 'norm_avg_length', [], color, 'std_norm_length');
else
    plotSimData(false, 6, 'min', S, 'raw_time', 'avg_length', [], color, 'std_length');
end
end

function fig = comparison_panel(D, S, normTime, simColor)
fig = exp_panel(D, 'MaxDist', true, [], normTime, 6);
sim_overlay(S, normTime, simColor);
end

function fig = sim_traj_panel(S, normTime, timeUnit, trials)
if normTime
    plotSimData(true, 6, timeUnit, S, 'norm_time', 'norm_lengths', trials);
else
    plotSimData(true, 6, timeUnit, S, 'raw_time', 'lengths', trials);
end
fig = gcf;
end

function S = pick_nonpref(sims, bestParams, idx)
if ~isempty(idx)
    S = sims{idx};
elseif numel(sims) == 1
    S = sims{1};
else
    m = find(cellfun(@(s) isequal(s.params, bestParams), sims));
    if ~isscalar(m)
        error(['Could not match a constant-P_B run to the best-fit params ' ...
               '(%d matches). Set NONPREF_INDEX.'], numel(m));
    end
    S = sims{m};
end
end

% figure assembly
function [fig, ax] = assemble(panels, nRows, nCols, name, sizeCm)
fig = figure('Name', name, 'NumberTitle', 'off', 'Color', 'w', ...
             'Units', 'centimeters', 'Position', [2 2 sizeCm]);
match_page_to_figure(fig, sizeCm);
n = numel(panels);
pos = cell(1, n);
for k = 1:n
    pos{k} = get(subplot(nRows, nCols, k), 'Position');
end
delete(findobj(fig, 'Type', 'axes'));

ax = gobjects(1, n);
for k = 1:n
    ax(k) = copy_axes(panels(k), fig, pos{k});
    text(ax(k), -0.14, 1.06, char('A' + k - 1), 'Units', 'normalized', ...
         'FontSize', 14, 'FontWeight', 'bold');
end
close(panels);
end

function axIn = add_inset(hostAx, srcFig, rel)
p = hostAx.Position;
pos = [p(1) + rel(1)*p(3), p(2) + rel(2)*p(4), rel(3)*p(3), rel(4)*p(4)];
axIn = copy_axes(srcFig, hostAx.Parent, pos);
axIn.FontSize = 0.8 * hostAx.FontSize;
title(axIn, '');
close(srcFig);
end

function axNew = copy_axes(srcFig, dstFig, pos)
axSrc = findobj(srcFig, 'Type', 'axes');
if numel(axSrc) > 1 % keep the largest axes
    [~, i] = max(arrayfun(@(a) prod(a.Position(3:4)), axSrc));
    axSrc = axSrc(i);
end
lg = findobj(srcFig, 'Type', 'legend');
if isscalar(lg) && numel(findobj(srcFig, 'Type', 'axes')) == 1
    h = copyobj([lg, axSrc], dstFig);
    axNew = h(2);
else
    axNew = copyobj(axSrc, dstFig);
end
axNew.Units = 'normalized';
axNew.Position = pos;
end

function add_legend(ax, colors, labels, loc)
h = gobjects(1, numel(colors));
for k = 1:numel(colors)
    c = findobj(ax, 'Type', 'line', 'Color', colors{k});
    if isempty(c)
        warning('No line with color %s; legend skipped.', mat2str(colors{k}));
        return
    end
    h(k) = c(1);
end
legend(ax, h, labels, 'Location', loc);
end

function fig = name_fig(fig, str)
set(fig, 'Name', str, 'NumberTitle', 'off');
end

function match_page_to_figure(fig, sizeCm)
set(fig, 'PaperUnits', 'centimeters', 'PaperSize', sizeCm, ...
         'PaperPositionMode', 'manual', 'PaperPosition', [0 0 sizeCm]);
end

function dHdt = growth_rate(~, H, N, c, s, R)
    H_val = max(H, 1e-6);
    if H_val >= R
        dHdt = 0;
        return;
    end
    B = exp(H_val / R) / exp(1) * 0.99 + 0.01;
    dHdt = N * (c / (2 * pi * s)) * B / (H_val * (R - H_val));
end

function [value, isterminal, direction] = hit_R_event(~, H, R)
    value = H - (R - 1e-4);
    isterminal = 1;
    direction = 1;
end

% parameter sensitivity (Figs. S4, S5)
function fig = sensitivity_figure(sims, stats, useNorm, name, opt)
nP     = numel(opt.params);
nCols  = 2;
nRows  = ceil(nP / nCols);
sizeCm = [22 9*nRows];
fig = figure('Name', name, 'NumberTitle', 'off', 'Color', 'w', ...
             'Units', 'centimeters', 'Position', [2 2 sizeCm]);
match_page_to_figure(fig, sizeCm);

if useNorm
    tExp = stats.NormTime;
    yExp = stats.NormMeanBridgeLengthOverTime * opt.yScale;
else
    tExp = stats.AvgTime / 60;
    yExp = stats.MeanBridgeLengthOverTime * opt.yScale;
end

for k = 1:nP
    prm = opt.params{k};
    sym = opt.symbols.(prm);
    [idx, vals] = one_at_a_time(sims, opt.anchor, prm, opt.tol);
    n = numel(idx);

    ax = subplot(nRows, nCols, k);
    hold(ax, 'on');
    c = parula(256);                          % drop the light-yellow end
    cols = c(round(linspace(1, 180, max(n, 2))), :);

    h = gobjects(1, n + 1);
    h(1) = plot(ax, tExp, yExp, 'k', 'LineWidth', 1.5);
    xMax = max(tExp);
    for j = 1:n
        [t, y] = sim_curve(sims{idx(j)}, useNorm, opt.yScale);
        h(j + 1) = plot(ax, t, y, 'Color', cols(j, :), 'LineWidth', 2);
        xMax = max(xMax, max(t));
    end

    ax.FontSize = opt.axisFont;
    ax.Box = 'on';
    labels = [{'Experiment'}, arrayfun(@(v) sprintf('%s = %g', sym, v), vals, 'UniformOutput', false)];
    lg = legend(ax, h, labels, 'Location', 'southeast', 'Box', 'off', 'FontSize', opt.axisFont);
    lg.ItemTokenSize = [15 18];
    title(ax, sprintf('Varying parameter %s', sym), 'FontSize', opt.axisFont, 'FontWeight', 'normal');
    ylabel(ax, 'Distance (cm)', 'FontSize', opt.labelFont);
    if useNorm
        xlabel(ax, 'Normalized time', 'FontSize', opt.labelFont);
        xlim(ax, [0 1]);
    else
        xlabel(ax, 'Time (min)', 'FontSize', opt.labelFont);
        xlim(ax, [0 xMax]);
    end
    ylim(ax, [0 opt.yScale]);
    hold(ax, 'off');
    text(ax, -0.14, 1.06, char('A' + k - 1), 'Units', 'normalized', ...
         'FontSize', 14, 'FontWeight', 'bold');
end
end

function [t, y] = sim_curve(S, useNorm, yScale)
% mean bridge length for one parameter set, in cm
if useNorm
    t = S.norm_time;      y = S.norm_avg_length;
else
    t = S.raw_time / 60;  y = S.avg_length;
end
m = min(numel(t), numel(y));
t = t(1:m);
y = y(1:m) * yScale;
end

function [idx, vals] = one_at_a_time(sims, anchor, prm, tol)
% runs matching the anchor on every field except prm, sorted by prm
fields = fieldnames(anchor);
others = setdiff(fields, prm);
idx  = [];
vals = [];
for i = 1:numel(sims)
    P = sims{i}.params;
    if ~all(isfield(P, fields)), continue, end
    if all(cellfun(@(f) abs(double(P.(f)) - double(anchor.(f))) <= tol, others))
        idx(end+1)  = i;                 %#ok<AGROW>
        vals(end+1) = double(P.(prm));   %#ok<AGROW>
    end
end
[vals, keep] = unique(vals);
if numel(keep) < numel(idx)
    warning('Duplicate runs for %s in the sweep; using the first of each.', prm);
end
idx = idx(keep);
end

function A = pick_fields(P, names)
A = struct();
for k = 1:numel(names)
    A.(names{k}) = P.(names{k});
end
end