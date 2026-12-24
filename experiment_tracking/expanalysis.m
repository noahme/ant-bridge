create_analyzed_data('overfill')
create_analyzed_data('overfill_long_trials_removed')
create_analyzed_data('underfill')

function create_analyzed_data(type)
datadir = ['../data/video_tracking_data/' type];
if ~isfolder(datadir)
    fprintf('Folder not found: %s\nThe video tracking files are available for download at: %s\n', ...
        datadir, 'LINK');
    return
end
datapath = ['../data/video_tracking_data/' type '/*.mat'];
savename = ['exp_' type];

data = struct();
data.Data = [];

[file_paths, file_names] = ListFiles(datapath);
numfiles = numel(file_paths);
rawdata = {numfiles};
analyzed = {numfiles};

for i = 1:numfiles
    rawdata{i} = load(file_paths{i}).tracking_results;
    analyzed{i} = analyzefile(rawdata{i});
    analyzed{i}.FileName = file_names{i};
    sprintf('%f', i / numfiles * 100)
end

data.Data = analyzed;

data.Stats = getStatsFromData(analyzed);

save(sprintf('../data/analyzed_video_data/%s.mat', savename), "data");
end

function [stats] = getStatsFromData(data)
stats = struct();

num_attachments_to_longest = [];
for i = 1:length(data)
    threshold = 1 / 6;
    up_signals = diff(data{i}.MaxDist) > threshold;
    down_signals = diff(data{i}.MaxDist) < -threshold;

    num_attachments_to_longest = [num_attachments_to_longest (sum(up_signals) - sum(down_signals))];
end
stats.MeanNumAttachmentsToLongest = mean(num_attachments_to_longest);
stats.StdNumAttachmentsToLongest = std(num_attachments_to_longest);

max_peaks = [];
for i = 1:length(data)
    max_peaks = [max_peaks max(data{i}.NumBridges)];
end
stats.MeanMaxNumSimultaneousAttemptedBridges = mean(max_peaks);
stats.StdMaxNumSimultaneousAttemptedBridges = std(max_peaks);

max_floating_fraction = [];
max_fraction = [];
for i = 1:length(data)
    floating_pix = data{i}.FloatingPix;
    total_pix = data{i}.TotalPix;

    max_floating_fraction = [max_floating_fraction (max(floating_pix) / data{i}.BowlPix)];
    max_fraction = [max_fraction (max(total_pix) / data{i}.BowlPix)];
end
stats.MeanMaxFloatingFraction = mean(max_floating_fraction);
stats.StdMaxFloatingFraction = std(max_fraction);
stats.MeanMaxCoverageFraction = mean(max_fraction);
stats.StdMaxCoverageFraction = std(max_fraction);

completion_times = [];
for i = 1:length(data)
    completion_times = [completion_times data{i}.CompletionTime];
end
stats.CompletionTimesSec = completion_times;
stats.MeanCompletionTimeSec = mean(completion_times);
stats.StdCompletionTimeSec = std(completion_times);

standard_time_increment = 10 / 24;
max_arr_length = 0;
for i = 1:length(data)
    standard_time = 0:standard_time_increment:data{i}.Time(end);
    if max_arr_length < length(standard_time)
        max_arr_length = length(standard_time);
    end
end
standard_time_length_curves = zeros(length(data), max_arr_length);
standard_time_bowlfrac_curves = zeros(length(data), max_arr_length);
for i = 1:length(data)
    new_time = 0:standard_time_increment:data{i}.Time(end);
    standard_time_length_curves(i,:) = [interp1(data{i}.Time, data{i}.MaxDist, new_time,'linear'), ... 
        ones(1, max_arr_length - length(new_time))];
    standard_time_bowlfrac_curves(i,:) = [interp1(data{i}.Time, data{i}.BowlFraction, new_time,'linear'), ... 
        ones(1, max_arr_length - length(new_time))];
