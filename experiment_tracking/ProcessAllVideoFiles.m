if (0)
    close all;
end

% List video files to process
video_path = get_videosdir();

% Create data folder structure
datadir = '../data';
subfolders = {'video_tracking_data', 'matlab_sim_data', 'bridge_screenshots', ...
              'analyzed_video_data', 'NT_curves', 'sim_movies', 'sim_results'};

if isfolder(datadir)
    error('setup:dataExists', ...
        'Data folder already exists: %s\nNo folders were created or changed.', datadir);
end

for k = 1:numel(subfolders)
    mkdir(fullfile(datadir, subfolders{k}));
end

[file_paths, file_names] = ListFiles([video_path '/*.mp4']);
% Remove entries where the file name starts with a dot
valid_idx = cellfun(@(name) name(1) ~= '.', file_names);
file_paths = file_paths(valid_idx);
file_names = file_names(valid_idx);

prefix_list = cellfun(@(c)c(1:end-4), file_names, 'UniformOutput', false);

for k = 1:length(file_paths)
    prefix = prefix_list{k};
    file_path = file_paths{k};
    file_name = file_names{k};
    
    median_image_path = sprintf('medians/%s-median.png', prefix);
    
    if (~exist(median_image_path, 'file'))
        I0 = GenerateMedianImage(file_paths{k}, median_image_path);
    else
        I0 = imread(median_image_path);
    end
end
for k = 1:length(file_paths)
    prefix = prefix_list{k};
    file_path = file_paths{k};
    file_name = file_names{k};
    
    calibration_path = sprintf('calibration/%s-calibration.mat', prefix);
    median_image_path = sprintf('medians/%s-median.png', prefix);
    calibration = GenerateOrReadCalibration(calibration_path, median_image_path);
end

% Process the files
%for i = 1:numel(file_paths)
for i = 1:numel(file_paths)
    ProcessVideoFile(file_paths{i}, prefix_list{i});
end

% Process a single video file:
% * Generate a median image
% * User-calibrate system
% * Generate binarized ant-detection video
% * Calculate metrics
%
function [] = ProcessVideoFile(file_path, prefix)
median_image_path = sprintf('medians/%s-median.png', prefix);
calibration_path = sprintf('calibration/%s-calibration.mat', prefix);

if (~exist(median_image_path, 'file'))
    I0 = GenerateMedianImage(file_path, median_image_path);
else
    I0 = imread(median_image_path);
end

calibration = GenerateOrReadCalibration(calibration_path, median_image_path);

dilation = 18; %used to be 12

%frames = {};

should_draw_every = 100;
output_video_every = 0;
output_tracking_video_every = 100;
output_tracking = 0;
excess_tracking = 0;


if (output_video_every)
    output_video_filepath = sprintf('%s-binarized.mp4', prefix);
    
    if (exist(output_video_filepath, 'file'))
        output_video_every = 0;
    else
        vout = VideoWriter(output_video_filepath);
        vout.open();
    end
end

if (output_tracking_video_every)
    if (excess_tracking)
        output_video_filepath = sprintf('%s-tracking-experimental.mp4', prefix);
    else
        output_video_filepath = sprintf('%s-tracking.mp4', prefix);
    end
    
    if (exist(output_video_filepath, 'file'))
        output_tracking_video_every = 0;
    else
        vtracking = VideoWriter(output_video_filepath, 'MPEG-4');
        vtracking.open();
    end
end


visual_margin = 0.01;

range_x = round(calibration.WaterCenter(1) + calibration.WaterRadius * (1 + visual_margin) * [-1 1]);
range_y = round(calibration.WaterCenter(2) + calibration.WaterRadius * (1 + visual_margin) * [-1 1]);
I0 = I0(range_y(1):range_y(2), range_x(1):range_x(2), :);

x = [range_x(1):range_x(2)];
y = [range_y(1):range_y(2)];
[Xframe, Yframe] = meshgrid(x, y);


