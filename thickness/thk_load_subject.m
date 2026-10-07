function S = thk_load_subject(cfg)
% Load volumes, surfaces and coordinate transforms for contact sampling.
%
% Coordinate spaces (all mm unless "voxel"):
%   tkr     FreeSurfer surface space (tkrRAS) of orig.mgz/T1.mgz
%   scanner scanner RAS of the pre-implant T1 (NIfTI/mgz vox2ras)
%   acpc    the placement session's ACPC frame (fsmri_acpc.transform)
%   vox0    0-based voxel index of the conformed T1.mgz grid (FreeSurfer)
% Every transform here is checked, not assumed.

addpath(fullfile(cfg.fs_home, 'matlab'));
S = struct('cfg', cfg);
mri_dir = fullfile(cfg.subj_dir, 'mri');

%% Volumes (load_mgh: vol(c+1,r+1,s+1), M is the 0-based vox2ras)
[S.t1, M0] = load_mgh(fullfile(mri_dir, 'T1.mgz'));
S.dim = size(S.t1);S.vox2ras0 = M0;
for name = {'ribbon', 'aseg', 'wmparc'}
    [vol, M] = load_mgh(fullfile(mri_dir, [name{1} '.mgz']));
    assert(isequal(size(vol), S.dim) && max(abs(M(:) - M0(:))) < 1e-6, '%s is not on the T1.mgz grid', name{1});
    S.(name{1}) = vol;
end

%% scanner <-> tkr: same axes, zero c_ras (FreeSurfer convention), cross-checked
tkr = M0;tkr(1:3, 4) = -M0(1:3, 1:3) * (S.dim(:) / 2);
[st, out] = system(sprintf('FREESURFER_HOME=%s %s/bin/mri_info --vox2ras-tkr %s', ...
    cfg.fs_home, cfg.fs_home, fullfile(mri_dir, 'T1.mgz')));
assert(st == 0, 'mri_info failed: %s', out);
tkr_mi = sscanf(out, '%f', [4 4])';
assert(max(abs(tkr_mi(:) - tkr(:))) < 1e-3, 'tkr vox2ras disagrees with mri_info');
S.tkrvox2ras0 = tkr;
S.scanner2tkr = tkr / M0;S.tkr2scanner = M0 / tkr;

%% acpc (placement session) -> scanner; skipped when contacts come in tkr/scanner space (e.g. YAEL)
if ~isempty(cfg.session_dir)
Q = load(fullfile(cfg.session_dir, 'NM27_fsmri_acpc.mat'), 'fsmri_acpc');m = Q.fsmri_acpc;
assert(strcmp(m.coordsys, 'acpc') && strcmp(m.unit, 'mm'));
S.acpc2scanner = m.transformorig / m.transform;S.scanner2acpc = inv(S.acpc2scanner);
% Convention-free provenance check: every session voxel is a T1.mgz voxel
% with the same intensity (FieldTrip flipped/permuted the array).
rng(3, 'twister');ix = randi(numel(m.anatomy), 2e5, 1);
[a, b, c] = ind2sub(size(m.anatomy), ix);
v0 = M0 \ (m.transformorig * [a b c ones(numel(a), 1)]');
assert(max(abs(v0(:) - round(v0(:)))) < 1e-3, 'Session voxels do not fall on T1.mgz voxel centres');
v0 = round(v0);
assert(isequal(double(m.anatomy(ix)), double(S.t1(sub2ind(S.dim, v0(1,:)+1, v0(2,:)+1, v0(3,:)+1)))'), ...
    'Session MRI intensities differ from T1.mgz at corresponding voxels');
S.session_mri_dim = size(m.anatomy);S.session_transform = m.transform;S.session_anatomy = m.anatomy;
end

%% Surfaces (tkr space)
S.hemis = {'lh', 'rh'};
for h = 1:2
    hs = S.hemis{h};
    [wv, f] = read_surf(fullfile(cfg.subj_dir, 'surf', [hs '.white']));
    [pv, f2] = read_surf(fullfile(cfg.subj_dir, 'surf', [hs '.pial']));
    assert(isequal(f, f2) && size(wv, 1) == size(pv, 1), 'white/pial topology differs');
    if min(f(:)) == 0, f = f + 1; end
    th = read_curv(fullfile(cfg.subj_dir, 'surf', [hs '.thickness']));
    assert(numel(th) == size(wv, 1));
    [~, lab, ct] = read_annotation(fullfile(cfg.subj_dir, 'label', [hs '.aparc.annot']), 0);
    [~, parcel] = ismember(lab, ct.table(:, 5));
    names = ct.struct_names;
    medial = parcel == 0 | th <= 0;
    medial(parcel > 0) = medial(parcel > 0) | ismember(names(parcel(parcel > 0)), {'unknown', 'corpuscallosum'});
    mid = (wv + pv) / 2;   % same vertex correspondence: midthickness surface
    e = unique(sort([f(:, [1 2]); f(:, [2 3]); f(:, [3 1])], 2), 'rows');
    len = sqrt(sum((mid(e(:, 1), :) - mid(e(:, 2), :)).^2, 2));
    pm = accumarray(parcel(~medial), th(~medial), [numel(names) 1], @mean, NaN);
    S.surf(h) = struct('hemi', hs, 'white', wv, 'pial', pv, 'mid', mid, 'faces', f, ...
        'thickness', th(:), 'parcel', parcel(:), 'parcel_names', {names}, 'parcel_mean', pm, ...
        'medial', medial(:), 'graph', graph(e(:, 1), e(:, 2), len / cfg.geodesic_scale, size(mid, 1)), 'mean_edge_mm', mean(len));
end
nv = arrayfun(@(s) size(s.mid, 1), S.surf);
S.vtx_hemi = [ones(nv(1), 1); 2 * ones(nv(2), 1)];
S.vtx_index = [(1:nv(1))'; (1:nv(2))'];
S.thickness_all = [S.surf(1).thickness; S.surf(2).thickness];
S.medial_all = [S.surf(1).medial; S.surf(2).medial];
S.kd_pial = KDTreeSearcher([S.surf(1).pial; S.surf(2).pial]);
S.kd_mid = KDTreeSearcher([S.surf(1).mid; S.surf(2).mid]);
S.kd_white = KDTreeSearcher([S.surf(1).white; S.surf(2).white]);

%% FreeSurfer colour LUT for label names
fid = fopen(fullfile(cfg.fs_home, 'FreeSurferColorLUT.txt'));
C = textscan(fid, '%d %s %*d %*d %*d %*d', 'CommentStyle', '#');fclose(fid);
S.lut = containers.Map(num2cell(double(C{1})), C{2});
end
