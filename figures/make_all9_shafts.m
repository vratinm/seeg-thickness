% make_all9_shafts.m: NM27, all 9 depth shafts on the see-through pial surface (SANITY CHECK).
% Shafts 1-9 are neutral IDs numbered front-to-back (no letters: names await the implant sheet).
%   4 shafts: YAEL-placed contacts (electrodes.csv, tkrRAS)
%   5 shafts: CT-detected rows; contacts spaced evenly from the detected deep end at the row's
%             measured spacing (approximate: not yet placed or reviewed)
% Colour = 5 mm geodesic-disc thickness from the validated pipeline (thickness_local/code);
% open circle = no usable thickness (excluded by the pipeline's eligibility rules).
% Writes figures/fig_all9_shafts_{top,left}.png, figures/fig_all9_shafts.fig, and a contact table.
here = fileparts(mfilename('fullpath'));base = fileparts(here);
addpath(fullfile(base, 'thickness_local', 'code'));
cfg = thk_config();S = thk_load_subject(cfg);

% --- contacts: YAEL-placed shafts
Y = readtable(fullfile(base, 'coverage', 'inputs', 'NM27_contacts_YAEL_tkrRAS_UNVERIFIED.csv'));
grp = regexprep(Y.contact, '\d+$', '');P = [Y.x Y.y Y.z];src = repmat({'YAEL placed'}, height(Y), 1);
% --- contacts: CT-detected rows not yet placed
R = readtable(fullfile(getenv('HOME'), 'rave_data/raw_dir/NM27/yael_ct_metal_rows_tkr_UNVERIFIED.csv'), 'TextType', 'char');
k = 0;
for i = 1:height(R)
    if ~strcmp(R.fieldtrip_shaft{i}, '-'), continue; end      % already placed in YAEL
    k = k + 1;d = str2num(R.deep_tkr{i});o = str2num(R.outer_tkr{i}); %#ok<ST2NM>
    u = (o - d) / norm(o - d);n = R.n_blobs(i);g = R.median_gap_mm(i);
    Q = d + (0:n - 1)' * g * u;
    P = [P; Q];grp = [grp; repmat({sprintf('R%d', k)}, n, 1)];src = [src; repmat({'CT detected'}, n, 1)]; %#ok<AGROW>
end
labels = strcat(grp, '_', arrayfun(@(x) sprintf('%d', x), (1:numel(grp))', 'uni', 0));
T = thk_contacts(S, labels, P, 'tkr');

% --- neutral IDs 1-9, numbered front (anterior, +y) to back
[ug, ~, gi] = unique(grp, 'stable');meany = accumarray(gi, P(:, 2), [], @mean);
[~, order] = sort(meany, 'descend');id = zeros(numel(ug), 1);id(order) = 1:numel(ug);
T.shaft_id = id(gi);T.source = src;T.provisional_group = grp;
writetable(T, fullfile(here, 'figures', 'all9_shafts_contacts_SANITYCHECK.csv'));

% --- figure
fig = figure('Color', 'w', 'Position', [50 50 1300 1000], 'Visible', 'off');ax = axes(fig);hold(ax, 'on');
for h = 1:2
    [ff, vv] = reducepatch(S.surf(h).faces, S.surf(h).pial, 0.25);
    patch(ax, 'Faces', ff, 'Vertices', vv, 'FaceColor', [0.82 0.82 0.82], 'EdgeColor', 'none', 'FaceAlpha', 0.13);
end
e = T.eligible;cmin = 1.9;cmax = 3.6;
for s = 1:numel(ug)
    m = gi == s;Q = P(m, :);
    if strcmp(src{find(m, 1)}, 'CT detected'), ls = '--';lc = [0.922 0.408 0.204];lw = 2.2; else, ls = '-';lc = [0.25 0.25 0.25];lw = 1.4; end
    plot3(ax, Q(:, 1), Q(:, 2), Q(:, 3), ls, 'Color', lc, 'LineWidth', lw);
    [~, oi] = min(Q(:, 1));lab = Q(oi, :) + [-7 0 0];
    text(ax, lab(1), lab(2), lab(3), sprintf('%d', id(s)), 'FontSize', 20, 'FontWeight', 'bold', 'Color', [0.1 0.1 0.1], ...
        'HorizontalAlignment', 'right');
end
scatter3(ax, P(e, 1), P(e, 2), P(e, 3), 55, T.m2_geodesic_disc(e), 'filled', 'MarkerEdgeColor', [0.2 0.2 0.2], 'LineWidth', 0.5);
scatter3(ax, P(~e, 1), P(~e, 2), P(~e, 3), 55, [0.3 0.3 0.3], 'LineWidth', 1);
colormap(ax, parula);caxis(ax, [cmin cmax]);cb = colorbar(ax);
cb.Label.String = '5 mm geodesic-disc thickness (mm);  open = no usable thickness';cb.FontSize = 12;
axis(ax, 'equal', 'off');lighting(ax, 'gouraud');material(ax, 'dull');
title(ax, {'NM27: 9 left depth shafts (IDs 1-9, front to back) - SANITY CHECK', ...
    'grey line = YAEL-placed (4 shafts, 46 contacts) · orange dashed = CT-detected, not yet placed (5 shafts) · names pending implant sheet'}, ...
    'FontSize', 13, 'FontWeight', 'normal');
savefig(fig, fullfile(here, 'figures', 'fig_all9_shafts.fig'));
views = {'top', [0 90]; 'left', [-90 5]};
for v = 1:size(views, 1)
    view(ax, views{v, 2});delete(findall(ax, 'Type', 'light'));camlight(ax, 'headlight');
    exportgraphics(fig, fullfile(here, 'figures', ['fig_all9_shafts_' views{v, 1} '.png']), 'Resolution', 170, 'BackgroundColor', 'white');
end
n_e = nnz(e);fprintf('ALL9 %d contacts (%d YAEL + %d CT-detected); usable thickness %d/%d\n', height(T), nnz(strcmp(src, 'YAEL placed')), ...
    nnz(strcmp(src, 'CT detected')), n_e, height(T));
for s = 1:numel(ug)
    m = gi == s;fprintf('  shaft %d (%s, %s): %d contacts, %d usable\n', id(s), ug{s}, src{find(m, 1)}, nnz(m), nnz(e & m));
end
