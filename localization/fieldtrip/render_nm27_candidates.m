function render_nm27_candidates(candidate_file)
% CT evidence views. Colored markers indicate candidates, never activity.
S=load(candidate_file);P=S.provenance;folder=fileparts(candidate_file);
C=load(P.ct_source,'ct_acpc_f');ct=C.ct_acpc_f;
assert(isequal(ct.transform,P.ct_transform)&&isequal(ct.dim,P.ct_dim));
colors=lines(max(1,numel(S.shafts)));
h=figure('Visible','off','Color','w','Position',[10 10 1500 600]);
for panel=1:2
    subplot(1,2,panel);hold on;
    T=S.blob_table;compact=T.volume_mm3<=35&T.bbox_diagonal_mm<=6&T.num_voxels>=2;
    scatter3(T.x_acpc_mm(compact),T.y_acpc_mm(compact),T.z_acpc_mm(compact),9,[.75 .75 .75],'.');
    for k=1:numel(S.shafts)
        s=S.shafts(k);p=s.positions;
        plot3(p(:,1),p(:,2),p(:,3),'-o','Color',colors(k,:),'MarkerFaceColor',colors(k,:),'MarkerSize',4);
        text(p(end,1),p(end,2),p(end,3),[' ' s.id],'FontWeight','bold','Color',colors(k,:));
    end
    axis equal;grid on;xlabel('ACPC x (mm)');ylabel('ACPC y (mm)');zlabel('ACPC z (mm)');
    if panel==1,view(3);else,view(0,90);end
    title('Independent CT candidates — identities/counts unverified');
end
print(h,fullfile(folder,'candidate_overview.png'),'-dpng','-r130');close(h);
F=griddedInterpolant({1:ct.dim(1),1:ct.dim(2),1:ct.dim(3)},ct.anatomy,'linear','none');
invT=inv(ct.transform);
for k=1:numel(S.shafts)
    s=S.shafts(k);e1=s.direction;origin=s.center;
    normal=[0 0 1];if abs(dot(normal,e1))>.8,normal=[0 1 0];end
    e2=cross(e1,normal);e2=e2/norm(e2);e3=cross(e1,e2);
    along=(s.positions-origin)*e1';limits=[min(along)-4 max(along)+4];
    long=linspace(limits(1),limits(2),700);wide=linspace(-5,5,150);[A,B]=meshgrid(long,wide);
    h=figure('Visible','off','Color','w','Position',[10 10 1500 650]);
    for panel=1:2
        if panel==1,side=e2;thick=e3;else,side=e3;thick=e2;end
        plane=-inf(size(A));
        for offset=[-.5 0 .5]
            world=origin+A(:)*e1+B(:)*side+offset*thick;
            vox=world*invT(1:3,1:3)'+invT(1:3,4)';
            intensity=reshape(F(vox(:,1),vox(:,2),vox(:,3)),size(A));
            intensity(~isfinite(intensity))=0;plane=max(plane,intensity);
        end
        subplot(2,1,panel);imagesc(long,wide,plane,[0 max(6000,S.params.threshold*1.5)]);
        set(gca,'YDir','normal');colormap(gray(256));axis image;hold on;
        lateral=(s.positions-origin)*side';
        plot(along,lateral,'ro','MarkerSize',10,'LineWidth',1);
        for j=1:s.n,text(along(j),lateral(j)+1.6,sprintf('%02d',j),'Color','y','HorizontalAlignment','center');end
        xlabel('Distance along fitted row (mm)');ylabel('Offset (mm)');
        title(sprintf('%s | %d candidates | orthogonal view %d | 1-mm slab MIP, not a single slice',s.id,s.n,panel));
    end
    sgtitle(sprintf('UNREVIEWED CT evidence | threshold %g | mean spacing %.3f mm | max line residual %.3f mm', ...
        S.params.threshold,s.mean_spacing_mm,s.max_residual_mm));
    print(h,fullfile(folder,[s.id '_CT_evidence.png']),'-dpng','-r130');close(h);
end
fprintf('CANDIDATE_CT_PREVIEWS_SAVED=%s\n',folder);
end
