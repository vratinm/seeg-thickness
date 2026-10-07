function out_dir=run_nm27_step5_step6_session(session_dir,contacts_file)
% Steps 5-6 for one placement session (UNVERIFIED sanity version).
%   run_nm27_step5_step6_session(session_dir)
%   run_nm27_step5_step6_session(session_dir,contacts_file)
% contacts_file: native_contacts_DRAFT.tsv (default) from this session.
%
% Step 5: SPM12 nonlinear normalization of the session's ACPC MRI to MNI152,
%   applied to the contacts (ft_electroderealign, method 'mni', as in
%   step5_mni_normalize.m).
% Step 6: per-contact labels. Native: FreeSurfer aparc/wmparc/aseg through
%   thickness_pipeline_v2, which first checks voxel by voxel that the session
%   MRI is T1.mgz. MNI: AAL atlas at the normalized position.
% The session's AC-PC landmarks are the starting alignment for step 5, so the
% AC-PC distance is reported; MNI results are not usable if it is outside
% about 23-28 mm. Native labels do not depend on the landmarks.
% Reads only this session's MRI and contacts. Writes
% session_dir/STEP5_6_UNVERIFIED_<timestamp>/ (never overwritten).

if nargin<2||isempty(contacts_file),contacts_file=fullfile(session_dir,'native_contacts_DRAFT.tsv');end
code_dir=fileparts(mfilename('fullpath'));addpath(code_dir);addpath(fileparts(code_dir));
c=nm27_config();addpath(c.fieldtrip_path);ft_defaults;
addpath('/projects/p32942/eov6630_fs_subjects/thickness_pipeline_v2');
out_dir=fullfile(session_dir,['STEP5_6_UNVERIFIED_' datestr(now,'yyyymmddTHHMMSS')]);
assert(exist(out_dir,'dir')~=7,'Output exists.');mkdir(out_dir);
copyfile([mfilename('fullpath') '.m'],out_dir);copyfile(contacts_file,out_dir);
diary(fullfile(out_dir,'log.txt'));
fprintf('STEP56 start %s\nsession: %s\ncontacts: %s\n',out_dir,session_dir,contacts_file);

%% Contacts (ACPC frame of this session)
T=readtable(contacts_file,'FileType','text','Delimiter','\t');
assert(all(ismember({'label','x_acpc_mm','y_acpc_mm','z_acpc_mm'},T.Properties.VariableNames)),'Unexpected contact table.');
n=height(T);P=[T.x_acpc_mm T.y_acpc_mm T.z_acpc_mm];assert(all(isfinite(P(:))));
elec=struct('label',{T.label},'elecpos',P,'chanpos',P,'tra',eye(n),'unit','mm','coordsys','acpc');
fprintf('STEP56 %d contacts\n',n);

%% Session MRI and its AC-PC landmarks
S=load(fullfile(session_dir,[c.subjID '_fsmri_acpc.mat']),'fsmri_acpc');mri=S.fsmri_acpc;clear S
assert(strcmp(mri.coordsys,'acpc')&&strcmp(mri.unit,'mm'),'Session MRI is not ACPC mm.');
acpc_mm=NaN;
try
    f=mri.cfg.fiducial;acpc_mm=norm(ft_warp_apply(mri.transform,f.ac(:)')-ft_warp_apply(mri.transform,f.pc(:)'));
catch err
    fprintf('STEP56 AC/PC fiducials not stored with the session MRI (%s)\n',err.message);
end
landmarks_ok=acpc_mm>=20&&acpc_mm<=32;   % typical adult ~23-28 mm; 20-32 accepted as plausible
if landmarks_ok,verdict='landmarks plausible';else,verdict='MNI NOT TRUSTWORTHY';end
fprintf('STEP56 AC-PC distance %.1f mm (typical ~23-28, plausible 20-32): %s\n',acpc_mm,verdict);

%% Step 5: MNI normalization
ft_hastoolbox('spm12',1);
cfg=[];cfg.elec=elec;cfg.method='mni';cfg.spmversion='spm12';cfg.spmmethod='new';cfg.mri=mri;cfg.nonlinear='yes';
elec_mni=ft_electroderealign(cfg);
elec_mni.localization_status='SANITY_CHECK_UNVERIFIED';
assert(isequal(elec_mni.label(:),elec.label(:)),'MNI labels/order changed.');
M=elec_mni.elecpos;

