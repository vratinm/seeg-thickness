function cfg = thk_config()
% Paths and parameters for NM27 contact-level cortical thickness sampling.
% All primary work is in native space: FreeSurfer surfaces (tkrRAS) of the
% pre-implant T1 that recon-all used, and contacts mapped into that space.

cfg = struct();
cfg.subjID = 'NM27';
% LOCAL (Mac) copy, 2026-10-04: same method code as Quest thickness_pipeline_v2
% (thk_sample/thk_classify/thk_contacts byte-identical); only paths differ.
% FreeSurfer subject = full real copy of the Quest NM27 reconstruction (7.3.2).
cfg.fs_home = '/Applications/freesurfer/8.2.0';      % used only for mri_info and the colour LUT
cfg.subj_dir = fullfile(getenv('HOME'), 'rave_data/raw_dir/NM27/rave-imaging/fs');
% No FieldTrip placement session: contacts are given in tkrRAS (YAEL) or scanner RAS.
cfg.session_dir = '';
cfg.out_root = '/Users/vratinmankidy/Documents/Codex/2026-09-29/how/outputs/thickness_local/outputs';

% Sampling parameters (radius_mm and sigma_mm are true surface geodesic mm)
cfg.radius_mm = 5;            % geodesic disc radius (method 2, primary)
cfg.sigma_mm = 2.5;           % Gaussian SD for method 3 (geodesic distance)
cfg.gauss_trunc_sd = 3;       % Gaussian truncated at this many SDs
% Dijkstra edge paths overestimate surface geodesics: median edge-path/true
% ratio 1.060 at 5 mm on a flat mesh with the NM27 mean edge length
% (validation_20260930T163238). Mesh edge lengths are divided by this, so a
% 5 mm disc is a 5.3 mm edge-path disc. thk_validate_synthetic re-measures it.
cfg.geodesic_scale = 1.06;
cfg.gm_frac_radius_mm = 2;    % sphere for the grey-matter fraction around a contact

% Eligibility: distance decides, not tissue class. Nearest-voxel class is
% unreliable at the pial boundary (42% of synthetic points exactly on pial
% read as out_of_brain), so cortical_gm and out_of_brain contacts are gated
% only by distance to midthickness. White-matter contacts must also be near
% the white surface: deeper ones map to the wrong patch of cortex
% (anchor > 5 mm geodesic from the true vertex in 62% of points one cortical
% thickness into WM, 20% at half a thickness).
cfg.max_dist_mm = 4;          % exclude contacts farther than this from the midthickness surface
cfg.max_white_dist_mm = 2;    % white_matter contacts: exclude if farther than this from the white surface
cfg.excluded_classes = {'subcortical', 'ventricle_csf'};  % never eligible (hippocampus/amygdala handled separately)
end
