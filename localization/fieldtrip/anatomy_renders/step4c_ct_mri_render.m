% Matched native MRI and registered CT overview using FieldTrip plotting.
% Existing fusion and contact coordinates are read-only.
restoredefaultpath
addpath(fileparts(mfilename('fullpath')));
cfg_nm27=nm27_config();
addpath(cfg_nm27.fieldtrip_path);ft_defaults;
S=load(fullfile(cfg_nm27.outdir,[cfg_nm27.subjID '_fsmri_acpc.mat']),'fsmri_acpc');
C=load(fullfile(cfg_nm27.outdir,[cfg_nm27.subjID '_ct_acpc_f.mat']),'ct_acpc_f');
E=load(fullfile(cfg_nm27.outdir,[cfg_nm27.subjID '_elec_acpc_fr.mat']),'elec_acpc_fr');
elec=E.elec_acpc_fr;volumes={S.fsmri_acpc,C.ct_acpc_f};
assert(~isempty(elec.label)&&strcmp(elec.coordsys,'acpc'));
visible='on';if ~usejava('desktop'),visible='off';opengl software;end
h=figure('Name',[cfg_nm27.subjID ' registered CT and MRI'], ...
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
    ft_plot_sens(elec,'style','m.','label','off','fiducial',false);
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
    'String',[cfg_nm27.subjID ' | MRI / CT alignment overview'], ...
    'Color','w','FontSize',20,'FontWeight','bold','EdgeColor','none', ...
    'HorizontalAlignment','center');
annotation(h,'textbox',[.03 .025 .94 .09], ...
    'String',{sprintf('Both sets of planes intersect at saved contact %s in ACPC millimeters.',elec.label{1}), ...
    'Independent display windows; common ACPC bounds. Magenta: existing partial contacts; alignment needs review.'}, ...
    'Color',[.8 .8 .8],'FontSize',11,'EdgeColor','none','HorizontalAlignment','center');
rotate3d(h,'on');drawnow;
stem=fullfile(cfg_nm27.outdir,[cfg_nm27.subjID '_CT_MRI_FieldTrip']);
savefig(h,[stem '.fig']);print(h,[stem '.png'],'-dpng','-r160');
fprintf('STEP4C_COMPLETE: %s.png\n',stem);
