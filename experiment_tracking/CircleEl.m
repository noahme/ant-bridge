function [c] = CircleEl(k)
r = (k - 1) / 2;
x = [-r:r];
[X, Y] = meshgrid(x, x);
R = sqrt(X .^ 2 + Y .^ 2);
c = (R <= r);
end
