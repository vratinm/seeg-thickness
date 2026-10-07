% View the existing, matched normalized MRI/electrode export snapshot.
% This does not normalize a new MRI or reuse new contacts with an old warp.
restoredefaultpath
addpath(fileparts(mfilename('fullpath')));
cfg_nm27=nm27_config();
addpath(cfg_nm27.fieldtrip_path);ft_defaults;
ft_hastoolbox('spm12',1); % Restore classes referenced by the saved MRI provenance.
% Replace this directory only with another matched MRI/electrode export.
export_dir=fullfile(cfg_nm27.outdir,'mni_export_20260930T042214Z');
S=load(fullfile(export_dir,'NM27_MRI_MNI.mat'),'mri_mni');
E=load(fullfile(export_dir,'NM27_elec_MNI_export.mat'),'elec_mni_export');
mri=S.mri_mni;elec=E.elec_mni_export;
assert(strcmp(mri.coordsys,'mni')&&strcmp(elec.coordsys,'mni'));
assert(strcmp(mri.unit,'mm')&&strcmp(elec.unit,'mm'));
visible='on';if ~usejava('desktop'),visible='off';opengl software;end
h=figure('Name',[cfg_nm27.subjID ' normalized subject MRI'], ...
    'Color','k','Visible',visible,'Position',[60 60 1200 900], ...
    'Renderer','opengl','InvertHardcopy','off');
ax=axes('Parent',h,'Position',[.05 .16 .90 .68]);
ft_plot_ortho(mri.anatomy,'transform',mri.transform,'style','intersect', ...
    'location',median(elec.elecpos,1),'unit','mm');
hold on
ft_plot_sens(elec,'style','m.','label','on','fontcolor','w', ...
    'fontsize',10,'fiducial',false);
set(findobj(ax,'Type','line'),'MarkerSize',18);
axis equal off;view([-45 25]);set(ax,'Clipping','off');
annotation(h,'textbox',[.05 .92 .90 .055], ...
    'String',[cfg_nm27.subjID ' | Subject MRI normalized to MNI space'], ...
    'Color','w','FontSize',18,'EdgeColor','none','HorizontalAlignment','center');
annotation(h,'textbox',[.05 .025 .90 .08], ...
    'String',{'Saved MRI and electrodes from the same normalization; 9-label partial snapshot.', ...
    'This is NM27 anatomy, distinct from the standard template cortical mesh.'}, ...
    'Color',[.8 .8 .8],'FontSize',11,'EdgeColor','none','HorizontalAlignment','center');
rotate3d(h,'on');drawnow;
stem=fullfile(export_dir,[cfg_nm27.subjID '_MNI_MRI_FieldTrip']);
savefig(h,[stem '.fig']);print(h,[stem '.png'],'-dpng','-r160');
fprintf('STEP5C_COMPLETE: %s.png\n',stem);
