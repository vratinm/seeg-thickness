function T = thk_classify(S, P_tkr)
% Tissue class of points given in tkr space (N x 3, mm).
% Classes: cortical_gm | white_matter | subcortical | ventricle_csf | out_of_brain.
% Hippocampus and amygdala are subcortical with hipp_amyg = true (no
% pial-to-white distance, so never eligible for thickness).
% ventricle_csf = ventricles, aseg CSF and choroid plexus. out_of_brain =
% ribbon and aseg both 0, which includes sulcal CSF next to the pial surface.
% Nearest-voxel lookup on the conformed 1 mm T1 grid.

n = size(P_tkr, 1);
vox = voxel_index(S, P_tkr);
inside = all(vox >= 1 & vox <= S.dim, 2);
rb = zeros(n, 1);as = zeros(n, 1);wp = zeros(n, 1);
li = sub2ind(S.dim, vox(inside, 1), vox(inside, 2), vox(inside, 3));
rb(inside) = S.ribbon(li);as(inside) = S.aseg(li);wp(inside) = S.wmparc(li);

class = repmat({'subcortical'}, n, 1);
hipp_amyg = ismember(as, [17 53 18 54]);
class(ismember(rb, [3 42]) & ~hipp_amyg) = {'cortical_gm'};
class(ismember(rb, [2 41]) & ~hipp_amyg) = {'white_matter'};
class(ismember(as, [4 5 14 15 24 31 43 44 63 72]) & ~ismember(rb, [2 3 41 42])) = {'ventricle_csf'};
class(rb == 0 & as == 0 & ~hipp_amyg) = {'out_of_brain'};

detail = cell(n, 1);
for i = 1:n
    code = wp(i);
    if code == 0, code = as(i); end
    if S.lut.isKey(code), detail{i} = S.lut(code); else, detail{i} = sprintf('label_%d', code); end
end

% Grey-matter fraction in a small sphere (partial-volume indicator)
r = S.cfg.gm_frac_radius_mm;[dx, dy, dz] = ndgrid(-r:r);
off = [dx(:) dy(:) dz(:)];off = off(sum(off.^2, 2) <= r^2 + 1e-9, :);
gm_frac = nan(n, 1);
for i = find(inside)'
    vv = vox(i, :) + off;
    vv = vv(all(vv >= 1 & vv <= S.dim, 2), :);
    gm_frac(i) = mean(ismember(S.ribbon(sub2ind(S.dim, vv(:, 1), vv(:, 2), vv(:, 3))), [3 42]));
end

T = table(class, detail, hipp_amyg, rb, as, wp, gm_frac, ...
    'VariableNames', {'tissue_class', 'tissue_label', 'hipp_amyg', 'ribbon_code', 'aseg_code', 'wmparc_code', 'gm_fraction'});
end

function vox = voxel_index(S, P_tkr)
% tkr mm -> 1-based voxel subscripts of T1.mgz (nearest voxel)
v0 = S.tkrvox2ras0 \ [P_tkr ones(size(P_tkr, 1), 1)]';
vox = round(v0(1:3, :)' + 1);
end
