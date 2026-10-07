function view_nm27_mni(step56_dir,varargin)
% Show MNI-normalized NM27 contacts on the FieldTrip MNI templates.
%   view_nm27_mni(step56_dir)                 % a STEP5_6_UNVERIFIED_* folder
%   view_nm27_mni(step56_dir,'visible','on')  % also open the figures
% Writes into step56_dir:
%   NM27_MNI_3D.fig / NM27_MNI_3D_{left,top,front}.png  contacts inside a
%       see-through template pial surface, coloured by shaft, ends labelled
%   NM27_MNI_slices.png  template T1 slices through each shaft's deepest
%       placed contact; contacts within 3 mm of a slice are drawn on it
% Positions are SPM12 normalizations of UNVERIFIED placements; see the
% folder's log for the session's AC-PC landmark check.

opt=struct('visible','off');
for k=1:2:numel(varargin),assert(isfield(opt,varargin{k}),'Unknown option %s.',varargin{k});opt.(varargin{k})=varargin{k+1};end
code_dir=fileparts(mfilename('fullpath'));addpath(code_dir);addpath(fileparts(code_dir));
c=nm27_config();addpath(c.fieldtrip_path);ft_defaults;
S=load(fullfile(step56_dir,'NM27_elec_mni_UNVERIFIED.mat'),'elec_mni','acpc_mm');e=S.elec_mni;M=e.elecpos;
tok=regexp(e.label,'^(?:POL|EEG) ([A-Za-z]+)(\d+)','tokens','once');
sh=cellfun(@(t) t{1},tok,'uni',0);num=cellfun(@(t) str2double(t{2}),tok);
[us,~,g]=unique(sh,'stable');col=lines(numel(us));
short=@(l) regexprep(regexprep(l,'^(POL|EEG) ',''),'-Ref$','');
note=sprintf('UNVERIFIED placements; session AC-PC %.1f mm',S.acpc_mm);

%% 3D: template pial surfaces + contacts
fig=figure('Color','w','Position',[50 50 1100 850],'Visible',opt.visible);ax=axes(fig);hold(ax,'on');
for h={'left','right'}
    L=load(fullfile(c.fieldtrip_path,'template','anatomy',['surface_pial_' h{1} '.mat']),'mesh');
    [ff,vv]=reducepatch(L.mesh.tri,L.mesh.pos,0.2);   % lighter mesh renders much faster headless
    patch(ax,'Faces',ff,'Vertices',vv,'FaceColor',[0.85 0.85 0.85],'EdgeColor','none','FaceAlpha',0.15);
end
for s=1:numel(us)
    i=find(g==s);[~,o]=sort(num(i));i=i(o);
    plot3(ax,M(i,1),M(i,2),M(i,3),'-','Color',col(s,:),'LineWidth',1);
    scatter3(ax,M(i,1),M(i,2),M(i,3),45,col(s,:),'filled','MarkerEdgeColor','k');
    for j=[i(1) i(end)],text(ax,M(j,1),M(j,2),M(j,3),['  ' short(e.label{j})],'FontSize',8,'Color',col(s,:)*0.7);end
    [~,o2]=min(M(i,1));text(ax,M(i(o2),1)-10,M(i(o2),2),M(i(o2),3),us{s},'FontWeight','bold','FontSize',13,'Color',col(s,:));
end
axis(ax,'equal','off');lighting(ax,'gouraud');
title(ax,{'NM27 contacts in MNI space (FieldTrip template cortex)',note},'Interpreter','none');
savefig(fig,fullfile(step56_dir,'NM27_MNI_3D.fig'));
views={'left',[-90 0];'top',[0 90];'front',[180 0]};
for k=1:size(views,1)
    view(ax,views{k,2});delete(findall(ax,'Type','light'));camlight(ax,'headlight');
    print(fig,fullfile(step56_dir,['NM27_MNI_3D_' views{k,1} '.png']),'-dpng','-r130');
end
if strcmp(opt.visible,'off'),close(fig);end

%% Template slices through each shaft's deepest (most medial) placed contact
tm=ft_read_mri(fullfile(c.fieldtrip_path,'template','anatomy','single_subj_T1.nii'));A=double(tm.anatomy);
lim=prctile(A(A>0),[1 99.5]);g2=-40:0.5:40;
planes={'axial',3,[1 2],'x (L-R)','y (P-A)';'coronal',2,[1 3],'x (L-R)','z (I-S)';'sagittal',1,[2 3],'y (P-A)','z (I-S)'};
fig=figure('Color','w','Position',[50 50 1050 330*numel(us)],'Visible','off');
for s=1:numel(us)
    i=find(g==s);[~,o]=min(abs(M(i,1)));p=M(i(o),:);
    for q=1:3
        ax=subplot(numel(us),3,(s-1)*3+q,'Parent',fig);n=planes{q,2};a2=planes{q,3};
        [H,V]=meshgrid(g2,g2);X=repmat(p,numel(H),1);X(:,a2(1))=p(a2(1))+H(:);X(:,a2(2))=p(a2(2))+V(:);
        v=tm.transform\[X ones(size(X,1),1)]';
        I=interp3(A,v(2,:),v(1,:),v(3,:),'linear',0);I=reshape(min(max((I-lim(1))/diff(lim),0),1),size(H));
        imagesc(ax,p(a2(1))+g2,p(a2(2))+g2,I);colormap(ax,gray);set(ax,'YDir','normal');axis(ax,'image');hold(ax,'on');
        for s2=1:numel(us)
            near=g==s2&abs(M(:,n)-p(n))<=3;
            plot(ax,M(near,a2(1)),M(near,a2(2)),'o','MarkerFaceColor',col(s2,:),'MarkerEdgeColor','w','MarkerSize',6);
        end
        xlabel(ax,planes{q,4});ylabel(ax,planes{q,5});
        title(ax,sprintf('%s through %s (%.0f, %.0f, %.0f)',planes{q,1},short(e.label{i(o)}),p),'FontSize',9);
    end
end
sgtitle(fig,{'NM27 contacts on the MNI template T1 (contacts within 3 mm of each slice)',note},'Interpreter','none','FontSize',10);
print(fig,fullfile(step56_dir,'NM27_MNI_slices.png'),'-dpng','-r110');close(fig);
fprintf('VIEW_MNI_COMPLETE %s\n',step56_dir);
end