end
stats.StandardTimeLengthCurves = standard_time_length_curves;
stats.AvgTime = standard_time_increment * (0:(max_arr_length - 1));
stats.MeanBridgeLengthOverTime = mean(standard_time_length_curves, 1);
stats.StdBridgeLengthOverTime = std(standard_time_length_curves, 1);

stats.StandardTimeFracCurves = standard_time_bowlfrac_curves;
stats.MeanFracOverTime = mean(standard_time_bowlfrac_curves, 1);
stats.StdFracOverTime = std(standard_time_bowlfrac_curves, 1);

norm_time = linspace(0, 1, max_arr_length);
norm_time_length_curves = zeros(length(data), max_arr_length);
for i = 1:length(data)
    rescaled_t = data{i}.Time(1:data{i}.CompletionFrame) / data{i}.Time(data{i}.CompletionFrame);
    norm_time_length_curves(i,:) = interp1(rescaled_t, data{i}.MaxDist(1:data{i}.CompletionFrame), norm_time, 'linear');
end
stats.NormTimeLengthCurves = norm_time_length_curves;
stats.NormTime = norm_time;
stats.NormMeanBridgeLengthOverTime = mean(norm_time_length_curves, 1);
stats.NormStdBridgeLengthOverTime = std(norm_time_length_curves, 1);
end

function [data] = analyzefile(tracking_results)

data = analyzefileplot(tracking_results, false);

end

function [data] = analyzefileplot(tracking_results, plotthings)

data = struct();

frames = tracking_results.Frames;
[~, numFrames] = size(frames);
[numAngles, numSlices] = size(frames{1}.Slices);

lastwaterslice = numSlices - ceil(tracking_results.Calibration.FoodRadius / tracking_results.Calibration.WaterRadius * numSlices);

data.NumFrames = numFrames;
data.NumAngles = numAngles;
data.NumSlices = numSlices;

time = [];
for i = 1:numFrames
    time = [time frames{i}.Time];
end
data.Time = time * 1;
%a to b is b - a
centerToFood = tracking_results.Calibration.FoodCenter - tracking_results.Calibration.WaterCenter;
centerToFoodDist = norm(centerToFood);
maxMinFoodDist = tracking_results.Calibration.WaterRadius - centerToFoodDist - tracking_results.Calibration.FoodRadius;

%% Extent over time / floating pixels using ccs

%extent over time
extents = zeros(1,numFrames);
minDistToFood = zeros(1,numFrames);
for i = 1:numFrames
    if any(frames{i}.Components.ExtendsToRim) && isfield(frames{i}.Components, 'MinDistanceToFoodPixelAngle')
        %frames{i}.Components.MinDistanceToFood(frames{i}.Components.MinDistanceToFood == 0) = inf;
        cal = tracking_results.Calibration;
        d  = frames{i}.Components.MinDistanceToFood(:);   % pixel -> food center
        th = frames{i}.Components.MinDistanceToFoodPixelAngle(:);
        u  = [cosd(th) sind(th)];
        cw = cal.FoodCenter(:)' - cal.WaterCenter(:)';
        cu = u * cw';
        rimDist = -cu + sqrt(cu.^2 - sum(cw.^2) + cal.WaterRadius^2);      % food center -> rim along ray
        isRim = false(numel(d), 1);
        isRim(frames{i}.Components.ExtendsToRim) = true;
        ext = (rimDist - d) ./ (rimDist - cal.FoodRadius);                  % 0 at rim, 1 at island edge
        ext(~isRim) = -inf;                                                  % only rim-connected components count
        extents(i) = min(max([ext; 0]), 1);
        minDistToFood(i) = min([reshape(frames{i}.Components.MinDistanceToFood(isRim), [], 1) - cal.FoodRadius; maxMinFoodDist]);
    else
        extents(i) = 0;
        minDistToFood(i) = maxMinFoodDist;
    end
end
minDistToFood = -minDistToFood + maxMinFoodDist;
data.MinDistToFood = minDistToFood ./ minDistToFood(end); %CHANGE AFTER APS
data.MaxDist = extents;


