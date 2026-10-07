% Native MRI/electrode QC companion to step4. Does not change placement.
restoredefaultpath
addpath(fileparts(mfilename('fullpath')));
cfg_nm27 = nm27_config();
addpath(cfg_nm27.fieldtrip_path); ft_defaults;
S=load(fullfile(cfg_nm27.outdir,[cfg_nm27.subjID '_fsmri_acpc.mat']),'fsmri_acpc');
E=load(fullfile(cfg_nm27.outdir,[cfg_nm27.subjID '_elec_acpc_fr.mat']),'elec_acpc_fr');
mri=S.fsmri_acpc; elec=E.elec_acpc_fr;
assert(strcmp(mri.coordsys,'acpc')&&strcmp(elec.coordsys,'acpc'), ...
    'MRI and electrodes must both be in the saved ACPC frame.');
assert(strcmp(mri.unit,'mm')&&strcmp(elec.unit,'mm'),'Expected millimeters.');
assert(~isempty(elec.label)&&all(isfinite(elec.elecpos(:))),'No usable saved contacts.');
visible='on';
if ~usejava('desktop'), visible='off'; opengl software; end
h=figure('Name',[cfg_nm27.subjID ' native MRI and contacts'], ...
    'Color','k','Visible',visible,'Position',[60 60 1200 900], ...
    'Renderer','opengl','InvertHardcopy','off');
ax=axes('Parent',h,'Position',[.05 .13 .90 .78]);
ft_plot_ortho(mri.anatomy,'transform',mri.transform,'style','intersect', ...
    'location',median(elec.elecpos,1),'unit','mm');
hold on
ft_plot_sens(elec,'label','on','fontcolor','w','fontsize',10, ...
    'style','m.','fiducial',false);
set(findobj(ax,'Type','line'),'MarkerSize',18);
axis equal off;view([-45 25]);set(ax,'Clipping','off');
annotation(h,'textbox',[.05 .92 .90 .055], ...
    'String',sprintf('%s | Native MRI + saved contacts (ACPC)',cfg_nm27.subjID), ...
    'EdgeColor','none','Color','w','FontSize',18,'HorizontalAlignment','center');
nunique=size(unique(round(elec.elecpos*1e6)/1e6,'rows'),1);
annotation(h,'textbox',[.05 .025 .90 .070], ...
    'String',{sprintf('%d labels / %d unique positions; slices intersect at the median contact position.',numel(elec.label),nunique), ...
    'Overview only: inspect each contact in the registered CT/MRI before accepting localization.'}, ...
    'Color',[.8 .8 .8],'EdgeColor','none','FontSize',11,'HorizontalAlignment','center');
rotate3d(h,'on');drawnow;
stem=fullfile(cfg_nm27.outdir,[cfg_nm27.subjID '_native_electrode_render']);
savefig(h,[stem '.fig']);print(h,[stem '.png'],'-dpng','-r160');
fprintf('STEP4B_COMPLETE: %s.png\n',stem);
