% obtains a rough estimate for the number of pixels a single ant covers,
% used for estimating the number of ants in a raft in raft_tracking.m
render = true;
datadir = '../data/video_tracking_data/underfill';
if ~isfolder(datadir)
    fprintf('Folder not found: %s\nThe video tracking files are available for download at: %s\n', ...
        datadir, 'LINK');
    return
end
filename = 'P21-A5-tracking';
tracking_results = load(['..data/video_tracking_data/underfill/' filename '.mat']);
tracking_results = tracking_results.tracking_results;

num_frames = length(tracking_results.Frames);
coords = {num_frames};
dists = {num_frames};
angles = {num_frames};
pixs = {num_frames};

rim_dist_proportion = 0.8;
food_proportion = 1.2;
min_pixel_num = 1;
max_pixel_num = 1000000;
min_raft_steps = 1;

for i = 1:num_frames
    raft_mask = ~tracking_results.Frames{i}.Components.ExtendsToRim;
    size_mask = tracking_results.Frames{i}.Components.NumPixels > min_pixel_num;
    size_mask_2 = tracking_results.Frames{i}.Components.NumPixels < max_pixel_num;
    dist_mask = (sqrt(sum(cell2mat(tracking_results.Frames{i}.Components.CenterOfMassCoords').^2, 2)) < tracking_results.Calibration.WaterRadius * rim_dist_proportion)';
    dist_mask_2 = cell2mat(tracking_results.Frames{i}.Components.CenterOfMassR) > tracking_results.Calibration.FoodRadius * food_proportion;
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
    num_pix_mat = zeros([num_components], 1);
    
    for j = 1:num_components
        centroids_mat(j,:) = raft_com_coords{j};
        dist_mat(j) = raft_food_dist{j};
        angle_mat(j) = raft_food_angle{j};
        num_pix_mat(j) = raft_num_pix(j);
    end

    coords{i} = centroids_mat;
    dists{i} = dist_mat;
    angles{i} = angle_mat;
    pixs{i} = num_pix_mat;
end

v = VideoReader(['/Users/noah/CRABLab/rafttracking/test_movies_4/' filename '.mp4.avi']);

range_x = round(tracking_results.Calibration.WaterCenter(1) + tracking_results.Calibration.WaterRadius * (1 + 0.01) * [-1 1]);
range_y = round(tracking_results.Calibration.WaterCenter(2) + tracking_results.Calibration.WaterRadius * (1 + 0.01) * [-1 1]);
offset_x = range_x(1);
offset_y = range_y(1);
im_water_center = [tracking_results.Calibration.WaterCenter(1) - offset_x,tracking_results.Calibration.WaterCenter(2) - offset_y];
im_food_center = [tracking_results.Calibration.FoodCenter(1) - offset_x,tracking_results.Calibration.FoodCenter(2) - offset_y];

figure;

chosen_frames = randi([2 num_frames], 1, 20);

avg_pix = 0;
num_rafts = 0;
num_ants_in_raft = [];
num_pix_in_raft = [];

for t = 2:length(coords)
    if (~ismember(t, chosen_frames))
        v.readFrame();
    else
        im = v.readFrame();
        imshow(im);
        hold on
        current_coords = coords{t};
        for i = 1:(numel(coords{t})/2)
            plot(current_coords(i,1) + im_water_center(1), current_coords(i,2) + im_water_center(2),'o','markersize',2,'markeredgecolor','r','LineWidth',2)
        end
        user_input = 0;
        current_coords = coords{t};
        while (user_input == 0)
            imshow(im);
            chosen_raft = randi([1 (numel(current_coords)/2)]);
            hold on
            circle(im_water_center(1),im_water_center(2),tracking_results.Calibration.WaterRadius * rim_dist_proportion);
            circle(im_food_center(1),im_food_center(2),tracking_results.Calibration.FoodRadius * food_proportion);
            plot(current_coords(chosen_raft,1) + im_water_center(1), current_coords(chosen_raft,2) + im_water_center(2),'o','markersize',25,'markeredgecolor','r','LineWidth',1)
            plot(current_coords(chosen_raft,1) + im_water_center(1), current_coords(chosen_raft,2) + im_water_center(2),'o','markersize',2,'markeredgecolor','r','LineWidth',2)
            hold off
            user_input = input('how many ants in this raft (0 to skip)');
        end
        'raft added'
        num_rafts = num_rafts + 1;
        current_pix = pixs{t};
        num_pix_in_raft(num_rafts) = current_pix(chosen_raft);
        num_ants_in_raft(num_rafts) = user_input;
    end
end

x=5;
avg = num_pix_in_raft ./ num_ants_in_raft
mean(avg)

function circle(x,y,r)
ang=0:0.01:2*pi; 
xp=r*cos(ang);
yp=r*sin(ang);
plot(x+xp,y+yp);
end
