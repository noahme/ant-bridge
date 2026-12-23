function [avg, error, time] = plotExpData(data, field, ylabeltext, titletext, newplot, average, include, avgcolor, timescale, cutoff, labelfontsize, axisfontsize, normalize, yscale)

numdatas = length(data);
if ~isempty(include)
    increment = 1:numdatas;
    increment(include) = [];
    data(increment) = [];
end
numdatas = length(data);

for i = 1:numdatas
    data{i}.(field) = smoothdata(data{i}.(field), 'sgolay', 1);
end

if (normalize)
    maxframe = 0;
    for i = 1:numdatas
        maxframe = max(maxframe, data{i}.CompletionFrame);
    end
    for i = 1:numdatas
        data{i}.(field) = resizearr(data{i}.(field)(1:data{i}.CompletionFrame), maxframe);
    end
end

maxlen = 0;
maxlenind = 0;
for i = 1:numdatas
    if (length(data{i}.(field)) > maxlen)
        maxlen = length(data{i}.(field));
        maxlenind = i;
        if (maxlen > cutoff) && ~normalize
            data{i}.(field) = data{i}.(field)(1:cutoff);
            data{i}.Time = data{i}.Time(1:cutoff);
            maxlen = cutoff;
        end
    end
end

maxY = 1;
for i = 1:numdatas
    if any(data{i}.(field) > 1.5)
        maxY = max(maxY, max(data{i}.(field)));
    end
end

rescale = 1;
if strcmp(timescale, 'min')
    rescale = 60;
elseif strcmp(timescale, 'hr')
    rescale = 3600;
end
for i = 1:numdatas
    data{i}.Time = data{i}.Time ./ rescale;
end

if (newplot)
    figure;
    title(titletext, 'FontSize', labelfontsize);
    ylabel(ylabeltext, 'FontSize', labelfontsize);
    xlabel(sprintf('Time (%s)', timescale), 'FontSize', labelfontsize);
    axis([0 data{maxlenind}.Time(end) 0 maxY]);
end

hold on

%make all data same number x vals to take average by extending last value
%of data
if (average)
    for i = 1:numdatas
        data{i}.(field)(end:maxlen) = data{i}.(field)(end);
    end
    data_mat = zeros([numdatas maxlen]);
    for i = 1:numdatas
        data_mat(i,:) = data{i}.(field) * yscale;
    end
    if normalize
        time_axis = linspace(0, 1, maxlen);
    else
        time_axis = data{maxlenind}.Time;
    end
    time = time_axis;
    h = shadedErrorBar(time_axis, mean(data_mat), std(data_mat));
    set(h.mainLine, 'Color', avgcolor);
    set(h.patch, 'FaceColor', avgcolor);
    lightcolor = avgcolor + (([1 1 1] - avgcolor) / 2);
    set(h.edge(1), 'Color', lightcolor); % Set upper bound line color to blue
    set(h.edge(2), 'Color', lightcolor); % Set lower bound line color to green
    avg = mean(data_mat);
    error = std(data_mat);
else
    time = 5;
    for i = 1:numdatas
        if normalize
            plot(linspace(0,1,maxlen), data{i}.(field) * yscale, 'linewidth', 2);
        else
            plot(data{i}.Time(1:data{i}.CompletionFrame), data{i}.(field)(1:data{i}.CompletionFrame) * yscale, 'linewidth', 2);
        end
    end
    avg = -1;
    error = -1;
end

hold off

if (newplot)
    ax = gca();
    ax.FontSize = axisfontsize;
    ax.XLabel.FontSize = labelfontsize;
    ax.YLabel.FontSize = labelfontsize;
    if normalize
        xlim([0 1]);
    end
    ylim([0 yscale]);
end

end

function [resized] = resizearr(arr, endind)
    resized = imresize(arr, [1 endind],"nearest");
end