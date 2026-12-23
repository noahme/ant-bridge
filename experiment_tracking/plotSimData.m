function plotSimData(newfig, yscale, timescale, data, xfield, yfield, include, avgcolor, stdfield)
    if strcmp(timescale, 'min')
        timescale = 60;
        xlabel_text = 'Time (min)';
    else
        timescale = 1;
        xlabel_text = 'Normalized Time';
    end
    axisfontsize = 15;
    if newfig
        figure;
        ax = gca();
        ax.FontSize = axisfontsize;
        ax.XLabel.FontSize = 27;
        ax.YLabel.FontSize = 27;
        ylabel('Distance (cm)', 'FontSize', 27);
        xlabel(xlabel_text, 'FontSize', 27);
        ylim([0 yscale]);
    end
    [r, c] = size(data.(yfield));
    if r > 1
        hold on
        lines = data.(yfield);
        for i = 1:r
            if isempty(include) || ismember(i, include)
                plot(data.(xfield) / timescale, lines(i,:) * yscale, 'linewidth',2)

            end
        end
        hold off
    else
        if nargin == 9
            h = shadedErrorBar(data.(xfield) / timescale, data.(yfield) * yscale, data.(stdfield) * yscale);
            hold on
            set(h.mainLine, 'Color', avgcolor);
            set(h.mainLine, 'LineWidth',2);
            set(h.patch, 'FaceColor', avgcolor);
            lightcolor = avgcolor + (([1 1 1] - avgcolor) / 2);
            set(h.edge(1), 'Color', lightcolor); % Set upper bound line color to blue
            set(h.edge(2), 'Color', lightcolor); % Set lower bound line color to green
        end
    end
end