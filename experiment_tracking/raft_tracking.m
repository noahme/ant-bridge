all_raft_tracking_results = struct();
datadir = '../data/video_tracking_data/underfill';
if ~isfolder(datadir)
    fprintf('Folder not found: %s\nThe video tracking files are available for download at: %s\n', ...
        datadir, 'LINK');
    return
end
[file_paths, file_names] = ListFiles('../data/video_tracking_data/underfill/*.mat');
valid_idx = cellfun(@(name) name(1) ~= '.', file_names);
file_paths = file_paths(valid_idx);
file_names = file_names(valid_idx);

render = false;

for i = 1:length(file_paths)
    f = file_paths{i};
    name = file_names{i}(1:end-4);
    struct_fieldname = matlab.lang.makeValidName(name);

    tracking_results = load(f);
    tracking_results = tracking_results.tracking_results;
    
    raft_tracking_results = get_raft_tracking_from_experiment(tracking_results, name, render);
    all_raft_tracking_results.(struct_fieldname) = raft_tracking_results;
end

fields = fieldnames(all_raft_tracking_results);

%% Scatter plot of speed and radius for each raft
% Prepare arrays
x = []; % average_radius
y = []; % average_velocity
colors = []; % numeric index for experiment color
color_map = lines(length(fields)); % generate distinct colors
experiment_labels = {};

for i = 1:length(fields)
    field = fields{i};
    tracks = all_raft_tracking_results.(field).Tracks;
    for j = 1:length(tracks)
        track = tracks{j};
        x(end+1) = track.average_radius;
        y(end+1) = track.average_velocity;
        colors(end+1, :) = color_map(i, :); % color by experiment
        experiment_labels{end+1} = field;
    end
end

% Plot
figure;
scatter(x, y, 36, colors, 'filled');
xlabel('Average Radius');
ylabel('Average Velocity');
title('Track Average Radius vs Velocity Colored by Experiment');

% Add legend (optional, but less cluttered if you skip for many experiments)
unique_fields = unique(fields);
%legend(unique_fields, 'Location', 'bestoutside');

% Plot histogram of average radius
figure;
histogram(x, 'BinMethod', 'auto'); % x contains average_radius values
xlabel('Average Radius');
ylabel('Number of Tracks');
title('Histogram of Average Radius Across All Tracks');

% Print mean average radius
mean_radius = mean(x);
fprintf('Mean average radius across all tracks: %.2f\n', mean_radius);


%% Histogram of speed for all tracks in all experiments
average_speeds = [];
positive_speed_average = [];
negative_speed_average = [];
positive_span_speed_average = [];
negative_span_speed_average = [];
for i = 1:length(fields)
    exp_speeds = [];
    field = fields{i};
    tracks = all_raft_tracking_results.(field).Tracks;
    for j = 1:length(tracks)
        track = tracks{j};
        average_speeds(end+1) = track.average_velocity; % or track.average_speed if that’s the name
        exp_speeds(i) = track.average_velocity;
        if track.average_velocity > 0
            positive_speed_average(end + 1) = track.average_velocity;
        else
            negative_speed_average(end + 1) = track.average_velocity;
        end
        if track.span_velocity > 0
            positive_span_speed_average(end + 1) = track.span_velocity;
        else
            negative_span_speed_average(end + 1) = track.span_velocity;
        end
    end
end

positive_average_across_exps = mean(positive_speed_average);
negative_average_across_exps = mean(negative_speed_average);

avg_speed = (positive_average_across_exps * length(positive_speed_average) - negative_average_across_exps * length(negative_speed_average)) / (length(positive_speed_average) + length(negative_speed_average));

sprintf('Average speed: %f', avg_speed)
sprintf('Fraction which were positive speed: %f', length(positive_speed_average) / (length(positive_speed_average) + length(negative_speed_average)))

positive_span_average_across_exps = mean(positive_span_speed_average);
negative_span_average_across_exps = mean(negative_span_speed_average);
avg_span_speed = (positive_span_average_across_exps * length(positive_span_speed_average) - negative_span_average_across_exps * length(negative_span_speed_average)) / (length(positive_span_speed_average) + length(negative_span_speed_average));

sprintf('Average span speed: %f', avg_span_speed)
sprintf('Fraction which were positive speed: %f', length(positive_span_speed_average) / (length(positive_span_speed_average) + length(negative_span_speed_average)))
% Plot histogram
figure;
histogram(average_speeds, 'Normalization', 'pdf');
xlabel('Average Speed');
ylabel('Density');
title('Histogram of Average Speed Across All Tracks');