x = [range_x(1):range_x(2)] - calibration.WaterCenter(1);
y = [range_y(1):range_y(2)] - calibration.WaterCenter(2);
[X, Y] = meshgrid(x, y);
R = sqrt(X .^ 2 + Y .^ 2);
water_pixels = R <= calibration.WaterRadius;
Angle_water = atan2d(Y, X);

x_food = [range_x(1):range_x(2)] - calibration.FoodCenter(1);
y_food = [range_y(1):range_y(2)] - calibration.FoodCenter(2);
[X_food, Y_food] = meshgrid(x_food, y_food);
R_food = sqrt(X_food .^ 2 + Y_food .^ 2);
Angle_food = atan2d(Y_food, X_food);
food_pixels = R_food <= calibration.FoodRadius;

num_distance_bins = 16;
max_distance_from_food = max(R_food(water_pixels));

distance_bin_edges = linspace(calibration.FoodRadius, max_distance_from_food, num_distance_bins + 1);
distance_bin_centers = 0.5 * (distance_bin_edges(1:end-1) + distance_bin_edges(2:end));

ComponentMinArea = 1;

tracking_list = {};
tracking_results.DistanceBinEdges = distance_bin_edges;
tracking_results.MaxDistanceFromFood = max_distance_from_food;
tracking_results.Calibration = calibration;
tracking_results.ComponentMinArea = ComponentMinArea;

sliceDeg = 5;
angle = {};
[~, numangles] = size(180:-sliceDeg:-179);
for i = 180:-sliceDeg:-179
    angle{(i + 180) ./ sliceDeg} = Angle_water <= i & Angle_water >= (i - sliceDeg);
end
for i = 1:72
    imshow(angle{i});
end


circlep = 0.05;
circlewidth = circlep * calibration.WaterRadius;
currentradius = calibration.WaterRadius;
circles = {};
numcircles = 1 / circlep;
for i = 1:(1 / circlep)
    circles{i} = (R <= currentradius) & (R >= currentradius - circlewidth);
    currentradius = currentradius - circlewidth;
end

radius = calibration.WaterRadius;

slices = {};
for i = 180:-sliceDeg:-179
    currangle = angle{(i + 180) ./ sliceDeg};
    for j = 1:(1 / circlep)
        slices{(i + 180) ./ sliceDeg}{j} = currangle & circles{j};
    end
end

dilation_element = CircleEl(7);

if (should_draw_every)
    figure(1);
    clf;
    cla;
    axis equal;
    colormap(turbo(16));
end


running_average = [];
alpha = 1e-1;

vid = VideoReader(file_path);
vid.CurrentTime = 000;

frame_count = 0;