%proportion of floating pixels
proportions = zeros(1,numFrames);
totalPix = zeros(1,numFrames);
totalFloatingPix = zeros(1,numFrames);
for i = 1:numFrames
    components = frames{i}.Components;
    if (size(components.NumPixels) > 0)
        total = sum(components.NumPixels);
        floating = total - sum(components.NumPixels(components.ExtendsToRim));
        proportions(i) = floating / total;
        totalPix(i) = total;
        totalFloatingPix(i) = floating;
    else
        proportions(i) = 0;
    end
end

data.Proportions = proportions;
data.TotalPix = totalPix;
data.FloatingPix = totalFloatingPix;


%% Distance over angle / maxdist
distance = zeros(numFrames,numAngles);
maxdist = zeros(1,numFrames);
coherence = [];
coherenceangle = [];
num_bridges = [];
for i = 1:numFrames
    slices_binary = frames{i}.Slices > 10;
    slices_binary = [true(size(slices_binary, 1), 1) slices_binary];
    slices_binary = imfill(slices_binary, 'holes');
    slices_binary = slices_binary(:,2:end);
    for j = 1:numAngles
        for k = 1:numSlices
            if (slices_binary(j,k) == 0)
                if (k < numSlices)
                    distance(i,j) = k - 1;
                    break;
                end
            end
        end
        if (k == numSlices)
            distance(i,j) = k;
        end
    end
    sumcos = 0;
    sumsin = 0;
    total = 0;
    for j = 1:numAngles
        sumcos = sumcos + distance(i,j) * cosd(j * 5);
        sumsin = sumsin + distance(i,j) * sind(j * 5);
        total = total + distance(i,j);
    end
    coherence(i) = norm([sumcos sumsin] ./ total);
    coherenceangle(i) = atan2(sumsin / total, sumcos / total);
    maxdist(i) = max(distance(i,:));

    onesidedist = 9;
    dist_i = distance(i,:);
    localMean = movmean([dist_i((end - (onesidedist - 1)):end) dist_i dist_i(1:(onesidedist))], [onesidedist onesidedist], 'Endpoints', 'discard');
    threshold = max(localMean * 1, 6);
    extension = dist_i >= threshold;

    %ignore drops that are up to 2 unit degree wide
    mask = findgapsboundedsize(extension, 2);
    extension(mask) = true;

    %ignore extensions that are up to 2 unit degree wide
    mask = findgapsboundedsize(~extension, 2);
    extension(mask) = false;

    extension = [extension(end) extension];
    change = diff(extension);
    num_bridges = [num_bridges sum(change == 1)];
end

data.NumBridges = num_bridges;
data.DistanceOverAngle = distance;
data.Coherence = coherence;
data.CoherenceAngle = coherenceangle;

peakdists = {};
peakspans = {};
maxpeakspan = [];
spanofhighestpeak = [];
for k = 1:numFrames
    peakdists{k} = {};
    peakspans{k} = {};
    numpeaks = 0;
    distanceArr = distance(k,:);
    avg = mean(distanceArr);
    [furthest, ind] = max(distanceArr);
    while (furthest >= avg && avg > 0)
        numpeaks = numpeaks + 1;
        peakdists{k}{numpeaks} = furthest;
        leftind = ind;
        while(distanceArr(leftind) >= avg && avg > 0)
            distanceArr(leftind) = 0;
            leftind = mod(leftind - 1, numAngles);
            if (leftind == 0)
                leftind = numAngles;
            end
        end
        leftind = mod(leftind + 1, numAngles);
        if (leftind == 0)
            leftind = 1;
        end
        distanceArr(ind) = avg;
        rightind = ind;
        while(distanceArr(rightind) >= avg && avg > 0)
            distanceArr(rightind) = 0;
            rightind = mod(rightind + 1, numAngles);
            if (rightind == 0)
                rightind = 1;
            end
        end
        rightind = mod(rightind - 1, numAngles);
        if (rightind == 0)
            rightind = numAngles;
        end

        if (rightind < leftind)
            peakspans{k}{numpeaks} = ((rightind + 72) - leftind) * 5;
        else 
            peakspans{k}{numpeaks} = (rightind - leftind) * 5;
        end
        [furthest, ind] = max(distanceArr);
    end
    if (length(peakspans{k}) > 0)
        maxpeakspan(k) = max(cell2mat(peakspans{k}));
        [~,ind] = max(cell2mat(peakdists{k}));
        spanofhighestpeak(k) = peakspans{k}{ind};
    else
        maxpeakspan(k) = 0;
        spanofhighestpeak(k) = 0;
    end
