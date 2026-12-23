%% make_figs_S4_S5.m
% One-at-a-time sensitivity of the mean simulated bridge-length curve to the
% free ABM parameters (Fig. S4: underfill, Fig. S5: overfill). Each panel
% varies one parameter while all others are held at that condition's anchor.
% By default the anchors are the best-fit sets from select_best_params.m,
% chosen separately for underfill and overfill. The experimental mean curve
% is shown in black.
%
% Rafting parameters (P_rr, P_rl) do not affect overfill dynamics, so Fig. S5
% has no panels for them, and the overfill anchor holds them at their lowest
% swept values (the subset the overfill fit uses).
%
% Formatting matches the plotExpData-based figures: axis font 15, label font
% 27, line width 2, box on, no grid, lengths in cm (normalized length x 6).

%% ---------------------------------------------------------------- settings
SIM_DIR = '../data/matlab_sim_data';
EXP_DIR = '../data/analyzed_video_data/';

% Parameter sets the one-at-a-time sweeps are centred on.
%   'bestfit' : per-condition best fit from select_best_params (matches
%               fit_and_plot_abm.m and paper_stats.m)
%   'manual'  : MANUAL_ANCHOR for both conditions (the values the earlier
%               Figs. S4/S5 were made with)
ANCHOR_SOURCE = 'bestfit';
MANUAL_ANCHOR = struct('r', 0.005, 'J', 50, 'P', 6, 'T', 1, 'P_rr', 3, 'P_rl', 6);
ANCHOR_FIELDS = fieldnames(MANUAL_ANCHOR)';  % parameters that define a run
TOL           = 1e-9;

RAFT_PARAMS = {'P_rr', 'P_rl'};              % no effect on overfill
FIT_RANK    = 1;                             % same as fit_and_plot_abm.m

PANEL_PARAMS = {'P', 'P_rl', 'P_rr', 'J'};   % panel order; add 'r' for K
PANEL_PARAMS_UNDERFILL = PANEL_PARAMS;
PANEL_PARAMS_OVERFILL  = PANEL_PARAMS(~ismember(PANEL_PARAMS, RAFT_PARAMS));
% Code name -> symbol in Table S1 (TeX). Check the P_rr/P_rl mapping.
PARAM_SYMBOLS = struct('P', 'P_w', 'P_rl', 'P_t', 'P_rr', 'P_r', 'J', 'J', 'r', 'K');

MAKE_RAW_TIME_VERSIONS = true;    % also build raw-time companion figures
SHOW_ANCHOR_BAND       = false;   % shade anchor-run mean +- 1 SE across runs

SAVE_FIGURES = false;
OUT_DIR      = '../figures';

opt.tol        = TOL;
opt.symbols    = PARAM_SYMBOLS;
opt.showBand   = SHOW_ANCHOR_BAND;
opt.labelFont  = 14;
opt.axisFont   = 15;
opt.lineWidth  = 2;
opt.yScale     = 6;               % normalized length -> cm
% Lower right is empty in both raw and normalized time (curves rise early in
% raw time, and lie above ~3.5 cm late in normalized time). Use 'eastoutside'
% if a legend still collides with data.
opt.legendLocation = 'southeast';

%% ------------------------------------------------------------- load data
results   = load_sim_results(SIM_DIR);
underfill = load_exp(EXP_DIR, 'exp_underfill');
overfill  = load_exp(EXP_DIR, 'exp_overfill_long_trials_removed');

%% ----------------------------------------------------------------- anchors
switch lower(ANCHOR_SOURCE)
    case 'bestfit'
        [best, results] = select_best_params(results, underfill, overfill, ...
            'Objective', 'curve', 'RaftParams', RAFT_PARAMS, 'Rank', FIT_RANK);
        anchorU = pick_fields(results.underfill_avgnt{best.underfill}.params, ANCHOR_FIELDS);
        anchorO = pick_fields(results.overfill_avgnt{best.overfill}.params,   ANCHOR_FIELDS);
    case 'manual'
        anchorU = MANUAL_ANCHOR;
        anchorO = MANUAL_ANCHOR;
        % overfill: hold rafting parameters at their lowest swept values,
        % matching the subset used by the overfill fit
        for k = 1:numel(RAFT_PARAMS)
            anchorO.(RAFT_PARAMS{k}) = min(cellfun(@(s) double(s.params.(RAFT_PARAMS{k})), ...
                                                   results.overfill_avgnt));
        end
    otherwise
        error('ANCHOR_SOURCE must be ''bestfit'' or ''manual''.');
end
fprintf('Fig S4 (underfill) anchor:\n'); disp(anchorU);
fprintf('Fig S5 (overfill) anchor:\n');  disp(anchorO);

optU = opt;  optU.anchor = anchorU;  optU.params = PANEL_PARAMS_UNDERFILL;
optO = opt;  optO.anchor = anchorO;  optO.params = PANEL_PARAMS_OVERFILL;

%% ---------------------------------------------------------------- figures
figs = struct();
figs.FigS4 = sensitivity_figure(results.underfill_avgnt, underfill.Stats, true, 'Fig S4', optU);
figs.FigS5 = sensitivity_figure(results.overfill_avgnt,  overfill.Stats,  true, 'Fig S5', optO);
if MAKE_RAW_TIME_VERSIONS
    figs.FigS4_raw = sensitivity_figure(results.underfill_avgnt, underfill.Stats, false, 'Fig S4 (raw time)', optU);
    figs.FigS5_raw = sensitivity_figure(results.overfill_avgnt,  overfill.Stats,  false, 'Fig S5 (raw time)', optO);
end

