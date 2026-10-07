% open_nm27_3d.m
% Opens the two rotatable NM27 3D figures (UNVERIFIED placements) in local MATLAB:
%   native: contacts on NM27's own pial surface (session ACPC frame), coloured
%           by 5 mm geodesic-disc thickness; open circles = excluded contacts
%   MNI:    the same contacts after SPM12 normalization, on the FieldTrip
%           MNI template cortex, coloured by shaft
% Drag to rotate, scroll to zoom. Figures were made on Quest by
% view_nm27_localization.m and view_nm27_mni.m.

here = fileparts(mfilename('fullpath'));
files = {fullfile(here, 'localization_views_20260930', 'NM27_contacts_3D_native.fig'), ...
         fullfile(here, 'mni_step5_6_20260930', 'NM27_MNI_3D.fig')};
for k = 1:numel(files)
    assert(exist(files{k}, 'file') == 2, 'Missing %s', files{k});
    f = openfig(files{k}, 'new', 'visible');
    ax = findobj(f, 'Type', 'axes');ax = ax(1);
    axis(ax, 'vis3d');                         % keep the scale fixed while rotating
    view(ax, -90, 10);                         % start from the left side (left temporal implant)
    delete(findall(ax, 'Type', 'light'));camlight(ax, 'headlight');
    r = rotate3d(f);r.Enable = 'on';
    r.ActionPostCallback = @(~, e) relight(e.Axes);   % keep the light behind the viewer
end

function relight(ax)
delete(findall(ax, 'Type', 'light'));camlight(ax, 'headlight');
end
