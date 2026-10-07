% Measured EDF RMS at provisional contact positions; not a task-activation map.
addpath(fileparts(mfilename('fullpath')));
addpath(fileparts(fileparts(mfilename('fullpath'))));
c=nm27_config();addpath(c.fieldtrip_path);ft_defaults;ft_hastoolbox('spm12',1);
demo_dir=fullfile(c.outdir,'placement_sessions','NM27_20260930T121609_d2f7a314', ...
    'SANITY_CHECK_UNVERIFIED_20260930T174723_f51325ba','EDF_MEASURED_RMS_0_60s');
D=load(fullfile(demo_dir,'NM27_EDF_MEASURED_RMS.mat'));
S=load(D.provenance.normalized_mri,'mri_mni');
assert(strcmp(D.provenance.status,'MEASURED_EDF_RMS_UNVERIFIED_LOCATIONS'));
elec=D.elec_mni;values=D.measured_values;
limits=[0 max(values)];assert(limits(2)>0);
L=load(fullfile(c.fieldtrip_path,'template','anatomy','surface_pial_left.mat'));
R=load(fullfile(c.fieldtrip_path,'template','anatomy','surface_pial_right.mat'));
% Mesh simplification is for display only; contact coordinates are untouched.
lp=reducepatch(struct('faces',L.mesh.tri,'vertices',L.mesh.pos),.2);
rp=reducepatch(struct('faces',R.mesh.tri,'vertices',R.mesh.pos),.2);
L=struct('pos',lp.vertices,'tri',lp.faces);R=struct('pos',rp.vertices,'tri',rp.faces);
cmap=parula(256);
h=figure('Name','Measured EDF RMS | unverified contact positions','Color','w', ...
    'Position',[40 40 1300 800],'Renderer','opengl','InvertHardcopy','off');
for k=1:2
    ax=axes('Parent',h,'Position',[.025+.49*(k-1) .18 .45 .62]);hold(ax,'on');
    ft_plot_mesh(L,'facecolor',[.78 .78 .70],'facealpha',.10,'edgecolor','none');
    ft_plot_mesh(R,'facecolor',[.78 .78 .70],'facealpha',.10,'edgecolor','none');
    rng(27,'twister');ft_plot_cloud(elec.elecpos,values,'unit','mm','radius',6, ...
        'scalerad','no','clim',limits,'colormap',cmap,'cloudtype','cloud');
    plot3(elec.elecpos(:,1),elec.elecpos(:,2),elec.elecpos(:,3),'k.','MarkerSize',12);
    axis equal off;view([-70+140*(k-1) 25]);camproj orthographic;
    lighting gouraud;camlight headlight;
    colormap(ax,cmap);caxis(ax,limits);
end
cb=colorbar;cb.Position=[.94 .25 .015 .45];ylabel(cb,'Measured RMS (uV)');
annotation(h,'textbox',[.02 .92 .96 .06],'String','MEASURED EDF RMS | 0-60 s | UNVERIFIED POSITIONS', ...
    'EdgeColor','none','FontSize',17,'FontWeight','bold','HorizontalAlignment','center');
annotation(h,'textbox',[.03 .03 .94 .10], ...
    'String',{'Real recorded amplitude after per-channel mean removal; no baseline comparison or artifact rejection.', ...
    'Recorded reference is unverified. Six-mm clouds are display kernels, not activation extent.'}, ...
    'EdgeColor','none','FontSize',11,'HorizontalAlignment','center');
rotate3d(h,'on');drawnow;
savefig(h,fullfile(demo_dir,'NM27_MNI_EDF_RMS_clouds.fig'));
print(h,fullfile(demo_dir,'NM27_MNI_EDF_RMS_clouds.png'),'-dpng','-r140','-opengl');
% Cross-sections through each contact in this subject's normalized MRI.
h2=figure('Name','Measured EDF RMS on normalized subject MRI','Color','w','Position',[50 50 1100 950]);
mri=S.mri_mni;sample=double(mri.anatomy(1:30:end));sample=sort(sample(sample>0 & isfinite(sample)));
hi=sample(max(1,ceil(.995*numel(sample))));
for k=1:4
    ax=subplot(2,2,k,'Parent',h2);p=elec.elecpos(k,:);
    xs=-90:1:90;ys=-126:1:90;[xx,yy]=meshgrid(xs,ys);
    world=[xx(:) yy(:) repmat(p(3),numel(xx),1)];
    v=ft_warp_apply(inv(mri.transform),world);
    slice=reshape(interpn(double(mri.anatomy),v(:,1),v(:,2),v(:,3),'linear',0),size(xx));
    grayimg=min(1,max(0,slice/hi));imagesc(ax,xs,ys,repmat(grayimg,1,1,3));axis(ax,'xy');hold(ax,'on');
    d2=(xx-p(1)).^2+(yy-p(2)).^2;
    opacity=.8*exp(-d2/(2*3^2));opacity(d2>6^2)=0;
    idx=1+round(values(k)/limits(2)*255);rgb=repmat(reshape(cmap(idx,:),1,1,3),size(xx,1),size(xx,2),1);
    overlay=image(ax,xs,ys,rgb);set(overlay,'AlphaData',opacity);
    plot(ax,p(1),p(2),'k+','MarkerSize',8,'LineWidth',1.2);
    axis(ax,'image');xlabel(ax,'MNI x (mm)');ylabel(ax,'MNI y (mm)');
    title(ax,sprintf('%s | RMS %.2f uV | z=%.1f mm',elec.label{k},values(k),p(3)),'Interpreter','none');
end
sgtitle(h2,{'MEASURED EDF RMS on normalized NM27 MRI | 0-60 s','Mean removed; no artifact rejection; unverified positions; 6 mm display kernels'},'FontSize',14);
savefig(h2,fullfile(demo_dir,'NM27_MNI_EDF_RMS_MRI.fig'));
print(h2,fullfile(demo_dir,'NM27_MNI_EDF_RMS_MRI.png'),'-dpng','-r140','-opengl');
fprintf('MNI_EDF_RMS_RENDER_COMPLETE: %s\n',demo_dir);