framesConnected = 0;
thresholdForFinish = 100;
index = 0;
while (hasFrame(vid))
    index = index + 1;
    current_time = vid.CurrentTime * 10;
    I1 = readFrame(vid);
    frame_count = frame_count + 1;
    
    if (mod(frame_count, 100) == 0)
        fprintf('Processed time: %0.1f sec / %0.1f sec (%0.1f%%)\n', current_time, vid.Duration * 10, 100 * current_time / (vid.Duration * 10));
    end
    
    I1 = I1(range_y(1):range_y(2), range_x(1):range_x(2), :);
    

    ratio = sum(double(I1), 3) ./ sum(double(I0), 3);

    binarized = (ratio <= 0.5);
    
    
    I = imdilate(binarized, CircleEl(dilation));
    [length, width] = size(I);
    
    %BW2 = bwareafilt(BW1,[10 50]);
    
    CC = bwconncomp(I, 8);
    CC.NumPixels = cellfun(@numel, CC.PixelIdxList);
    
    reject = CC.NumPixels < ComponentMinArea;
    CC.PixelIdxList(reject) = [];
    CC.NumPixels(reject) = [];

    % Reject pixels outside of the water
    for i = 1:numel(CC.NumPixels)
        accepted = R(CC.PixelIdxList{i}) <= (calibration.WaterRadius + 1);
        CC.PixelIdxList{i} = CC.PixelIdxList{i}(accepted);
    end
    
    CC.NumPixels = cellfun(@numel, CC.PixelIdxList);
    
    if (1) % Another round of rejection based on updated number of pixels
        reject = CC.NumPixels < ComponentMinArea;
        CC.PixelIdxList(reject) = [];
        CC.NumPixels(reject) = [];
    end

    CC.CenterOfMassCoords = {numel(CC.PixelIdxList)};
    CC.CenterOfMassR = {numel(CC.PixelIdxList)};
    CC.CenterOfMassAngle = {numel(CC.PixelIdxList)};
    
    for i = 1:numel(CC.PixelIdxList)
        pixels = CC.PixelIdxList{i};

        pixel_X = X(pixels);
        pixel_Y = Y(pixels);
        
        com_X = mean(pixel_X);
        com_Y = mean(pixel_Y);
        com_R = mean(R_food(pixels));
        com_Angle = atan2d(com_Y, com_X);
        CC.CenterOfMassCoords{i} = [com_X,com_Y];
        CC.CenterOfMassR{i} = com_R;
        CC.CenterOfMassAngle{i} = com_Angle;
    end

    %[~, order] = sort(CC.NumPixels, 'descend');
    %CC.PixelIdxList = CC.PixelIdxList(order);
    %CC.NumPixels = CC.NumPixels(order);

    CC.ExtendsToRim = false(size(CC.NumPixels));
    CC.MinDistance = inf(size(CC.NumPixels));
    
    num_components_on_the_rim = 0;
    
    CC.MinDistanceToFood = inf;
    CC.MaxExtent = 0;

%     for i = 1:numel(CC.NumPixels)
%         p = CC.PixelIdxList{i};
%         mat = zeros(length,width);
%         mat(p) = 1;
%         stats = regionprops(mat, 'Area', 'Perimeter');
%         CC.Area(i) = stats.Area;
%         CC.Perimeter(i) = stats.Perimeter;
%     end
    %stats = regionprops(CC, 'Area', 'Perimeter');
    
    % Determine which connected components reach the rim
    for i = 1:numel(CC.NumPixels)
        CC.ExtendsToRim(i) = (any(R(CC.PixelIdxList{i}) >= calibration.WaterRadius));

        if (CC.ExtendsToRim(i))
            num_components_on_the_rim = num_components_on_the_rim + 1;
            [d, j] = min(R_food(CC.PixelIdxList{i})); %R_food is a matrix with precalculated distances from food
            
            CC.MinDistanceToFood(i) = d;
            CC.MinDistanceToFoodPixel(i) = CC.PixelIdxList{i}(j);
            CC.MinDistanceToFoodPixelAngle(i) = Angle_food(CC.MinDistanceToFoodPixel(i));
            
            if (CC.MinDistanceToFood > CC.MinDistanceToFood(i))
                CC.MinDistanceToFood = CC.MinDistanceToFood(i);
            end

            [r, j] = min(R(CC.PixelIdxList{i}));
            
            CC.MaxExtent(i) = calibration.WaterRadius - r;
            CC.MaxExtentPixel(i) = CC.PixelIdxList{i}(j);
            CC.MaxExtentPixelAngle(i) = Angle_water(CC.MinDistanceToFoodPixel(i));
            
            if (CC.MaxExtent < CC.MaxExtent(i))
                CC.MaxExtent = CC.MaxExtent(i);
            end
        end
        %CC.Area = stats(i).Area;
        %CC.Perimeter = stats(i).Perimeter;
        1;
    end
    
    CC.NumCompoentsOnTheRim = num_components_on_the_rim;

    % Reconstruct image with components that reach the rim
    Iconnected = false(size(I));
    for i = 1:numel(CC.NumPixels)
        if (CC.ExtendsToRim(i))
            Iconnected(CC.PixelIdxList{i}) = true;
        end
    end

    tracking = struct();
    tracking.Time = current_time;
    tracking.NumDetectedPixels = sum(binarized(water_pixels));
    tracking.NumExtendedConnectedPixels = sum(Iconnected(water_pixels));

    %if (frame_count == 1)
    %else
    if (1)        
        cc = rmfield(CC, {'Connectivity', 'ImageSize', 'NumObjects', 'PixelIdxList'});
        tracking.Components = cc;
    end
    
    % Calculate number of connected components per radial slice
    if (1)
        for distance_bin_idx = 1:numel(distance_bin_centers)
            T = Iconnected;
            T(R_food > distance_bin_edges(distance_bin_idx + 1)) = false;
            
            cc = bwconncomp(T, 8);
            tracking.ComponentsPerRadialSlice(distance_bin_idx) = cc.NumObjects;
        end
    end
    
    % Calculate coherence
    if (1)
        ants_on_water = binarized & water_pixels;
        
        angles = Angle_water(ants_on_water);
        
        coherence = mean([cosd(angles) sind(angles)], 1);
        tracking.Coherence = norm(coherence);
        tracking.CoherenceAngle = atan2(coherence(2), coherence(1));
    end

    ccpixels = zeros(length, width);
    for i = 1:numel(CC.NumPixels)
        if (CC.ExtendsToRim(i))
            p = CC.PixelIdxList{i};
            ccpixels(p) = 1;
        end
    end

    tracking.Angles = 180:-sliceDeg:-179;
    ants_on_water = binarized & water_pixels;
