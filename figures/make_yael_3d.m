% make_yael_3d.m: NM27 pial surface (see-through) with YAEL contacts (primary), coloured by shaft.
% Writes figures/fig_yael_3d_left.png and figures/fig_yael_3d_top.png. UNVERIFIED shaft names.
here = fileparts(mfilename('fullpath'));
fs = fullfile(getenv('HOME'), 'rave_data/raw_dir/NM27/rave-imaging/fs');
addpath('/Applications/freesurfer/8.2.0/matlab');
Y = readtable(fullfile(fileparts(here), 'coverage', 'inputs', 'NM27_contacts_YAEL_tkrRAS_UNVERIFIED.csv'));
sh = regexprep(Y.contact, '\d+$', '');[u, ~, g] = unique(sh, 'stable');
col = [0.165 0.471 0.839; 0.922 0.408 0.204; 0.106 0.686 0.478; 0.290 0.227 0.655];  % blue, orange, aqua, violet
fig = figure('Color', 'w', 'Position', [50 50 1400 1000], 'Visible', 'off');ax = axes(fig);hold(ax, 'on');
for h = {'lh', 'rh'}
    [v, f] = read_surf(fullfile(fs, 'surf', [h{1} '.pial']));[ff, vv] = reducepatch(f + 1, v, 0.25);
    patch(ax, 'Faces', ff, 'Vertices', vv, 'FaceColor', [0.82 0.82 0.82], 'EdgeColor', 'none', 'FaceAlpha', 0.13);
end
for k = 1:numel(u)
    i = find(g == k);P = [Y.x(i) Y.y(i) Y.z(i)];
    plot3(ax, P(:, 1), P(:, 2), P(:, 3), '-', 'Color', col(k, :), 'LineWidth', 1.5);
    scatter3(ax, P(:, 1), P(:, 2), P(:, 3), 70, col(k, :), 'filled', 'MarkerEdgeColor', 'w', 'LineWidth', 0.8);
    [~, o] = min(P(:, 1));text(ax, P(o, 1) - 9, P(o, 2), P(o, 3), u{k}, 'FontSize', 22, 'FontWeight', 'bold', 'Color', col(k, :));
end
axis(ax, 'equal', 'off');lighting(ax, 'gouraud');material(ax, 'dull');
views = {'left', [-90 5]; 'top', [0 90]};
for k = 1:size(views, 1)
    view(ax, views{k, 2});delete(findall(ax, 'Type', 'light'));camlight(ax, 'headlight');
    exportgraphics(ax, fullfile(here, 'figures', ['fig_yael_3d_' views{k, 1} '.png']), 'Resolution', 200, 'BackgroundColor', 'white');
end
fprintf('YAEL_3D_DONE\n');
