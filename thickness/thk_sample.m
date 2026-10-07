function T = thk_sample(S, P_tkr)
% Cortical thickness at points given in tkr space (N x 3, mm).
%
% m1_nearest_pial   thickness at the nearest pial vertex (either hemisphere)
% m2_geodesic_disc  mean thickness of vertices within radius_mm (geodesic,
%                   along the midthickness mesh) of the anchor vertex
% m3_gauss          Gaussian-weighted mean, geodesic distance, sigma_mm
% m4_parcel         Desikan-Killiany (aparc) parcel mean of the anchor's parcel
% Anchor for m2-m4 = nearest midthickness vertex. Medial-wall / zero-thickness
% vertices are never averaged. Geodesic distance = shortest path along mesh
% edges (Dijkstra) with edge lengths divided by cfg.geodesic_scale, which
% corrects Dijkstra's overestimate of the true surface geodesic;
% thk_validate_synthetic re-measures the factor.
% dist_white_mm: distance to the nearest white-surface vertex (eligibility
% of white-matter contacts). All dist_* are to the nearest vertex, not the
% nearest point on a triangle (at most ~0.5 mm larger with ~1 mm edges).
% euclid_ball is a diagnostic only: mean over midthickness vertices within
% radius_mm straight-line distance, which can mix opposite sulcal banks.

cfg = S.cfg;n = size(P_tkr, 1);
[ip, dpial] = knnsearch(S.kd_pial, P_tkr);
[im, dmid] = knnsearch(S.kd_mid, P_tkr);
[~, dwhite] = knnsearch(S.kd_white, P_tkr);
out = nan(n, 12);hemi = cell(n, 1);pial_hemi = cell(n, 1);parcel = cell(n, 1);
for i = 1:n
    hp = S.vtx_hemi(ip(i));vp = S.vtx_index(ip(i));
    h = S.vtx_hemi(im(i));a = S.vtx_index(im(i));sf = S.surf(h);
    hemi{i} = sf.hemi;pial_hemi{i} = S.surf(hp).hemi;
    m1 = S.surf(hp).thickness(vp);if S.surf(hp).medial(vp), m1 = NaN; end
    [nd, d] = nearest(sf.graph, a, cfg.radius_mm);nd = [a; nd];d = [0; d];
    ok = ~sf.medial(nd);m2 = mean(sf.thickness(nd(ok)));n2 = nnz(ok);
    [nd3, d3] = nearest(sf.graph, a, cfg.gauss_trunc_sd * cfg.sigma_mm);nd3 = [a; nd3];d3 = [0; d3];
    ok3 = ~sf.medial(nd3);w = exp(-d3(ok3).^2 / (2 * cfg.sigma_mm^2));
    m3 = sum(w .* sf.thickness(nd3(ok3))) / sum(w);
    if sf.parcel(a) > 0 && ~sf.medial(a)
        m4 = sf.parcel_mean(sf.parcel(a));parcel{i} = sf.parcel_names{sf.parcel(a)};
    else
        m4 = NaN;parcel{i} = 'medial_wall';
    end
    % geodesic distance between the m1 vertex and the anchor (bank consistency)
    g = NaN;
    if hp == h
        [nd15, d15] = nearest(sf.graph, a, 15);
        if vp == a, g = 0; else, j = find(nd15 == vp, 1);if isempty(j), g = Inf; else, g = d15(j); end, end
    end
    % diagnostic: Euclidean ball on midthickness (both hemispheres)
    eb = rangesearch(S.kd_mid, P_tkr(i, :), cfg.radius_mm);eb = eb{1}';
    eb = eb(~S.medial_all(eb));
    out(i, :) = [dpial(i) dmid(i) vp a m1 m2 m3 m4 n2 g mean(S.thickness_all(eb)) numel(eb)];
end
T = table(hemi, out(:, 1), out(:, 2), dwhite, pial_hemi, out(:, 3), out(:, 4), out(:, 5), out(:, 6), out(:, 7), out(:, 8), ...
    parcel, out(:, 9), out(:, 10), out(:, 11), out(:, 12), 'VariableNames', ...
    {'hemi', 'dist_pial_mm', 'dist_mid_mm', 'dist_white_mm', 'pial_hemi', 'pial_vertex', 'anchor_vertex', 'm1_nearest_pial', ...
    'm2_geodesic_disc', 'm3_gauss', 'm4_parcel', 'parcel', 'm2_n_vertices', ...
    'pial_to_anchor_geodesic_mm', 'euclid_ball_mean', 'euclid_ball_n'});
end
