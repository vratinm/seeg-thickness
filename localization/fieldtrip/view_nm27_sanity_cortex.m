% Native cortical views of the fixed four-contact, unverified practice export.
% Recompute the surface transform from this session's MRI; no MNI inputs.
addpath(fileparts(mfilename('fullpath')));
addpath(fileparts(fileparts(mfilename('fullpath'))));
c=nm27_config();addpath(c.fieldtrip_path);ft_defaults;
session_dir=fullfile(c.outdir,'placement_sessions','NM27_20260930T121609_d2f7a314');
export_dir=fullfile(session_dir,'SANITY_CHECK_UNVERIFIED_20260930T174723_f51325ba');
E=load(fullfile(export_dir,'NM27_elec_acpc_fr.mat'));
assert(strcmp(E.provenance.status,'SANITY_CHECK_UNVERIFIED'));
assert(strcmp(E.provenance.source_session,session_dir));
S=load(E.provenance.mri_file,'fsmri_acpc');
assert(isequaln(S.fsmri_acpc.transform,E.provenance.context.mri_transform));
assert(strcmp(S.fsmri_acpc.coordsys,'acpc')&&strcmp(S.fsmri_acpc.unit,'mm'));
assert(strcmp(E.elec_acpc_fr.coordsys,'acpc')&&strcmp(E.elec_acpc_fr.unit,'mm'));
T=load(fullfile(c.outdir,'mni_export_20260930T042214Z','NM27_surface_to_scanner.mat'));
raw=ft_read_mri(c.t1_mgz);raw=ft_convert_units(raw,'mm');
one_to_zero=eye(4);one_to_zero(1:3,4)=-1;
expected=T.voxel0_to_scanner*one_to_zero;
assert(max(abs(expected(:)-raw.transform(:)))<1e-4,'Surface/MRI header mismatch.');
% Interactive ft_volumerealign defaults to cfg.flip='yes'. Reproduce that
% exact voxel permutation before comparing anatomy or combining transforms.
flipcfg=[];flipcfg.method='flip';flipcfg.trackcallinfo='no';flipcfg.showcallinfo='no';
upright=ft_volumereslice(flipcfg,raw);
assert(isequal(size(upright.anatomy),size(S.fsmri_acpc.anatomy)),'MRI voxel grid changed.');
assert(isequaln(upright.anatomy,S.fsmri_acpc.anatomy),'Saved MRI differs from the expected reordered source.');
assert(isfield(S.fsmri_acpc,'transformorig'),'Saved MRI lacks its pre-landmark transform.');
assert(max(abs(upright.transform(:)-S.fsmri_acpc.transformorig(:)))<1e-4, ...
    'Reordered MRI transform does not match saved alignment provenance.');
surface_to_session=(S.fsmri_acpc.transform/upright.transform)*T.surface_to_scanner;
fprintf('MRI_VOXEL_ORDER_AND_TRANSFORM_VERIFIED\n');
clear raw upright S
subject_dir=fileparts(fileparts(c.t1_mgz));
L=ft_read_headshape(fullfile(subject_dir,'surf','lh.pial'));
R=ft_read_headshape(fullfile(subject_dir,'surf','rh.pial'));
L.pos=ft_warp_apply(surface_to_session,L.pos);
R.pos=ft_warp_apply(surface_to_session,R.pos);
L.coordsys='acpc';R.coordsys='acpc';L.unit='mm';R.unit='mm';
elec=E.elec_acpc_fr;
fig=figure('Name','NM27 practice cortical views - UNVERIFIED', ...
    'Color','w','Position',[40 40 1400 800],'Renderer','opengl','InvertHardcopy','off');
for panel=1:2
    ax=axes('Parent',fig,'Position',[.025+.5*(panel-1) .18 .45 .62]);
    hold(ax,'on');
    if panel==1,opacity=1;caption='Opaque cortex';else,opacity=.15;caption='Transparent cortex / depth contacts';end
    ft_plot_mesh(L,'facecolor',[.78 .78 .68],'edgecolor','none','facealpha',opacity);
    ft_plot_mesh(R,'facecolor',[.78 .78 .68],'edgecolor','none','facealpha',opacity);
    ft_plot_sens(elec,'style','m.','label','on','fontcolor','k','fontsize',9,'fiducial',false);
    set(findobj(ax,'Type','line'),'MarkerSize',22);
    axis(ax,'equal');axis(ax,'tight');axis(ax,'off');
    view(ax,[-70 25]);camproj(ax,'orthographic');
    material(ax,'dull');lighting(ax,'gouraud');camlight(ax,'headlight');
    set(ax,'Clipping','off');
    annotation(fig,'textbox',[.025+.5*(panel-1) .83 .45 .05], ...
        'String',caption,'EdgeColor','none','FontSize',14,'HorizontalAlignment','center');
end
annotation(fig,'textbox',[.03 .93 .94 .05], ...
    'String','NM27 | SANITY CHECK - UNVERIFIED PLACEMENT', ...
    'EdgeColor','none','FontSize',18,'FontWeight','bold','HorizontalAlignment','center');
annotation(fig,'textbox',[.03 .025 .94 .11], ...
    'String',{sprintf('%d practice contacts on this session''s FreeSurfer cortical surface.',numel(elec.label)), ...
    'Positions and EDF assignments are unverified. Opaque cortex can hide depth contacts.', ...
    'Magenta markers show positions only; no activity values or cortical projection are applied.'}, ...
    'EdgeColor','none','FontSize',11,'HorizontalAlignment','center');
rotate3d(fig,'on');drawnow;
stem=fullfile(export_dir,'NM27_SANITY_CHECK_cortex');
savefig(fig,[stem '.fig']);print(fig,[stem '.png'],'-dpng','-r160');
fprintf('SANITY_CORTEX_COMPLETE: %s.png\n',stem);
