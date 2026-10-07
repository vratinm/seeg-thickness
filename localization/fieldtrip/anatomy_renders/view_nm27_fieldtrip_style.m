% Run this script in Quest GNOME MATLAB from the dated export directory.
% Opens full-resolution figures rendered with ft_plot_mesh and ft_plot_sens.
% The figures preserve the existing nine-contact snapshot, including O14/O15.
export_dir=fileparts(mfilename('fullpath'));
for name={'NM27_FieldTrip_opaque.fig','NM27_FieldTrip_depth.fig'}
    h=openfig(fullfile(export_dir,name{1}),'new','visible');
    rotate3d(h,'on');
end
fprintf('Rotate either figure with the mouse. No processing was rerun.\n');
