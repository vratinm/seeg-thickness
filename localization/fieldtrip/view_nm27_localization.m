function out_dir=view_nm27_localization(session_dir,varargin)
% Visualize NM27 contact placements from one placement session, in that
% session's own ACPC frame (the frame the contacts were placed in).
%
%   view_nm27_localization(session_dir)
%   view_nm27_localization(session_dir,'contacts',file,'thickness_csv',file, ...
%       'ct_threshold',3200,'window_mm',25,'per_page',6,'visible','off')
%
% contacts: an exported NM27_elec_acpc_f.mat (finalized, or inside a
%   SANITY_CHECK_UNVERIFIED_* folder) or native_contacts_DRAFT.tsv. Default:
%   the newest of these in session_dir. Run nm27_localization('status',
%   session_dir) first so the draft TSV includes your latest placements.
% thickness_csv: optional contact_thickness_UNVERIFIED.csv from
%   thickness_pipeline_v2/run_thk_contacts; colours contacts by the 5 mm
%   geodesic-disc thickness and shows excluded contacts as open circles.
%
% Writes session_dir/LOCALIZATION_VIEWS_<timestamp>/ (never overwritten):
%   NM27_contacts_3D.fig       pial surfaces + contacts; openfig() to rotate
%   NM27_contacts_3D_*.png     left, right, top and front views
%   shaft_<S>_page<k>.png      per contact: axial/coronal/sagittal T1 slices
%                              with CT metal (orange), pial (magenta) and white
%                              (cyan) surface crossings, crosshair on the contact
%   contacts_shown.csv         the exact contact table that was drawn
%
% Coordinates: FreeSurfer surfaces are tkrRAS of T1.mgz; they are moved to
% scanner RAS with mri_info's vox2ras matrices, then into the session ACPC
% frame with fsmri_acpc.transform/transformorig. The session MRI grid is
% checked against T1.mgz first. Shaft names, numbering and positions are drawn
% as placed: nothing here verifies them. Runs headless (matlab -batch) or in
% GNOME MATLAB (pass 'visible','on' to also see the figures).

if nargin<1||isempty(session_dir),error('Give the placement session folder.');end
opt=struct('contacts','','thickness_csv','','ct_threshold',3200,'window_mm',25,'per_page',6, ...
    'visible','off','fs_home','/projects/p32942/freesurfer');
for k=1:2:numel(varargin)
    assert(isfield(opt,varargin{k}),'Unknown option %s.',varargin{k});opt.(varargin{k})=varargin{k+1};
end
code_dir=fileparts(mfilename('fullpath'));addpath(code_dir);addpath(fileparts(code_dir));
c=nm27_config();addpath(fullfile(opt.fs_home,'matlab'));
subj_dir=fileparts(fileparts(c.t1_mgz));