end

%data.PeakDists = peakdists;
%data.PeakSpans = peakspans;
data.MaxPeakSpan = maxpeakspan;
data.SpanOfHighestPeak = spanofhighestpeak;

if (plotthings)
    figure;
    axes('XLim', [1, 360], 'YLim', [0, 100]);
    title('Bridge extent over time', 'FontSize', 24);
    ylabel('Bridge extent (percent of radius)', 'FontSize', 18);
    xlabel('Angle (degrees)', 'FontSize', 18);
    H = line(1:(360 / numAngles):360, inf(1, numAngles));
    AVG = line(1:(360 / numAngles):360, inf(1, numAngles));
    PEAKWIDTH = line(1:(360 / numAngles):360, inf(1, numAngles));
    pause(1);
    for k = 1:numFrames
        distanceArr = distance(k,:);
        vec = reshape(distanceArr, numAngles, 1);
        vec = vec .* 5;
        set(H, 'YData', vec);
        set(AVG, 'YData', zeros(numAngles, 1) + mean(vec));
        set(AVG, 'color', 'red');
        set(PEAKWIDTH, 'YData', zeros(numAngles, 1) + max(cell2mat(peakspans{k})));
        set(PEAKWIDTH, 'color', 'green');
        pause(0.0001);
    end
end

completedthresholdtime = 60; %seconds
completedthresholdframes = round(completedthresholdtime / data.Time(2));
completionframe = -1;
threshold2 = 0;

for j = 1:length(data.MaxDist)
    endind = min(data.NumFrames, length(data.MaxDist));
    if (j < endind - completedthresholdframes)
        if (~any(data.MaxDist(j:(j + completedthresholdframes - 1)) < 1 - threshold2))
            completionframe = j;
            break;
        end
    else
        if (data.MaxDist(end) >= 1 - threshold2)
            last_below = find(data.MaxDist < 1 - threshold2, 1, 'last');
            if isempty(last_below)
                completionframe = 1;
            else
                completionframe = last_below + 1;
            end
        end
        break;
    end
end
data.CompletionFrame = completionframe;
data.CompletionTime = data.Time(completionframe);

%make 1 be touching food, before its 0.8

data.BowlPix = 3.14159265 * tracking_results.Calibration.WaterRadius * tracking_results.Calibration.WaterRadius;
data.FloatingFractionBowl = data.FloatingPix ./ data.BowlPix;
data.BowlFraction = data.TotalPix ./ data.BowlPix;
data.NonFloatingFractionBowl = (data.TotalPix - data.FloatingPix) ./ data.BowlPix;

end

function [gaps] = findgapsboundedsize(arr, maxgaplength)
    gaps = false(1, length(arr));
    for i = 1:maxgaplength
        gaps = gaps | findgapslength(arr, i);
    end
end

function [gaps] = findgapslength(arr, gaplength)

% start at gap with neighbor to left not gap
mask = ~arr & circshift(arr, 1);

% make sure there are gaplength neighbors to right that are gaps
for i = 1:(gaplength - 1)
    mask = mask & ~circshift(arr, -i);
end

% make sure the gap is size exactly gap length
mask = mask & circshift(arr, -gaplength);

gaps = mask;
for i = 1:(gaplength - 1)
    gaps = gaps | circshift(mask, i);
end

end
