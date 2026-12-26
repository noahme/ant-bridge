get_datadir();
REDO_ALL = false;   % true = re-click every image

scriptDir  = fileparts(mfilename('fullpath'));
shotDir    = fullfile(scriptDir, '..', 'data', 'bridge_screenshots');
pointsFile = fullfile(shotDir, 'bridge_angle_points.mat');
folders    = {'underfill_bridges', 'overfill_bridges', 'overfill_long_bridges'};

if isfile(pointsFile)
    S = load(pointsFile, 'pts');
    pts = S.pts;
else
    pts = struct();
end

for f = 1:numel(folders)
    folder = folders{f};
    files = [dir(fullfile(shotDir, folder, '*.png')); ...
             dir(fullfile(shotDir, folder, '*.jpg')); ...
             dir(fullfile(shotDir, folder, '*.jpeg'))];
    for k = 1:numel(files)
        [~, name] = fileparts(files(k).name);
        id  = [folder '/' name];
        key = matlab.lang.makeValidName(id);

        if isfield(pts, key) && ~REDO_ALL && ~any(strcmp(REDO, id))
            continue
        end

        p = click_points(fullfile(files(k).folder, files(k).name), id);
        if isempty(p)
            fprintf('Skipped %s (will be asked again next run)\n', id);
            continue
        end
        pts.(key) = p;
        save(pointsFile, 'pts');          % save after every image
    end
end
fprintf('%d images have saved points.\n', numel(fieldnames(pts)));

%% local functions
function p = click_points(file, id)
% Returns [] if the user chooses Skip.
img = imread(file);
fig = figure('Name', id, 'NumberTitle', 'off', 'Color', 'w');
labels = {'center of the FOOD', 'BASE of the bridge (at the rim)', 'center of the HOME'};
colors = {[1 0.85 0], [1 0 0], [0 0.8 1]};

while true
    clf(fig);
    imshow(img, 'Border', 'tight');
    hold on
    xy = nan(3, 2);
    for i = 1:3
        title(sprintf('%s:  click the %s', id, labels{i}), ...
              'Interpreter', 'none', 'FontSize', 14);
        [x, y] = ginput(1);
        xy(i, :) = [x y];
        plot(x, y, 'o', 'Color', colors{i}, 'MarkerSize', 12, 'LineWidth', 2.5);
    end
    plot(xy([1 2], 1), xy([1 2], 2), '-', 'Color', colors{2}, 'LineWidth', 1.5);
    plot(xy([1 3], 1), xy([1 3], 2), '-', 'Color', colors{3}, 'LineWidth', 1.5);

    p = struct('food', xy(1, :), 'bridge', xy(2, :), 'home', xy(3, :));
    title(sprintf('%s:  angle difference = %.1f deg', id, rad2deg(angle_diff(p))), ...
          'Interpreter', 'none', 'FontSize', 14);

    choice = questdlg('Keep these points?', id, 'Keep', 'Redo', 'Skip', 'Keep');
    if strcmp(choice, 'Keep')
        break
    elseif ~strcmp(choice, 'Redo')
        p = [];
        break
    end
end
close(fig);
end

function d = angle_diff(p)
% Unsigned angle at the food between bridge base and home, in [0, pi]
vb = p.bridge - p.food;
vh = p.home   - p.food;
d  = abs(atan2(vb(1) * vh(2) - vb(2) * vh(1), dot(vb, vh)));
end