%% Coordinate chain: tkr -> scanner (T1.mgz) -> session ACPC
scan0=mri_info_matrix(opt.fs_home,c.t1_mgz,'--vox2ras');tkr0=mri_info_matrix(opt.fs_home,c.t1_mgz,'--vox2ras-tkr');
S=load(fullfile(session_dir,[c.subjID '_fsmri_acpc.mat']),'fsmri_acpc');mri=S.fsmri_acpc;clear S
assert(strcmp(mri.coordsys,'acpc')&&strcmp(mri.unit,'mm'),'Session MRI is not in ACPC mm.');
% Same grid: every corner voxel of the session MRI is a T1.mgz voxel centre
[a,b,d]=ndgrid([1 size(mri.anatomy,1)],[1 size(mri.anatomy,2)],[1 size(mri.anatomy,3)]);
v0=scan0\(mri.transformorig*[a(:) b(:) d(:) ones(8,1)]');
assert(max(abs(v0(:)-round(v0(:))))<1e-3&&all(round(v0(1:3,:))>=0,'all')&&all(round(v0(1:3,:))<=255,'all'), ...
    'Session MRI grid does not match T1.mgz; surfaces cannot be placed in this session frame.');
acpc_from_tkr=(mri.transform/mri.transformorig)*(scan0/tkr0);

%% Contacts (must come from this session)
if isempty(opt.contacts),opt.contacts=newest_contacts(session_dir,c.subjID);end
[labels,pos,source_status]=read_contacts(opt.contacts,session_dir);
keep=all(isfinite(pos),2);labels=labels(keep);pos=pos(keep,:);
tok=regexp(labels,'^(?:POL|EEG) ([A-Za-z]+)(\d+)','tokens','once');
shaft=labels;num=nan(numel(labels),1);
for k=1:numel(labels)
    if ~isempty(tok{k}),shaft{k}=tok{k}{1};num(k)=str2double(tok{k}{2});end
end
T=table(labels,shaft,num,pos(:,1),pos(:,2),pos(:,3),'VariableNames',{'label','shaft','number','x_acpc','y_acpc','z_acpc'});
T=sortrows(T,{'shaft','number'});
T.m2_thickness=nan(height(T),1);T.eligible=true(height(T),1);T.tissue=repmat({''},height(T),1);
use_thk=~isempty(opt.thickness_csv);
if use_thk
    K=readtable(opt.thickness_csv);[ok,j]=ismember(T.label,K.label);
    T.m2_thickness(ok)=K.m2_geodesic_disc(j(ok));T.eligible(ok)=logical(K.eligible(j(ok)));T.tissue(ok)=K.tissue_class(j(ok));
    T.eligible(~ok)=false;
end
shafts=unique(T.shaft,'stable');col=lines(numel(shafts));
fprintf('VIEW %d contacts in %d shafts from %s (%s)\n',height(T),numel(shafts),opt.contacts,source_status);

out_dir=fullfile(session_dir,['LOCALIZATION_VIEWS_' datestr(now,'yyyymmddTHHMMSS')]);
assert(exist(out_dir,'dir')~=7,'Output exists.');mkdir(out_dir);
T.source=repmat({opt.contacts},height(T),1);T.status=repmat({source_status},height(T),1);
writetable(T,fullfile(out_dir,'contacts_shown.csv'));

%% Surfaces in session ACPC
surf=struct();
for h={'lh','rh'}
    for s={'pial','white'}
        [v,f]=read_surf(fullfile(subj_dir,'surf',[h{1} '.' s{1}]));
        surf.([h{1} '_' s{1}])=struct('v',apply(acpc_from_tkr,v),'f',f+1);
    end
end

%% 3D view
fig=figure('Color','w','Position',[50 50 1100 850],'Visible',opt.visible);ax=axes(fig);hold(ax,'on');
for h={'lh','rh'}
    sp=surf.([h{1} '_pial']);[ff,vv]=reducepatch(sp.f,sp.v,0.2);
    patch(ax,'Faces',ff,'Vertices',vv,'FaceColor',[0.85 0.85 0.85],'EdgeColor','none','FaceAlpha',0.15);
end
centre=mean([surf.lh_pial.v;surf.rh_pial.v],1);
for s=1:numel(shafts)
    i=find(strcmp(T.shaft,shafts{s}));P=[T.x_acpc(i) T.y_acpc(i) T.z_acpc(i)];
    plot3(ax,P(:,1),P(:,2),P(:,3),'-','Color',col(s,:),'LineWidth',1);
    if use_thk
        e=T.eligible(i);
        scatter3(ax,P(e,1),P(e,2),P(e,3),40,T.m2_thickness(i(e)),'filled','MarkerEdgeColor','k');
        scatter3(ax,P(~e,1),P(~e,2),P(~e,3),40,'k');
    else
        scatter3(ax,P(:,1),P(:,2),P(:,3),40,col(s,:),'filled','MarkerEdgeColor','k');
    end
    % Name each end with its contact label, so numbering direction is visible
    [~,o]=max(sum((P-centre).^2,2));out=P(o,:)+8*(P(o,:)-centre)/norm(P(o,:)-centre);
    text(ax,out(1),out(2),out(3),shafts{s},'FontWeight','bold','FontSize',13,'Color',col(s,:));
    for e2=[1 numel(i)]
        text(ax,P(e2,1),P(e2,2),P(e2,3),['  ' short(T.label{i(e2)})],'FontSize',8,'Color',col(s,:)*0.7);
    end
end
if use_thk,colormap(ax,parula);cb=colorbar(ax);cb.Label.String='5 mm geodesic-disc thickness (mm); open = excluded';end
axis(ax,'equal','off');camlight(ax,'headlight');lighting(ax,'gouraud');
title(ax,sprintf('NM27 contacts, session ACPC frame (%s)',source_status),'Interpreter','none');
savefig(fig,fullfile(out_dir,'NM27_contacts_3D.fig'));
views={'left',[-90 0];'right',[90 0];'top',[0 90];'front',[180 0]};
for k=1:size(views,1)
    view(ax,views{k,2});delete(findall(ax,'Type','light'));camlight(ax,'headlight');
    print(fig,fullfile(out_dir,['NM27_contacts_3D_' views{k,1} '.png']),'-dpng','-r130');
end
if strcmp(opt.visible,'off'),close(fig);end

%% Slice pages
C=load(fullfile(session_dir,[c.subjID '_ct_acpc_f.mat']),'ct_acpc_f');ct=C.ct_acpc_f;clear C
assert(strcmp(ct.coordsys,'acpc'),'Session CT is not in ACPC.');
anat=double(mri.anatomy);lim=prctile(anat(anat>0),[1 99.5]);
cta=ct.anatomy;g=-opt.window_mm:0.5:opt.window_mm;
planes={'axial',3,[1 2],{'L','R','P','A'};'coronal',2,[1 3],{'L','R','I','S'};'sagittal',1,[2 3],{'P','A','I','S'}};
allsurf={[surf.lh_pial.v;surf.rh_pial.v],[surf.lh_white.v;surf.rh_white.v]};
for s=1:numel(shafts)
    i=find(strcmp(T.shaft,shafts{s}));P=[T.x_acpc(i) T.y_acpc(i) T.z_acpc(i)];
    pages=ceil(numel(i)/opt.per_page);
    for pg=1:pages
        rows=(pg-1)*opt.per_page+1:min(pg*opt.per_page,numel(i));
        fig=figure('Color','w','Position',[50 50 960 300*numel(rows)],'Visible','off');
        for r=1:numel(rows)
            k=rows(r);p=P(k,:);
            for q=1:3
                ax=subplot(numel(rows),3,(r-1)*3+q,'Parent',fig);
                [rgb,hx,vy]=slice_rgb(anat,lim,cta,opt.ct_threshold,mri.transform,ct.transform,p,g,planes{q,2},planes{q,3});
                image(ax,hx,vy,rgb);set(ax,'YDir','normal');axis(ax,'image');hold(ax,'on');
                ax2=planes{q,3};n=planes{q,2};
                surf_col={[1 0 1],[0 0.9 0.9]};   % pial, white
                for sf=1:2
                    V=allsurf{sf};near=abs(V(:,n)-p(n))<0.5&all(abs(V(:,ax2)-p(ax2))<=opt.window_mm,2);
                    plot(ax,V(near,ax2(1)),V(near,ax2(2)),'.','MarkerSize',3,'Color',surf_col{sf});
                end
                others=abs(P(:,n)-p(n))<2;others(k)=false;
                plot(ax,P(others,ax2(1)),P(others,ax2(2)),'o','Color',[0.2 1 0.2],'MarkerSize',9);
                % Crosshair with an open centre, so the CT metal under the contact stays visible
                plot(ax,p(ax2(1))+[-5 -1.5 NaN 1.5 5 NaN 0 0 NaN 0 0],p(ax2(2))+[0 0 NaN 0 0 NaN -5 -1.5 NaN 1.5 5], ...
                    '-','Color',[0.2 1 0.2],'LineWidth',1.2);
                xlim(ax,hx([1 end]));ylim(ax,vy([1 end]));
                lab=planes{q,4};set(ax,'XTick',[],'YTick',[]);
                text(ax,hx(1),vy(end),[' ' lab{1}],'Color','w','VerticalAlignment','top','FontSize',8);
                text(ax,hx(end),vy(end),[lab{2} ' '],'Color','w','VerticalAlignment','top','HorizontalAlignment','right','FontSize',8);
                text(ax,mean(hx),vy(1),lab{3},'Color','w','VerticalAlignment','bottom','HorizontalAlignment','center','FontSize',8);
                text(ax,mean(hx),vy(end),lab{4},'Color','w','VerticalAlignment','top','HorizontalAlignment','center','FontSize',8);
                if q==1
                    tt=short(T.label{i(k)});
                    if use_thk,tt=sprintf('%s  %s  m2=%.2f mm%s',tt,T.tissue{i(k)},T.m2_thickness(i(k)),repmat(' (excluded)',1,~T.eligible(i(k))));end
                    ylabel(ax,tt,'FontWeight','bold','Interpreter','none');
                end
                if r==1,title(ax,planes{q,1});end
            end
        end
        sgtitle(fig,sprintf('Shaft %s, page %d/%d. Orange = CT > %g, magenta = pial, cyan = white, open + = contact, o = same-shaft contact within 2 mm of slice (%s)', ...
            shafts{s},pg,pages,opt.ct_threshold,source_status),'Interpreter','none','FontSize',10);
        print(fig,fullfile(out_dir,sprintf('shaft_%s_page%d.png',shafts{s},pg)),'-dpng','-r110');close(fig);
    end
    fprintf('VIEW shaft %s: %d contacts, %d page(s)\n',shafts{s},numel(i),pages);
end
fprintf('VIEW_COMPLETE %s\n',out_dir);
end

function M=mri_info_matrix(fs_home,file,flag)
[st,out]=system(sprintf('FREESURFER_HOME=%s %s/bin/mri_info %s %s',fs_home,fs_home,flag,file));
assert(st==0,'mri_info failed: %s',out);M=sscanf(out,'%f',[4 4])';assert(isequal(size(M),[4 4]));
end

function Q=apply(A,P)
Q=(A*[P ones(size(P,1),1)]')';Q=Q(:,1:3);
end

function s=canon(p)
% Quest resolves /projects to /gpfs/projects; compare paths without that prefix or a trailing slash.
s=regexprep(regexprep(char(p),'^/gpfs/','/'),'/+$','');
end

function s=short(l)
s=regexprep(regexprep(l,'^(POL|EEG) ',''),'-Ref$','');
end

function f=newest_contacts(session_dir,subj)
d=[dir(fullfile(session_dir,'SANITY_CHECK_UNVERIFIED_*',[subj '_elec_acpc_f.mat']));
   dir(fullfile(session_dir,[subj '_elec_acpc_f.mat']));dir(fullfile(session_dir,'native_contacts_DRAFT.tsv'))];
assert(~isempty(d),'No contacts in %s. Run nm27_localization(''status'',session_dir) to write the draft table.',session_dir);
[~,k]=max([d.datenum]);f=fullfile(d(k).folder,d(k).name);
end

function [labels,pos,status]=read_contacts(f,session_dir)
[~,~,ext]=fileparts(f);
if strcmpi(ext,'.tsv')
    T=readtable(f,'FileType','text','Delimiter','\t');
    assert(all(ismember({'label','x_acpc_mm','y_acpc_mm','z_acpc_mm'},T.Properties.VariableNames)),'Unexpected TSV columns.');
    assert(strcmp(canon(fileparts(f)),canon(session_dir)),'Draft table is not from this session.');
    labels=T.label;pos=[T.x_acpc_mm T.y_acpc_mm T.z_acpc_mm];status='DRAFT, unverified';
else
    S=load(f);fn=intersect({'elec_acpc_f','elec_acpc_fr'},fieldnames(S));assert(~isempty(fn),'No elec structure in %s.',f);
    e=S.(fn{1});assert(strcmp(e.coordsys,'acpc'),'Contacts are not in ACPC.');
    if isfield(S,'provenance')&&isfield(S.provenance,'source_session')
        assert(strcmp(canon(S.provenance.source_session),canon(session_dir)),'Contacts were placed in a different session (%s).',S.provenance.source_session);
    end
    labels=e.label(:);pos=e.elecpos;
    if isfield(e,'localization_status'),status=e.localization_status;else,status='finalized';end
end
end

function [rgb,hx,vy]=slice_rgb(anat,lim,cta,thr,mri_tf,ct_tf,p,g,n,ax2)
% Sample a plane through p perpendicular to ACPC axis n; display axes ax2.
[H,V]=meshgrid(g,g);X=repmat(p,numel(H),1);X(:,ax2(1))=p(ax2(1))+H(:);X(:,ax2(2))=p(ax2(2))+V(:);
vm=mri_tf\[X ones(size(X,1),1)]';
I=interp3(anat,vm(2,:),vm(1,:),vm(3,:),'linear',0);I=reshape(min(max((I-lim(1))/diff(lim),0),1),size(H));
vc=round(ct_tf\[X ones(size(X,1),1)]');in=all(vc(1:3,:)>=1&vc(1:3,:)<=size(cta)',1);
m=false(1,size(X,1));m(in)=cta(sub2ind(size(cta),vc(1,in),vc(2,in),vc(3,in)))>thr;m=reshape(m,size(H));
rgb=repmat(I,1,1,3);o=cat(3,ones(size(H)),0.55*ones(size(H)),zeros(size(H)));
rgb(repmat(m,1,1,3))=0.3*rgb(repmat(m,1,1,3))+0.7*o(repmat(m,1,1,3));
hx=p(ax2(1))+g;vy=p(ax2(2))+g;
end