%     for i = 180:-sliceDeg:-179
%         
%         stuff = R_food(ants_on_water & angle{(i + 180) ./ sliceDeg});
%         extent = min(stuff);
% 
%         if (isempty(extent) || max(stuff) < radius*0.9)
%             tracking.Angles((i + 180) ./ sliceDeg) = radius;
%         else
%             tracking.Angles((i + 180) ./ sliceDeg) = extent;
%         end
%     end
    img = zeros(size(I));
    vidSlices = zeros(numangles, numcircles);
    vidSlicesProportions = zeros(numangles, numcircles);
    for i = 1:numangles
        for j = 1:numcircles
            %imshow(ants_on_water & slices{i}{j});
            vidSlices(i, j) = sum(sum(ants_on_water & slices{i}{j}));
            vidSlicesProportions(i,j) = vidSlices(i,j) / sum(sum(slices{i}{j}));
            if (vidSlices(i, j) > 10)
                %img(slices{i}{j}) = 1;
            end
        end
    end

    tracking.Slices = vidSlices;
    tracking.SlicesProportions = vidSlicesProportions;
    
    tracking_list{frame_count} = tracking;
    
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    
    if (mod(frame_count, output_tracking_video_every) == 0 || mod(frame_count, should_draw_every) == 0)
        I = double(I);
        
        %frames{end + 1} = binarized;
        
        cm = turbo(num_components_on_the_rim + 2);
        cm([1 end], :) = [];
        cm = uint8(round(cm * 255));
        
        
        component_idx = 0;
