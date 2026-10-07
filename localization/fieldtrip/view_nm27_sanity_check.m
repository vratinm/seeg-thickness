% Render the fixed four-contact practice export with its matching anatomy.
% Positions and EDF assignments remain UNVERIFIED, regardless of session finalization.
addpath(fileparts(mfilename('fullpath')));
addpath(fileparts(fileparts(mfilename('fullpath'))));
cfg_nm27=nm27_config();
addpath(cfg_nm27.fieldtrip_path);ft_defaults;
session_dir=fullfile(cfg_nm27.outdir,'placement_sessions','NM27_20260930T121609_d2f7a314');
export_dir=fullfile(session_dir,'SANITY_CHECK_UNVERIFIED_20260930T174723_f51325ba');
E=load(fullfile(export_dir,'NM27_elec_acpc_fr.mat'));
assert(strcmp(E.provenance.status,'SANITY_CHECK_UNVERIFIED'),'Unexpected export status.');
assert(strcmp(E.provenance.source_session,session_dir),'Unexpected source session.');
S=load(E.provenance.mri_file,'fsmri_acpc');
C=load(E.provenance.ct_file,'ct_acpc_f');
assert(isequaln(S.fsmri_acpc.transform,E.provenance.context.mri_transform),'MRI frame mismatch.');
assert(isequaln(C.ct_acpc_f.transform,E.provenance.context.ct_transform),'CT frame mismatch.');
elec=E.elec_acpc_fr;volumes={S.fsmri_acpc,C.ct_acpc_f};
assert(~isempty(elec.label)&&strcmp(elec.coordsys,'acpc'));
visible='on';if ~usejava('desktop'),visible='off';opengl software;end
h=figure('Name',[cfg_nm27.subjID ' SANITY CHECK - UNVERIFIED'], ...
    'Color','k','Visible',visible,'Position',[60 60 1400 800], ...
    'Renderer','opengl','InvertHardcopy','off');
location=elec.elecpos(1,:);
captions={'Native MRI','Registered post-implant CT'};
% Use the same world-coordinate limits in both panels for a comparable view.
dim=S.fsmri_acpc.dim;
[cx,cy,cz]=ndgrid([1 dim(1)],[1 dim(2)],[1 dim(3)]);
corners=ft_warp_apply(S.fsmri_acpc.transform,[cx(:) cy(:) cz(:)]);
lower=min(corners,[],1);upper=max(corners,[],1);
for panel=1:2
    vol=volumes{panel};
    assert(strcmp(vol.coordsys,'acpc')&&strcmp(vol.unit,'mm'));
    ax=axes('Parent',h,'Position',[.03+(panel-1)*.5 .18 .44 .60]);
    % Robust display limits avoid a few bright metal voxels dimming the CT.
    sampled=double(vol.anatomy(1:50:end));
    sampled=sort(sampled(isfinite(sampled)&sampled>0));
    assert(~isempty(sampled),'No positive image intensities to display.');
    high=sampled(max(1,ceil(.995*numel(sampled))));
    if panel==2,high=max(1000,high);end
    ft_plot_ortho(vol.anatomy,'transform',vol.transform,'style','intersect', ...
        'location',location,'unit','mm','colormap',gray(256),'clim',[0 high]);
    fprintf('%s display window: [0 %.3f]\n',captions{panel},high);
    hold on
    ft_plot_sens(elec,'style','m.','label','on','fontcolor','w','fontsize',9,'fiducial',false);
    set(findobj(ax,'Type','line'),'MarkerSize',17);
    axis equal off;
    xlim([lower(1) upper(1)]);
    ylim([lower(2) upper(2)]);
    zlim([lower(3) upper(3)]);
    view([-45 25]);
    annotation(h,'textbox',[.03+(panel-1)*.5 .82 .44 .055], ...
        'String',captions{panel},'Color','w','FontSize',15, ...
        'EdgeColor','none','HorizontalAlignment','center');
end
annotation(h,'textbox',[.03 .92 .94 .055], ...
    'String',[cfg_nm27.subjID ' | SANITY CHECK - UNVERIFIED PLACEMENT'], ...
    'Color','w','FontSize',20,'FontWeight','bold','EdgeColor','none', ...
    'HorizontalAlignment','center');
annotation(h,'textbox',[.03 .025 .94 .09], ...
    'String',{sprintf('Both sets of planes intersect at saved contact %s in ACPC millimeters.',elec.label{1}), ...
    'Magenta: practice contacts. Locations and EDF assignments are unverified.'}, ...
    'Color',[.8 .8 .8],'FontSize',11,'EdgeColor','none','HorizontalAlignment','center');
rotate3d(h,'on');drawnow;
stem=fullfile(export_dir,[cfg_nm27.subjID '_SANITY_CHECK_CT_MRI']);
savefig(h,[stem '.fig']);print(h,[stem '.png'],'-dpng','-r160');
fprintf('SANITY_FIGURE_COMPLETE: %s.png\n',stem);
