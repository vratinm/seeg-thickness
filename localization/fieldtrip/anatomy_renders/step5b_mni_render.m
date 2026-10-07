% MNI template/electrode companion to step5. No normalization is rerun.
restoredefaultpath
addpath(fileparts(mfilename('fullpath')));
cfg_nm27 = nm27_config();
addpath(cfg_nm27.fieldtrip_path); ft_defaults;
E=load(fullfile(cfg_nm27.outdir,[cfg_nm27.subjID '_elec_mni_frv.mat']),'elec_mni_frv');
elec=E.elec_mni_frv;
assert(any(strcmp(elec.coordsys,{'mni','spm'}))&&strcmp(elec.unit,'mm'), ...
    'Expected normalized electrodes in MNI/SPM millimeters.');
assert(~isempty(elec.label)&&all(isfinite(elec.elecpos(:))),'No usable saved contacts.');
leftfile=fullfile(cfg_nm27.fieldtrip_path,'template','anatomy','surface_pial_left.mat');
rightfile=fullfile(cfg_nm27.fieldtrip_path,'template','anatomy','surface_pial_right.mat');
L=load(leftfile,'mesh');R=load(rightfile,'mesh');
visible='on';
if ~usejava('desktop'), visible='off'; opengl software; end
h=figure('Name',[cfg_nm27.subjID ' MNI template and contacts'], ...
    'Color','w','Visible',visible,'Position',[60 60 1400 780], ...
    'Renderer','opengl','InvertHardcopy','off');
for panel=1:2
    ax=axes('Parent',h,'Position',[.035+(panel-1)*.49 .20 .44 .56]);
    if panel==1, opacity=1;angle=[-90 20];caption='Opaque cortex / lateral view';
    else, opacity=.18;angle=[-40 65];caption='Transparent cortex / depth contacts';end
    hold(ax,'on');
    ft_plot_mesh(L.mesh,'facecolor',[.78 .78 .68],'edgecolor','none','facealpha',opacity);
    ft_plot_mesh(R.mesh,'facecolor',[.78 .78 .68],'edgecolor','none','facealpha',opacity);
    ft_plot_sens(elec,'style','k.','label','off','fiducial',false);
    set(findobj(ax,'Type','line'),'MarkerSize',20);
    axis equal tight off;view(angle);camproj orthographic;
    material dull;lighting gouraud;camlight headlight;
    annotation(h,'textbox',[.035+(panel-1)*.49 .81 .44 .06], ...
        'String',caption,'EdgeColor','none','FontSize',13,'HorizontalAlignment','center');
end
annotation(h,'textbox',[.035 .90 .93 .07], ...
    'String',[cfg_nm27.subjID ' | Normalized contacts on the MNI template cortex'], ...
    'EdgeColor','none','FontSize',17,'FontWeight','bold','HorizontalAlignment','center');
nunique=size(unique(round(elec.elecpos*1e6)/1e6,'rows'),1);
annotation(h,'textbox',[.035 .03 .93 .09], ...
    'String',{sprintf('%d saved labels / %d unique positions. Existing contact coordinates are unchanged.',numel(elec.label),nunique), ...
    'Standard template anatomy; the normalized subject MRI is a separate volume.', ...
    'Partial placement snapshot. Native CT/MRI and normalization QC are required.'}, ...
    'EdgeColor','none','Color',[.35 .35 .35],'FontSize',11,'HorizontalAlignment','center');
rotate3d(h,'on');drawnow;
stem=fullfile(cfg_nm27.outdir,[cfg_nm27.subjID '_mni_electrode_render']);
savefig(h,[stem '.fig']);print(h,[stem '.png'],'-dpng','-r160');
fprintf('STEP5B_COMPLETE: %s.png\n',stem);
fprintf('Templates: %s\n%s\n',leftfile,rightfile);
