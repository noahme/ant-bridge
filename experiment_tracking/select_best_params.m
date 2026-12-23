function [best, results, fit] = select_best_params(results, underfill, overfill, varargin)
p = inputParser;
p.addParameter('RaftParams', {}, @iscellstr);
p.addParameter('Objective', 'curve', @(s) any(strcmpi(s, {'curve','completion','both'})));
p.addParameter('Rank', 1, @(x) isnumeric(x) && any(numel(x) == [1 2]) && all(x >= 1));
p.addParameter('Horizon', 2*3600, @isnumeric);
p.addParameter('FillValue', 1, @isnumeric);
p.addParameter('IgnoreParams', {'type','condition','meniscus','fill','preference'}, @iscellstr);
p.parse(varargin{:});
opt = p.Results;
ranks = opt.Rank;
if isscalar(ranks); ranks = [ranks ranks]; end

%% overfill subset: lowest value of every rafting parameter
[keepO, raftVals] = lowest_raft_sets(results.overfill_avgnt, opt.RaftParams);
assert(~isempty(keepO), 'select_best_params:emptySubset', ...
    ['No overfill set has every rafting parameter at its minimum. ' ...
     'The rafting values may not be fully crossed in the overfill sweep.']);

keys = cellfun(@(s) param_key(s.params, [opt.RaftParams, opt.IgnoreParams]), ...
    results.overfill_avgnt(keepO), 'UniformOutput', false);
if numel(unique(keys)) < numel(keys)
    warning('select_best_params:replicates', ...
        ['%d overfill sets kept, but only %d distinct shared-parameter ' ...
         'combinations. Some combinations still have several runs.'], ...
        numel(keys), numel(unique(keys)));
end

%% comparison grids (shared by both conditions)
dt     = results.overfill_avgnt{1}.raw_time(2);
t_raw  = 1:dt:opt.Horizon;
t_norm = linspace(0, 1, numel(t_raw));

conds   = {'underfill', 'overfill'};
exps    = {underfill, overfill};
evalIdx = {1:numel(results.underfill_avgnt), keepO};

best = struct();
fit  = struct('t_raw', t_raw, 't_norm', t_norm);

for c = 1:numel(conds)
    cond  = conds{c};
    field = [cond '_avgnt'];
    idx   = evalIdx{c};
    nEval = numel(idx);
    E     = exps{c}.Stats;

    exp_raw  = interp_fill(E.AvgTime,  E.MeanBridgeLengthOverTime,     t_raw,  opt.FillValue);
    exp_norm = interp_fill(E.NormTime, E.NormMeanBridgeLengthOverTime, t_norm, opt.FillValue);

    curve_dist      = zeros(1, nEval);
    completion_dist = zeros(1, nEval);

    for j = 1:nEval
        i = idx(j);
        % Nudge the final time stamp so interp1 receives strictly
        % increasing samples. Applied to the returned struct as well.
        results.(field){i}.raw_time(end) = results.(field){i}.raw_time(end) + 1e-10;
        s = results.(field){i};

        sim_raw  = interp_fill(s.raw_time,  s.avg_length,      t_raw,  opt.FillValue);
        sim_norm = interp_fill(s.norm_time, s.norm_avg_length, t_norm, opt.FillValue);

        curve_dist(j)      = sum((exp_raw - sim_raw) .^ 2) + sum((exp_norm - sim_norm) .^ 2);
        completion_dist(j) = (mean(s.completion_times) - E.MeanCompletionTimeSec)^2;
    end

    curve_norm      = curve_dist      / mean(curve_dist);
    completion_norm = completion_dist / mean(completion_dist);

    switch lower(opt.Objective)
        case 'curve',      dists = curve_norm;
        case 'completion', dists = completion_norm;
        case 'both',       dists = curve_norm + completion_norm;
    end

    [~, sortIdx] = sort(dists);
    assert(ranks(c) <= nEval, 'select_best_params:rank', ...
        '%s: rank %d requested but only %d parameter sets were evaluated.', ...
        cond, ranks(c), nEval);
    order       = idx(sortIdx);
    best.(cond) = order(ranks(c));

    fit.(cond) = struct( ...
        'idx',             idx, ...
        'curve_dist',      curve_dist, ...
        'completion_dist', completion_dist, ...
        'curve_norm',      curve_norm, ...
        'completion_norm', completion_norm, ...
        'dists',           dists, ...
        'order',           order, ...
        'objective',       lower(opt.Objective), ...
        'rank',            ranks(c), ...
        'exp_curves',      {{exp_raw, exp_norm}});
end

fit.overfill.raft_values = raftVals;
end

function [keep, raftVals] = lowest_raft_sets(sims, raftNames)
%LOWEST_RAFT_SETS  Indices of sets whose rafting parameters all equal the
%   minimum value of that parameter across the sweep.
n = numel(sims);
mask = true(1, n);
raftVals = struct();
for k = 1:numel(raftNames)
    f = raftNames{k};
    assert(all(cellfun(@(s) isfield(s, 'params') && isfield(s.params, f), sims)), ...
        'select_best_params:missingRaftParam', ...
        'Rafting parameter "%s" is missing from some overfill .params structs.', f);
    vals = cellfun(@(s) s.params.(f), sims);
    raftVals.(f) = min(vals);
    mask = mask & (vals == raftVals.(f));
end
keep = find(mask);
end

function k = param_key(params, ignore)
%PARAM_KEY  String key for a parameter struct, excluding ignored fields.
k = jsonencode(rmfield(params, intersect(ignore, fieldnames(params))));
end

function y = interp_fill(x_src, y_src, x_query, fillValue)
%INTERP_FILL  Linear interpolation with out-of-range values filled.
y = interp1(x_src, y_src, x_query, 'linear');
y(isnan(y)) = fillValue;
end

function bad = mismatched_params(a, b, ignore)
%MISMATCHED_PARAMS  Parameter fields that differ between two entries.
bad = {};
if ~isfield(a, 'params') || ~isfield(b, 'params'); return; end
shared = setdiff(intersect(fieldnames(a.params), fieldnames(b.params)), ignore);
for k = 1:numel(shared)
    if ~isequaln(a.params.(shared{k}), b.params.(shared{k}))
        bad{end+1} = shared{k};
    end
end
end