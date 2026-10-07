% Display-only demonstration: no measured neural activity is shown.
addpath(fileparts(mfilename('fullpath')));
addpath(fileparts(fileparts(mfilename('fullpath'))));
c=nm27_config();addpath(c.fieldtrip_path);ft_defaults;ft_hastoolbox('spm12',1);
demo_dir=fullfile(c.outdir,'placement_sessions','NM27_20260930T121609_d2f7a314', ...
    'SANITY_CHECK_UNVERIFIED_20260930T174723_f51325ba','MNI_SIMULATED_DEMO');
D=load(fullfile(demo_dir,'NM27_MNI_SIMULATED.mat'));
S=load(fullfile(demo_dir,'NM27_MRI_MNI.mat'),'mri_mni');
assert(strcmp(D.provenance.status,'SIMULATED_VALUES_UNVERIFIED_POSITIONS'));
elec=D.elec_mni;values=D.simulated_values;
L=load(fullfile(c.fieldtrip_path,'template','anatomy','surface_pial_left.mat'));
R=load(fullfile(c.fieldtrip_path,'template','anatomy','surface_pial_right.mat'));
% Mesh simplification is for display only; contact coordinates are untouched.
lp=reducepatch(struct('faces',L.mesh.tri,'vertices',L.mesh.pos),.2);
rp=reducepatch(struct('faces',R.mesh.tri,'vertices',R.mesh.pos),.2);
L=struct('pos',lp.vertices,'tri',lp.faces);R=struct('pos',rp.vertices,'tri',rp.faces);
cmap=parula(256);
h=figure('Name','MNI SIMULATED overlay - NOT EDF activity','Color','w', ...
    'Position',[40 40 1300 800],'Renderer','opengl','InvertHardcopy','off');
for k=1:2
    ax=axes('Parent',h,'Position',[.025+.49*(k-1) .18 .45 .62]);hold(ax,'on');
    ft_plot_mesh(L,'facecolor',[.78 .78 .70],'facealpha',.10,'edgecolor','none');
    ft_plot_mesh(R,'facecolor',[.78 .78 .70],'facealpha',.10,'edgecolor','none');
    rng(27,'twister');ft_plot_cloud(elec.elecpos,values,'unit','mm','radius',6, ...
        'scalerad','no','clim',[-1 1],'colormap',cmap,'cloudtype','cloud');
    plot3(elec.elecpos(:,1),elec.elecpos(:,2),elec.elecpos(:,3),'k.','MarkerSize',12);
    axis equal off;view([-70+140*(k-1) 25]);camproj orthographic;
    lighting gouraud;camlight headlight;
    colormap(ax,cmap);caxis(ax,[-1 1]);
end
cb=colorbar;cb.Position=[.94 .25 .015 .45];ylabel(cb,'Simulated value (a.u.)');
annotation(h,'textbox',[.02 .92 .96 .06],'String','SIMULATED VALUES | MNI template | UNVERIFIED POSITIONS', ...
    'EdgeColor','none','FontSize',17,'FontWeight','bold','HorizontalAlignment','center');
annotation(h,'textbox',[.03 .03 .94 .10], ...
    'String',{'Four arbitrary values; no EDF data or measured activation.', ...
    '6 mm clouds are display kernels, not activation extent. Native depth positions were warped to MNI; no surface projection.'}, ...
    'EdgeColor','none','FontSize',11,'HorizontalAlignment','center');
rotate3d(h,'on');drawnow;
savefig(h,fullfile(demo_dir,'NM27_MNI_SIMULATED_clouds.fig'));
print(h,fullfile(demo_dir,'NM27_MNI_SIMULATED_clouds.png'),'-dpng','-r140','-opengl');
% Cross-sections through each contact in this subject's normalized MRI.
h2=figure('Name','SIMULATED values on normalized subject MRI','Color','w','Position',[50 50 1100 950]);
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
    idx=1+round((values(k)+1)/2*255);rgb=repmat(reshape(cmap(idx,:),1,1,3),size(xx,1),size(xx,2),1);
    overlay=image(ax,xs,ys,rgb);set(overlay,'AlphaData',opacity);
    plot(ax,p(1),p(2),'k+','MarkerSize',8,'LineWidth',1.2);
    axis(ax,'image');xlabel(ax,'MNI x (mm)');ylabel(ax,'MNI y (mm)');
    title(ax,sprintf('%s | simulated %.2f a.u. | z=%.1f mm',elec.label{k},values(k),p(3)),'Interpreter','none');
end
sgtitle(h2,{'SIMULATED VALUES on normalized NM27 MRI','Unverified positions; each panel shows one 6 mm display kernel'},'FontSize',14);
savefig(h2,fullfile(demo_dir,'NM27_MNI_SIMULATED_MRI.fig'));
print(h2,fullfile(demo_dir,'NM27_MNI_SIMULATED_MRI.png'),'-dpng','-r140','-opengl');
fprintf('MNI_SIMULATED_RENDER_COMPLETE: %s\n',demo_dir);