%% Step 6: native labels (verified chain) and AAL in MNI
cfgt=thk_config();cfgt.session_dir=session_dir;St=thk_load_subject(cfgt);
Q=(St.scanner2tkr*St.acpc2scanner*[P ones(n,1)]')';N=thk_classify(St,Q(:,1:3));
aal=ft_read_atlas(fullfile(c.fieldtrip_path,'template','atlas','aal','ROI_MNI_V4.nii'));
aal_label=repmat({'no label'},n,1);aal_dist=nan(n,1);
[gi,gj,gk]=ndgrid(-3:3);off=[gi(:) gj(:) gk(:)];
for k=1:n
    v=round(aal.transform\[M(k,:) 1]');v=v(1:3)';
    cand=v+off;cand=cand(all(cand>=1&cand<=aal.dim,2),:);
    t=aal.tissue(sub2ind(aal.dim,cand(:,1),cand(:,2),cand(:,3)));
    X=(aal.transform*[cand ones(size(cand,1),1)]')';d=sqrt(sum((X(:,1:3)-M(k,:)).^2,2));
    d(t==0)=Inf;[dm,j]=min(d);
    if isfinite(dm),aal_label{k}=aal.tissuelabel{t(j)};aal_dist(k)=dm;end
end
R=table(T.label,P(:,1),P(:,2),P(:,3),M(:,1),M(:,2),M(:,3),N.tissue_class,N.tissue_label,aal_label,aal_dist, ...
    'VariableNames',{'label','x_acpc','y_acpc','z_acpc','x_mni','y_mni','z_mni','native_class','native_label', ...
    'aal_label','aal_dist_mm'});
R.status=repmat({'UNVERIFIED'},n,1);
disp(R(:,{'label','x_mni','y_mni','z_mni','native_label','aal_label','aal_dist_mm'}));
writetable(R,fullfile(out_dir,'contact_labels_native_and_MNI_UNVERIFIED.csv'));

% Agreement checks between native anatomy and MNI placement
left_native=contains(R.native_label,{'lh','Left'});
temporal_aal=contains(R.aal_label,{'Temporal','Hippocampus','Amygdala','Insula','Fusiform','ParaHippocampal','Heschl'});
fprintf('STEP56 CHECK native left hemisphere: %d/%d; MNI x<0: %d/%d; AAL label temporal/mesial-temporal/insula: %d/%d; AAL label ends _L: %d/%d\n', ...
    nnz(left_native),n,nnz(M(:,1)<0),n,nnz(temporal_aal),n,nnz(endsWith(R.aal_label,'_L')),n);

elec_acpc=elec;status='UNVERIFIED: labels/numbering await the implant sheet; MNI depends on session AC-PC landmarks';
save(fullfile(out_dir,'NM27_elec_mni_UNVERIFIED.mat'),'elec_mni','elec_acpc','acpc_mm','landmarks_ok','status','-v7.3');

%% Figures: MNI positions on the template, and three projections
tmpl=ft_read_mri(fullfile(c.fieldtrip_path,'template','anatomy','single_subj_T1.nii'));
fig=figure('Color','w','Position',[50 50 900 800],'Visible','off');
ft_plot_ortho(tmpl.anatomy,'transform',tmpl.transform,'location',mean(M,1),'style','intersect');
ft_plot_sens(elec_mni,'elecshape','sphere','elecsize',2);view(-110,20);
title(sprintf('NM27 contacts in MNI (UNVERIFIED). AC-PC %.1f mm',acpc_mm));
print(fig,fullfile(out_dir,'NM27_MNI_on_template.png'),'-dpng','-r120');savefig(fig,fullfile(out_dir,'NM27_MNI_on_template.fig'));close(fig);
fig=figure('Color','w','Position',[50 50 1400 450],'Visible','off');
pr={[1 2],'x (L-R)','y (P-A)';[2 3],'y (P-A)','z (I-S)';[1 3],'x (L-R)','z (I-S)'};
tok=regexp(T.label,'^(?:POL|EEG) ([A-Za-z]+)','tokens','once');sh=cellfun(@(t) t{1},tok,'uni',0);[us,~,g]=unique(sh,'stable');col=lines(numel(us));
for q=1:3
    ax=subplot(1,3,q);hold(ax,'on');
    for s=1:numel(us),plot(ax,M(g==s,pr{q,1}(1)),M(g==s,pr{q,1}(2)),'o-','Color',col(s,:),'MarkerFaceColor',col(s,:));end
    axis(ax,'equal');grid(ax,'on');xlabel(ax,pr{q,2});ylabel(ax,pr{q,3});
    if q==1,xlim(ax,[-75 75]);ylim(ax,[-110 75]);elseif q==2,xlim(ax,[-110 75]);ylim(ax,[-60 85]);else,xlim(ax,[-75 75]);ylim(ax,[-60 85]);end
end
legend(ax,us,'Location','eastoutside');sgtitle(fig,'NM27 contacts, MNI mm (UNVERIFIED)');
print(fig,fullfile(out_dir,'NM27_MNI_projections.png'),'-dpng','-r120');close(fig);
fprintf('STEP56_COMPLETE %s\n',out_dir);
diary off
end
