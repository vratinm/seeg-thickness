% Open the six saved anatomy-only sanity-check figures in Quest GNOME MATLAB.
% Run this copy from the dated Quest export directory. No processing is rerun.
export_dir=fileparts(mfilename('fullpath'));
derived_dir=fileparts(export_dir);
addpath('/projects/p32942/fieldtrip');ft_defaults;
files={ ...
    fullfile(export_dir,'NM27_FieldTrip_opaque.fig'), ...
    fullfile(export_dir,'NM27_FieldTrip_depth.fig'), ...
    fullfile(derived_dir,'NM27_native_electrode_render.fig'), ...
    fullfile(derived_dir,'NM27_CT_MRI_FieldTrip.fig'), ...
    fullfile(derived_dir,'NM27_mni_electrode_render.fig'), ...
    fullfile(export_dir,'NM27_MNI_MRI_FieldTrip.fig')};
for i=1:numel(files)
    assert(exist(files{i},'file')==2,'Missing saved figure: %s',files{i});
end
for i=1:numel(files)
    h=openfig(files{i},'new','visible');
    rotate3d(h,'on');
end
fprintf('Opened six saved anatomy figures. No registration or placement was rerun.\n');
fprintf('This remains a partial sanity-check snapshot; O14 and O15 overlap.\n');