%         newim = zeros(size(I));
%         for i = 1:numel(CC.NumPixels)
%             if (CC.ExtendsToRim(i))
%                 component_idx = component_idx + 1;
%                 %img(CC.PixelIdxList{i}) = component_idx;
%                 %img(CC.PixelIdxList{i}) = 1;
%                 p = CC.PixelIdxList{i};
%                 [x,y] = ind2sub([length,width], p);
%                 %[k, v] = boundary(x, y);
%                 [k, v] = convhull(x, y);
%                 %mat = zeros(724, 724);
%                 %mat(x(k), y(k)) = 1;
%                 %mat = imdilate(mat, CircleEl(10));
%                 coords = sub2ind([length, width], x(k), y(k));
%                 %newim(coords) = 1;
%                 %ccpixels(coords) = 1;
% 
%                 %coords = imdilate(coords, CircleEl(100));
%                 img(coords) = 1;
%             end
%         end
% %         newim = bwboundaries(ccpixels, 'noholes');
% %         imshow(newim);
% %         %imshow(bwconvhull(newim));
% %         img = imdilate(img, dilation_element);
% % 
% %         %ccpixels = insertShape(ccpixels, 'Circle', [calibration.WaterCenter - [range_x(1) range_y(1)] calibration.WaterRadius], 'LineWidth', 2, 'Color', [0 0 0], 'Opacity', 0.5);
% %         %ccpixels = imdilate(ccpixels, dilation_element);
% %         ccpixels = imfill(ccpixels, 'holes');
% %         %imshow(ccpixels);
% %         %img(ccpixels == 1) = 1;

        img = img + 2;
        img(binarized) = 1;
        
        if (isempty(running_average))
            running_average = Iconnected + binarized;
        end
        
        
        %which_excess = (conv2(ants_on_water, CircleEl(11), 'same') .* Iconnected > 70);
        
        kernel = CircleEl(9);
        %kernel = kernel / sum(kernel(:));
        
        if (~exist('threshold', 'var'))
            threshold = 5;
        end
        
        if (excess_tracking)
            %which_excess = conv2(binarized, kernel, 'same') ./ conv2(Iconnected - binarized, kernel, 'same') > threshold;
            %which_excess = (Iconnected + binarized) ./ running_average > 2;
            which_excess = conv2(ants_on_water, kernel, 'same') .* Iconnected >= 45;
            img(which_excess & binarized) = 4;
        end

        
        running_average = running_average * (1-alpha) + alpha * (Iconnected + binarized);
        
        
        cm = [0 0 0; 255 255 255; 138 181 255; 255 50 50; cm];
        
        img = cm(img, :);
        img = reshape(img, [size(I) 3]);
        
        %Draw line to longest bridge
        for i = 1:numel(CC.NumPixels)
            if (CC.ExtendsToRim(i))
                p = [Xframe(CC.MinDistanceToFoodPixel(i)) Yframe(CC.MinDistanceToFoodPixel(i))];
                %img = insertShape(img, 'Line', [p - [range_x(1) range_y(1)] calibration.FoodCenter - [range_x(1) range_y(1)]], 'LineWidth', 2, 'Color', [77 91 255], 'Opacity', 0.1);
            end
        end

        for i = 1:numel(CC.NumPixels)
            img(CC.PixelIdxList{i}) = 1;
            if (CC.NumPixels(i) > 1000)
                %img = insertShape(img, 'FilledCircle', [CC.CenterOfMassCoords{i} + calibration.WaterCenter - [range_x(1) range_y(1)] 10], 'color', [0 0 0]);
            end
            
        end
        
        img = insertShape(img, 'FilledCircle', [calibration.FoodCenter - [range_x(1) range_y(1)] calibration.FoodRadius], 'LineWidth', 2, 'Color', [252, 186, 3], 'Opacity', 0.5);
        img = insertShape(img, 'Circle', [calibration.WaterCenter - [range_x(1) range_y(1)] calibration.WaterRadius], 'LineWidth', 2, 'Color', [0 0 0], 'Opacity', 0.5);
        
        if (output_video_every)
            %vout.writeVideo(single(binarized));
        end
        
        if (mod(frame_count, output_tracking_video_every) == 0)
            vtracking.writeVideo(img);
        end
        
        if (mod(frame_count, should_draw_every) == 0)
            %imagesc(binarized + I);
            image(img);
            %imagesc((Iconnected + binarized) ./ running_average > 2);
            axis equal
            drawnow();
        end
    end
    %
    %
    %
    %
    if (max(size(tracking.Components.ExtendsToRim) > 0))
        if (any(~tracking.Components.ExtendsToRim))
            x=5;
        end
        if (size(tracking.Components.ExtendsToRim) ~= size(tracking.Components.MinDistanceToFood))
            error('something wrong');
        end
        tracking.Components.MinDistanceToFood(~tracking.Components.ExtendsToRim) = inf;
        min(tracking.Components.MinDistanceToFood);
        savedArr(index) = min(tracking.Components.MinDistanceToFood);
        if (min(tracking.Components.MinDistanceToFood) < calibration.FoodRadius)
            framesConnected = framesConnected + 1;
        else
            framesConnected = 0;
        end
    end
    
    %if (frame_count == 300)
        %break;
    %end
    %return;