if SAVE_FIGURES
    if exist(OUT_DIR, 'dir') ~= 7, mkdir(OUT_DIR); end
    for fn = fieldnames(figs)'
        exportgraphics(figs.(fn{1}), fullfile(OUT_DIR, [fn{1} '.pdf']), 'ContentType', 'vector');
    end
end

%% ======================================================= local functions

function fig = sensitivity_figure(sims, stats, useNorm, name, opt)
nP    = numel(opt.params);
nCols = 2;
nRows = ceil(nP / nCols);
fig = figure('Name', name, 'NumberTitle', 'off', 'Color', 'w', ...
             'Units', 'centimeters', 'Position', [2 2 22 9*nRows]);
set(fig, 'PaperUnits', 'centimeters', 'PaperSize', [22 9*nRows], ...
         'PaperPositionMode', 'manual', 'PaperPosition', [0 0 22 9*nRows]);

% experimental mean curve (same for every panel)
if useNorm
    tExp = stats.NormTime;
    yExp = stats.NormMeanBridgeLengthOverTime * opt.yScale;
else
    tExp = stats.AvgTime / 60;
    yExp = stats.MeanBridgeLengthOverTime * opt.yScale;
end

for k = 1:nP
    prm = opt.params{k};
    [idx, vals] = one_at_a_time(sims, opt.anchor, prm, opt.tol);
    n = numel(idx);

    ax = subplot(nRows, nCols, k);
    hold(ax, 'on');

    % ordered colours (parula, light-yellow end dropped so lines stay visible)
    c = parula(256);
    cols = c(round(linspace(1, 180, max(n, 2))), :);

    h = gobjects(1, n + 1);
    h(1) = plot(ax, tExp, yExp, 'k', 'LineWidth', 1.5);
    xMax = max(tExp);

    for j = 1:n
        S = sims{idx(j)};
        [t, y, sd] = sim_curve(S, useNorm, opt.yScale);
        if opt.showBand && abs(vals(j) - opt.anchor.(prm)) <= opt.tol && ~isempty(sd)
            se = sd / sqrt(numel(S.completion_times));
            fill(ax, [t, fliplr(t)], [y + se, fliplr(y - se)], cols(j, :), ...
                 'FaceAlpha', 0.2, 'EdgeColor', 'none', 'HandleVisibility', 'off');
        end
        h(j + 1) = plot(ax, t, y, 'Color', cols(j, :), 'LineWidth', opt.lineWidth);
        xMax = max(xMax, max(t));
    end

    sym = opt.symbols.(prm);
    labels = [{'Experiment'}, arrayfun(@(v) sprintf('%s = %g', sym, v), vals, 'UniformOutput', false)];
    lg = legend(ax, h, labels, 'Location', opt.legendLocation, 'Box', 'off', ...
                'FontSize', opt.axisFont);
    lg.ItemTokenSize = [15 18];          % shorter line samples (default is 30)
    title(ax, sprintf('Varying parameter %s', sym), 'FontSize', opt.axisFont, ...
          'FontWeight', 'normal');

    ax.FontSize = opt.axisFont;
    ax.Box = 'on';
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

function [t, y, sd] = sim_curve(S, useNorm, yScale)
% Mean (and SD, if stored) bridge length for one parameter set, in cm.
if useNorm
    t = S.norm_time;  y = S.norm_avg_length;  sdField = 'std_norm_length';
else
    t = S.raw_time / 60;  y = S.avg_length;  sdField = 'std_length';
end
m = min(numel(t), numel(y));
t = t(1:m); t = t(:)';
y = y(1:m); y = y(:)' * yScale;
sd = [];
if isfield(S, sdField) && numel(S.(sdField)) >= m
    sd = S.(sdField)(1:m);
    sd = sd(:)' * yScale;
end
end

function [idx, vals] = one_at_a_time(sims, anchor, prm, tol)
% Runs that match the anchor on every anchor field except prm, sorted by prm.
idx = [];
vals = [];
for i = 1:numel(sims)
    if ~isfield(sims{i}, 'params') || ~isfield(sims{i}.params, prm), continue, end
    if matches_except(sims{i}.params, anchor, prm, tol)
        idx(end+1)  = i;                          %#ok<AGROW>
        vals(end+1) = double(sims{i}.params.(prm)); %#ok<AGROW>
    end
end
[vals, o] = sort(vals);
idx = idx(o);
[vals, keep] = unique(vals, 'stable');
if numel(keep) < numel(idx)
    warning('Duplicate runs for %s = value(s) in the sweep; using the first of each.', prm);
end
idx = idx(keep);
if ~any(abs(vals - anchor.(prm)) <= tol)
    error('No run matches the anchor exactly for %s. Check ANCHOR against the sweep grid.', prm);
end
end

function tf = matches_except(P, anchor, exclude, tol)
f = fieldnames(anchor);
tf = true;
for i = 1:numel(f)
    if strcmp(f{i}, exclude), continue, end
    if ~isfield(P, f{i}) || ~eq_with_tol(P.(f{i}), anchor.(f{i}), tol)
        tf = false;
        return
    end
end
end

function tf = eq_with_tol(a, b, tol)
if isnumeric(a) && isnumeric(b) && isscalar(a) && isscalar(b)
    tf = abs(double(a) - double(b)) <= tol;
else
    tf = isequal(a, b);
end
end

function A = pick_fields(P, names)
% Anchor struct with the given fields copied from a run's params.
A = struct();
for k = 1:numel(names)
    assert(isfield(P, names{k}), 'Best-fit params have no field "%s".', names{k});
    A.(names{k}) = P.(names{k});
end
end

function results = load_sim_results(folder)
files = dir(fullfile(folder, '*.mat'));
results = struct;
for k = 1:numel(files)
    tokens = strsplit(files(k).name(1:end-4), '>');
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