%% Bar plot stuff
fields = fieldnames(all_raft_tracking_results);

positive_counts = zeros(1, length(fields));
negative_counts = zeros(1, length(fields));
total_counts = zeros(1, length(fields));

for i = 1:length(fields)
    field = fields{i};
    tracks = all_raft_tracking_results.(field).Tracks;

    for j = 1:length(tracks)
        track = tracks{j};
        speed = track.average_velocity;

        if speed > 0
            positive_counts(i) = positive_counts(i) + 1;
        else
            negative_counts(i) = negative_counts(i) + 1;
        end
    end

    total_counts(i) = positive_counts(i) + negative_counts(i);
end

% Stack bar data: rows are [negative; positive]
bar_data = [negative_counts; positive_counts];

% Normalize to get fractions (composition)
bar_frac = bar_data ./ total_counts;

% Plot stacked bar
figure;
b = bar(bar_frac', 'stacked');
b(1).FaceColor = [0.8 0.3 0.3];  % negative - red
b(2).FaceColor = [0.3 0.6 0.9];  % positive - blue
ylabel('Fraction of tracks');
title('Track velocity direction by experiment');
xticks(1:length(fields));
xticklabels(fields);
xtickangle(45);

% Add total counts as text above bars
hold on;
for i = 1:length(fields)
    text(i, 1.05, sprintf('%d rafts', total_counts(i)), ...
        'HorizontalAlignment', 'center', 'FontSize', 10);
end
ylim([0 1.15]);
legend({'Negative speed', 'Positive speed'});


%% Methods
function [raft_tracking_results] = get_raft_tracking_from_experiment(tracking_results, filename, render)

num_frames = length(tracking_results.Frames);
coords = {num_frames};
dists = {num_frames};
angles = {num_frames};
num_pix = {num_frames};

pix_to_cm = 7 / tracking_results.Calibration.WaterRadius;
cm_to_pix = 1 / pix_to_cm;
ant_length_pix = 0.2888 * cm_to_pix;

rim_buffer = 3; %in ant body lengths
food_buffer = 3; %in ant body lengths
min_pixel_num = 2175;%2175; %1 ant is 217 pixels (avg), this is about 10 ants which is stable
max_pixel_num = 100000000;
min_raft_steps = 60; %about 30 seconds


for i = 1:num_frames
    raft_mask = ~tracking_results.Frames{i}.Components.ExtendsToRim;
    size_mask = tracking_results.Frames{i}.Components.NumPixels > min_pixel_num;
    size_mask_2 = tracking_results.Frames{i}.Components.NumPixels < max_pixel_num;
    dist_mask = (sqrt(sum(cell2mat(tracking_results.Frames{i}.Components.CenterOfMassCoords').^2, 2)) < (tracking_results.Calibration.WaterRadius - ant_length_pix * rim_buffer))';
    dist_mask_2 = cell2mat(tracking_results.Frames{i}.Components.CenterOfMassR) > (tracking_results.Calibration.FoodRadius + ant_length_pix * food_buffer);
    mask = raft_mask .* size_mask .* dist_mask .* dist_mask_2 .* size_mask_2;
    mask = mask == 1;
    raft_com_coords = tracking_results.Frames{i}.Components.CenterOfMassCoords(mask);
    raft_food_dist = tracking_results.Frames{i}.Components.CenterOfMassR(mask);
    raft_food_angle = tracking_results.Frames{i}.Components.CenterOfMassAngle(mask);
    raft_num_pix = tracking_results.Frames{i}.Components.NumPixels(mask);
    [~, num_components] = size(raft_com_coords);
    
    centroids_mat = zeros([num_components 2]);
    dist_mat = zeros([num_components], 1);
    angle_mat = zeros([num_components], 1);
    
    for j = 1:num_components
        centroids_mat(j,:) = raft_com_coords{j};
        dist_mat(j) = raft_food_dist{j};
        angle_mat(j) = raft_food_angle{j};
    end

    coords{i} = centroids_mat;
    dists{i} = dist_mat / tracking_results.Calibration.WaterRadius;
    angles{i} = angle_mat;
    num_pix{i} = raft_num_pix;
end

% Parameters
maxDistance = 10.0; % Maximum allowable distance to consider two points the same object

% Initialize an empty cell array to store tracks
tracks = cell(100000,1);
for i = 1:length(tracks)
    tracks{i} = struct('StartFrame', num_frames, 'EndFrame', num_frames, 'Coords', [], 'FoodDist', [], 'Angle', []);
end
track_age = zeros(10000, 1);
max_age = 10; % when a track is not assigned for this number of frames, it is ended (if 1, then tracks that skip a frame are ended)
num_tracks = size(coords{1}, 1);
for i = 1:size(coords{1}, 1)
    tracks{i}.StartFrame = 1;
    tracks{i}.Coords = coords{1}(i, :);
    tracks{i}.FoodDist = dists{1}(i);
    tracks{i}.Angle = angles{1}(i);
    tracks{i}.NumPix = num_pix{1}(i);
end

% Track points across frames
for t = 2:length(coords)
    currentCoords = coords{t};
    numDetections = size(currentCoords, 1);

    % Create cost matrix
    cost = inf(num_tracks, numDetections);
    for i = 1:num_tracks
        if track_age(i) < max_age
            for j = 1:numDetections
                cost(i, j) = norm(tracks{i}.Coords(end, :) - currentCoords(j, :));
            end
        end
    end

    % Solve assignment problem using the Hungarian algorithm
    [assignments, unassignedTracks, unassignedDetections] = ...
        assignDetectionsToTracks(cost, maxDistance);

    % Update tracks
    for i = 1:size(assignments, 1)
        trackIdx = assignments(i, 1);
        detectionIdx = assignments(i, 2);
        tracks{trackIdx}.Coords = [tracks{trackIdx}.Coords; currentCoords(detectionIdx, :)];
        tracks{trackIdx}.FoodDist = [tracks{trackIdx}.FoodDist; dists{t}(detectionIdx)];
        tracks{trackIdx}.Angle = [tracks{trackIdx}.Angle; angles{t}(detectionIdx)];
        tracks{trackIdx}.NumPix = [tracks{trackIdx}.NumPix; num_pix{t}(detectionIdx)];
        track_age(trackIdx) = 0;
    end

    % Update the age of unassigned tracks
    for i = 1:length(unassignedTracks)
        track_age(unassignedTracks(i)) = track_age(unassignedTracks(i)) + 1;
        if track_age(unassignedTracks(i)) == max_age
            tracks{unassignedTracks(i)}.EndFrame = t - max_age;
            end_ind = tracks{unassignedTracks(i)}.EndFrame - tracks{unassignedTracks(i)}.StartFrame + 1;
            tracks{unassignedTracks(i)}.Coords = tracks{unassignedTracks(i)}.Coords(1:end_ind, :);
            tracks{unassignedTracks(i)}.FoodDist = tracks{unassignedTracks(i)}.FoodDist(1:end_ind);
            tracks{unassignedTracks(i)}.Angle = tracks{unassignedTracks(i)}.Angle(1:end_ind);
            tracks{unassignedTracks(i)}.NumPix = tracks{unassignedTracks(i)}.NumPix(1:end_ind);
        end
        if track_age(unassignedTracks(i)) < max_age
            tracks{unassignedTracks(i)}.Coords = [tracks{unassignedTracks(i)}.Coords; tracks{unassignedTracks(i)}.Coords(end,:)];
            tracks{unassignedTracks(i)}.FoodDist = [tracks{unassignedTracks(i)}.FoodDist; tracks{unassignedTracks(i)}.FoodDist(end)];
            tracks{unassignedTracks(i)}.Angle = [tracks{unassignedTracks(i)}.Angle; tracks{unassignedTracks(i)}.Angle(end)];
            tracks{unassignedTracks(i)}.NumPix = [tracks{unassignedTracks(i)}.NumPix; tracks{unassignedTracks(i)}.NumPix(end)];
        end
    end

    % Create new tracks for unassigned detections
    for i = 1:length(unassignedDetections)
        tracks{num_tracks + 1}.Coords = currentCoords(unassignedDetections(i), :);
        tracks{num_tracks + 1}.FoodDist = dists{t}(unassignedDetections(i), :);
        tracks{num_tracks + 1}.Angle = angles{t}(unassignedDetections(i), :);
        tracks{num_tracks + 1}.NumPix = num_pix{t}(unassignedDetections(i));
        tracks{num_tracks + 1}.StartFrame = t;
        num_tracks = num_tracks + 1;
    end
end
tracks((num_tracks+1):end) = [];
for i = num_tracks:-1:1
    if length(tracks{i}.Angle) < min_raft_steps
        tracks(i) = [];
    end
end
num_tracks = length(tracks);
for i = 1:num_tracks
    track = tracks{i};
    angle_velocity_frame_corrected = [];
    for j = 2:length(track.Angle)
        delta_angle = track.Angle(j) - track.Angle(j - 1);
        if delta_angle > 180
            delta_angle = -(360 - delta_angle);
        elseif delta_angle < -180
            delta_angle = 360 + delta_angle;
        end
        angle_velocity_frame_corrected = [angle_velocity_frame_corrected delta_angle / (tracking_results.Frames{j}.Time - tracking_results.Frames{j - 1}.Time)];
    end
    time = tracking_results.Frames{track.EndFrame}.Time - tracking_results.Frames{track.StartFrame}.Time;
    track.angle_velocity = angle_velocity_frame_corrected;
    track.average_velocity = mean(track.angle_velocity);
    %track.average_velocity = (track.Angle(end) - track.Angle(1)) / time;
    track.average_radius = mean(track.FoodDist);
    u = rad2deg(unwrap(deg2rad(track.Angle))); 
    track.span_velocity = sign(u(end) - u(1)) * (max(u) - min(u)) / time;
    tracks{i} = track;
end

if render
    colors = lines(length(tracks));
    v = VideoReader(['/Users/noah/CRABLab/Ant bridge tracking code/underfill_final_tracking/movies/' filename '.mp4.avi']);
    
    range_x = round(tracking_results.Calibration.WaterCenter(1) + tracking_results.Calibration.WaterRadius * (1 + 0.01) * [-1 1]);
    range_y = round(tracking_results.Calibration.WaterCenter(2) + tracking_results.Calibration.WaterRadius * (1 + 0.01) * [-1 1]);
    offset_x = range_x(1);
    offset_y = range_y(1);
    im_water_center = [tracking_results.Calibration.WaterCenter(1) - offset_x,tracking_results.Calibration.WaterCenter(2) - offset_y];
    im_food_center = [tracking_results.Calibration.FoodCenter(1) - offset_x,tracking_results.Calibration.FoodCenter(2) - offset_y];
    
    video = VideoWriter([filename '_raft_tracking.mp4'], 'MPEG-4');
    figure;
    open(video);
    
    for t = 2:length(coords)
        %t
        imshow(v.readFrame());
        hold on
        circle(im_water_center(1),im_water_center(2),tracking_results.Calibration.WaterRadius - ant_length_pix * rim_buffer);
        circle(im_food_center(1),im_food_center(2),tracking_results.Calibration.FoodRadius + ant_length_pix * food_buffer);
        for i = 1:num_tracks
            if tracks{i}.StartFrame <= t && tracks{i}.EndFrame >= t
                track = tracks{i};
                endind = t - track.StartFrame + 1;
                track = track.Coords;
                plot(track(1:endind, 1) + im_water_center(1), track(1:endind, 2) + im_water_center(2), 'Color', colors(i, :), 'linewidth', 4);
            end
        end
        currentCoords = coords{t};
        [r, c] = size(currentCoords);
        for i = 1:r
            plot(currentCoords(i,1) + im_water_center(1), currentCoords(i,2) + im_water_center(2),'o','MarkerFaceColor', 'b','markersize',10)
        end
        hold off
        %pause(0.003);
        frame = getframe(gcf);
        writeVideo(video, frame);
    end
end

raft_tracking_results = struct();
raft_tracking_results.Tracks = tracks;
raft_tracking_results.ExpCalibration = tracking_results.Calibration;
raftcalibration = struct();
raftcalibration.RimBuffer = rim_buffer;
raftcalibration.FoodBuffer = food_buffer;
raftcalibration.AntLengthPix = ant_length_pix;
raftcalibration.MinPixelNum = min_pixel_num;
raftcalibration.MaxPixelNum = max_pixel_num;
raftcalibration.MinRaftSteps = min_raft_steps;
raft_tracking_results.RaftCalibration = raftcalibration;
end

function circle(x,y,r)
%x and y are the coordinates of the center of the circle
%r is the radius of the circle
%0.01 is the angle step, bigger values will draw the circle faster but
%you might notice imperfections (not very smooth)
ang=0:0.01:2*pi; 
xp=r*cos(ang);
yp=r*sin(ang);
plot(x+xp,y+yp);
end
