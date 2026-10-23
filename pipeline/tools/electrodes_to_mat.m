function electrodes_to_mat(csvfile)
% Turn <SUBJ>_electrodes.csv (from export_localization.py) into <SUBJ>_electrodes.mat holding one MATLAB table,
% `electrodes` (nElec x 5: name, mni_x, mni_y, mni_z, tissue), so `load` or double-clicking shows it directly.
%   electrodes_to_mat('~/rave_data/data_dir/YAEL/NM29/deliverables/NM29_electrodes.csv')
% Run in MATLAB on the Mac, or on Quest:  matlab -batch "addpath('/projects/p32942/rave/tools'); electrodes_to_mat('...')"
opts = detectImportOptions(csvfile, 'TextType', 'string');
opts = setvartype(opts, {'name', 'tissue'}, 'string');
electrodes = readtable(csvfile, opts);
assert(isequal(electrodes.Properties.VariableNames, {'name', 'mni_x', 'mni_y', 'mni_z', 'tissue'}), ...
    'Unexpected columns in %s', csvfile);
electrodes.tissue = categorical(electrodes.tissue);
[folder, base] = fileparts(csvfile);
subj = extractBefore(base, '_electrodes');
electrodes.Properties.Description = sprintf(['%s localized contacts. MNI = MNI152NLin2009bAsym (nonlinear, ANTs affine+SyN via YAEL). ' ...
    'tissue: grey if grey matter within 1.0 mm of the contact; outside if > 1.2 mm from grey/white; else white ' ...
    '(FreeSurfer aparc+aseg, native space).'], subj);
electrodes.Properties.VariableUnits = {'', 'mm', 'mm', 'mm', ''};
out = fullfile(folder, [base '.mat']);
save(out, 'electrodes');
fprintf('%s: %d electrodes -> %s\n', subj, height(electrodes), out);
end