end
x=5;
if (output_video_every)
    vout.close();
end

if (output_tracking_video_every)
    vtracking.close();
end

tracking_results.Frames = tracking_list;

if (output_tracking)
    %save(sprintf('%s-tracking.mat', prefix), 'tracking_results', '-v7.3');
end

save(sprintf('tracking_data/%s-tracking.mat', prefix), 'tracking_results', '-v7.3');

end

function [median_frame] = GenerateMedianImage(file_path, median_image_path)
vid = VideoReader(file_path);
vid.CurrentTime = 0;

vid_frame = readFrame(vid);

frames = {vid_frame};

for i = 1:300 %1000
    frame = readFrame(vid);
    frames{end + 1} = frame;
    
    if (~hasFrame(vid))
        break;
    end
end

frames = cat(4, frames{:});
[length, width, color, num] = size(frames);
median_frame = uint8(zeros(length, width, 3));
for i = 1:(length * width)
    x = mod(i - 1, length) + 1;
    y = floor((i - 1) / length) + 1;
    median_pixel = median(frames(x, y, :, :), 4);
    median_frame(x, y, 1) = median_pixel(1);
    median_frame(x, y, 2) = median_pixel(2);
    median_frame(x, y, 3) = median_pixel(3);
    if mod(i, 10000) == 0
        sprintf('%f%%\n', i / (length * width) * 100)
    end
end

imwrite(median_frame, median_image_path);

delete(vid);

end

function [calibration] = GenerateOrReadCalibration(file_path, median_image_path)
%vid = VideoReader(file_path);
%vid.CurrentTime = 0;

%I = readFrame(vid);

if (exist(file_path, 'file'))
    calibration = load(file_path);
    calibration = calibration.calibration;
    return;
end

calibration = struct();

I = imread(median_image_path);

figure(2);
image(I);
axis equal;


%%
xy = [];

while (size(xy, 1) < 3)
    title('Click on at least 3 points marking food circumference');
    
    [x,y,button] = ginput(1);
    while(~isempty(button))
        if (button == 3)
            xy = [];
        else
            xy(end + 1, :) = [x y];
        end
        
        title(sprintf('Got %d points', size(xy, 1)));
        [x,y,button] = ginput(1);
    end
end

%%
[c, r] = FindCircle(xy);

calibration.FoodCenter = c;
calibration.FoodRadius = r;

t = linspace(0, 2*pi, 101)';
points = r .* [cos(t) sin(t)] + c;

hold on;
plot(points(:, 1), points(:, 2), '--g');
hold off;
1;

%%
xy = [];

while (size(xy, 1) < 3)
    title('Click on at least 3 points marking water circumference');
    
    [x,y,button] = ginput(1);
    while(~isempty(button))
        if (button == 3)
            xy = [];
        else
            xy(end + 1, :) = [x y];
        end
        
        title(sprintf('Got %d points', size(xy, 1)));
        [x,y,button] = ginput(1);
    end
end

[c, r] = FindCircle(xy);

calibration.WaterCenter = c;
calibration.WaterRadius = r;

t = linspace(0, 2*pi, 101)';
points = r .* [cos(t) sin(t)] + c;

hold on;
plot(points(:, 1), points(:, 2), '--g');
hold off;

save(file_path, 'calibration');

%vid.close();
end

function [c, r] = FindCircle(xy)
c = fminsearch(@(c)std(sum((xy - c) .^ 2, 2)), mean(xy, 1));
r = sqrt(mean(sum((xy - c) .^ 2, 2)))
end

