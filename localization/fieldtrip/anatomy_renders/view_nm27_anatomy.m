% View saved anatomical results in Quest GNOME MATLAB. No processing is rerun.
export_dir=fileparts(mfilename('fullpath'));
addpath('/projects/p32942/fieldtrip'); ft_defaults;
N=load(fullfile(export_dir,'NM27_native_surfaces_ACPC.mat'));
T=load(fullfile(export_dir,'MNI_template_surfaces.mat'));
E=load(fullfile(export_dir,'NM27_elec_MNI_export.mat'));
figure('Name','NM27 native ACPC cortex and electrodes','Color',[.07 .09 .13]);
draw_brain(N.left,N.right,N.elec_acpc);
title('NM27 native cortex / ACPC — partial contacts','Color','w');
figure('Name','NM27 contacts on MNI template','Color',[.07 .09 .13]);
draw_brain(T.left,T.right,E.elec_mni_export);
title('MNI TEMPLATE cortex — partial NM27 contacts','Color','w');
if exist(fullfile(export_dir,'NM27_MRI_MNI.nii'),'file')
    filename=fullfile(export_dir,'NM27_MRI_MNI.nii');
else
    filename=fullfile(export_dir,'NM27_MRI_MNI.nii.gz');
end
mri_mni_view=ft_read_mri(filename);
mri_mni_view.coordsys='mni';
figure('Name','NM27 normalized subject MRI','Color','k');
ft_plot_ortho(mri_mni_view.anatomy,'transform',mri_mni_view.transform,'style','intersect');
ft_plot_sens(E.elec_mni_export,'label','on','fontcolor','w','style','m.');
axis equal; rotate3d on;
title('NM27 subject MRI in MNI space — partial contacts','Color','w');
fprintf('Loaded saved data only. Rotate the 3D figures with the mouse.\n');
fprintf('O14 and O15 still overlap. No shafts or missing contacts were inferred.\n');
function draw_brain(left,right,elec)
hold on
patch('Faces',left.faces,'Vertices',left.vertices,'FaceColor',[.72 .77 .84], ...
    'EdgeColor','none','FaceAlpha',.18);
patch('Faces',right.faces,'Vertices',right.vertices,'FaceColor',[.72 .77 .84], ...
    'EdgeColor','none','FaceAlpha',.18);
ft_plot_sens(elec,'label','on','fontcolor','w','style','m.');
axis equal off;view([-70 20]);lighting gouraud;camlight;rotate3d on;
end
