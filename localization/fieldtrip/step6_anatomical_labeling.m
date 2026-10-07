% step6_anatomical_labeling.m
% Label the currently saved contacts; upstream files are read-only.
% Partial/duplicate placements are preserved. Successful execution does not
% validate electrode placement or normalization.

restoredefaultpath
addpath(fileparts(mfilename('fullpath')));
cfg_nm27 = nm27_config();
addpath(cfg_nm27.fieldtrip_path);
ft_defaults

native_data = load(fullfile(cfg_nm27.outdir, ...
    [cfg_nm27.subjID '_elec_acpc_fr.mat']), 'elec_acpc_fr');
mni_data = load(fullfile(cfg_nm27.outdir, ...
    [cfg_nm27.subjID '_elec_mni_frv.mat']), 'elec_mni_frv');
elec_acpc_fr = native_data.elec_acpc_fr;
elec_mni_frv = mni_data.elec_mni_frv;
nchan = numel(elec_acpc_fr.label);
assert(isequal(elec_acpc_fr.label(:), elec_mni_frv.label(:)), ...
    'Native and MNI channel labels/order differ; upstream data were not changed.');
assert(isequal(size(elec_acpc_fr.elecpos), [nchan 3]) && ...
    isequal(size(elec_mni_frv.elecpos), [nchan 3]), ...
    'Each saved channel must have one native and one MNI coordinate row.');
assert(strcmp(elec_acpc_fr.unit, 'mm') && strcmp(elec_mni_frv.unit, 'mm'), ...
    'Expected electrode coordinates in millimeters.');
assert(strcmp(elec_acpc_fr.coordsys, 'acpc') && strcmp(elec_mni_frv.coordsys, 'mni'), ...
    'Expected ACPC native coordinates and MNI normalized coordinates.');

% aparc+aseg is a volumetric atlas: a second mesh/template file is unnecessary.
aparc_aseg = ft_read_atlas(cfg_nm27.aparc_aseg_mgz);
native_mri = ft_read_mri(cfg_nm27.t1_mgz);
aligned_data = load(fullfile(cfg_nm27.outdir, ...
    [cfg_nm27.subjID '_fsmri_acpc.mat']), 'fsmri_acpc');
fsmri_acpc = aligned_data.fsmri_acpc;
assert(isequal(aparc_aseg.dim, native_mri.dim) && ...
    max(abs(aparc_aseg.transform(:) - native_mri.transform(:))) < 1e-6, ...
    'FreeSurfer atlas and T1 do not share the same voxel grid.');
assert(strcmp(fsmri_acpc.coordsys, 'acpc') && strcmp(fsmri_acpc.unit, 'mm'), ...
    'Expected the saved MRI transform to describe ACPC millimeter coordinates.');
% Interactive ft_volumerealign first permuted/flipped the T1 voxel array.
% Verify that exact reordering in memory before using transformorig.
flip_cfg = [];
flip_cfg.method = 'flip';
reordered_mri = ft_volumereslice(flip_cfg, native_mri);
assert(isfield(fsmri_acpc, 'transformorig') && ...
    max(abs(fsmri_acpc.transformorig(:) - reordered_mri.transform(:))) < 1e-6 && ...
    isequaln(fsmri_acpc.anatomy, reordered_mri.anatomy), ...
    'Saved ACPC MRI does not match the T1 voxel reordering; inspect its provenance.');
% Reuse the existing Step 1 transform IN MEMORY. No registration is rerun.
% Merely assigning coordsys='acpc' to the raw atlas would not align it.
native_to_acpc = fsmri_acpc.transform / fsmri_acpc.transformorig;
aparc_aseg.transform = native_to_acpc * aparc_aseg.transform;
aparc_aseg.coordsys = 'acpc';
assert(strcmp(aparc_aseg.unit, 'mm'), 'Expected atlas units in millimeters.');
clear native_mri reordered_mri aligned_data fsmri_acpc

aal_atlas = ft_read_atlas(fullfile(cfg_nm27.fieldtrip_path, ...
    'template', 'atlas', 'aal', 'ROI_MNI_V4.nii'));
assert(strcmp(aal_atlas.coordsys, 'mni') && strcmp(aal_atlas.unit, 'mm'), ...
    'Expected the AAL atlas in MNI millimeter coordinates.');

label_aparc = cell(nchan, 1);
label_aal = cell(nchan, 1);
for i = 1:nchan
    label_aparc{i} = lookup_contact(elec_acpc_fr.elecpos(i,:), aparc_aseg);
    label_aal{i} = lookup_contact(elec_mni_frv.elecpos(i,:), aal_atlas);
    fprintf('%d/%d %s: %s | %s\n', i, nchan, elec_acpc_fr.label{i}, ...
        label_aparc{i}, label_aal{i});
end

result_table = table(elec_acpc_fr.label(:), ...
    elec_acpc_fr.elecpos(:,1), elec_acpc_fr.elecpos(:,2), elec_acpc_fr.elecpos(:,3), ...
    elec_mni_frv.elecpos(:,1), elec_mni_frv.elecpos(:,2), elec_mni_frv.elecpos(:,3), ...
    label_aparc, label_aal, ...
    'VariableNames', {'channel', 'x_acpc', 'y_acpc', 'z_acpc', ...
                     'x_mni', 'y_mni', 'z_mni', ...
                     'label_native_aparc', 'label_mni_aal'});
writetable(result_table, fullfile(cfg_nm27.outdir, ...
    [cfg_nm27.subjID '_electrode_labels.csv']));
save(fullfile(cfg_nm27.outdir, ...
    [cfg_nm27.subjID '_electrode_labels.mat']), 'result_table');
disp('Step 6 done. This run labels the saved data; placement QC remains separate.');
disp(fullfile(cfg_nm27.outdir, [cfg_nm27.subjID '_electrode_labels.csv']));
disp(result_table);

function name = lookup_contact(position, atlas)
name = 'unknown';
if ~all(isfinite(position))
    return  % Retain unplaced rows without inventing coordinates or labels.
end
cfg = [];
cfg.roi = position;
cfg.atlas = atlas;
cfg.output = 'single';  % Select LABEL lookup rather than ROI mask creation.
cfg.minqueryrange = 1;
cfg.maxqueryrange = 1;
cfg.round2nearestvoxel = 'no';
% A source containing the query point avoids repeatedly expanding the full
% atlas to millions of positions. atlas_lookup maps this point into atlas
% voxel coordinates. cfg.inputcoord is unsupported in this FieldTrip version.
query = struct('pos', position, 'unit', atlas.unit, ...
    'coordsys', atlas.coordsys, 'inside', true);
labels = ft_volumelookup(cfg, query);
assert(isstruct(labels) && isfield(labels, 'name') && isfield(labels, 'count'), ...
    'ft_volumelookup did not return anatomical label counts.');
if ~isempty(labels.count)
    [count, index] = max(labels.count);
    if count > 0
        name = labels.name{index};
    end
end
end
