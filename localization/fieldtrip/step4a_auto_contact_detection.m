function output_dir=step4a_auto_contact_detection(threshold)
% Independent CT-only contact candidates. Does not load old electrode files.
% Threshold is in stored CT intensity units, not assumed calibrated HU.
assert(nargin==1&&isscalar(threshold)&&isfinite(threshold)&&threshold>0, ...
    'Specify a reviewed threshold, e.g. step4a_auto_contact_detection(4000).');
here=fileparts(mfilename('fullpath'));addpath(here);addpath(fileparts(here));
c=nm27_config();addpath(c.fieldtrip_path);ft_defaults;
assert(license('test','image_toolbox')&&exist('bwconncomp','file')==2, ...
    'Image Processing Toolbox unavailable. Stop and arrange a documented connected-component fallback.');
source=fullfile(c.outdir,[c.subjID '_ct_acpc_f.mat']);
S=load(source,'ct_acpc_f');ct=S.ct_acpc_f;
assert(strcmp(ct.unit,'mm')&&strcmp(ct.coordsys,'acpc'),'Unexpected CT frame.');
assert(all(isfinite(ct.transform(:)))&&rcond(ct.transform)>1e-12,'Invalid CT transform.');
id=char(java.util.UUID.randomUUID());
output_dir=fullfile(c.outdir,['candidate_detection_' datestr(now,'yyyymmddTHHMMSS') '_' id(1:8)]);
assert(exist(output_dir,'dir')~=7);mkdir(output_dir);
params=struct('threshold',threshold,'connectivity',26,'minimum_voxels',2, ...
    'maximum_blob_volume_mm3',35,'maximum_blob_bbox_diagonal_mm',6, ...
    'minimum_contacts_per_row',5,'minimum_spacing_mm',3.2,'maximum_spacing_mm',4.8, ...
    'maximum_line_residual_mm',.85,'manual_estimate_spacing_mm',[3.6 4.3], ...
    'clinical_labels_assigned',false,'old_contacts_used_for_detection',false);
cc=bwconncomp(ct.anatomy>=threshold,26);ncomp=cc.NumObjects;
voxvol=abs(det(ct.transform(1:3,1:3)));
num_voxels=cellfun(@numel,cc.PixelIdxList)';volume_mm3=num_voxels*voxvol;
center_voxel=zeros(ncomp,3);positions=zeros(ncomp,3);bbox_diagonal_mm=zeros(ncomp,1);
peak_intensity=zeros(ncomp,1);reason=repmat({'eligible_unassigned'},ncomp,1);
for j=1:ncomp
    idx=cc.PixelIdxList{j};[a,b,d]=ind2sub(ct.dim,idx);vox=[a b d];
    world=vox*ct.transform(1:3,1:3)'+ct.transform(1:3,4)';
    center_voxel(j,:)=mean(vox,1);positions(j,:)=mean(world,1);
    bbox_diagonal_mm(j)=norm(max(world,[],1)-min(world,[],1));
    peak_intensity(j)=max(ct.anatomy(idx));
    if num_voxels(j)<2,reason{j}='fewer_than_2_voxels';
    elseif volume_mm3(j)>35,reason{j}='large_connected_metal_or_merged_contacts';
    elseif bbox_diagonal_mm(j)>6,reason{j}='elongated_component';end
end
eligible=find(strcmp(reason,'eligible_unassigned'));
[shafts,unassigned,hypotheses]=nm27_detect_shafts(positions(eligible,:));
labels={};xyz=zeros(0,3);component_ids=zeros(0,1);
for j=1:numel(shafts)
    idx=eligible(shafts(j).indices);shafts(j).component_ids=idx;
    shafts(j).center_voxel=center_voxel(idx,:);
    shafts(j).spacing_requires_review=shafts(j).spacing_in_user_range_fraction<1;
    reason(idx)=repmat({['candidate_' shafts(j).id]},numel(idx),1);
    for k=1:numel(idx),labels{end+1,1}=sprintf('%s_%02d',shafts(j).id,k);end %#ok<AGROW>
    xyz=[xyz;shafts(j).positions];component_ids=[component_ids;idx]; %#ok<AGROW>
end
reason(eligible(unassigned))={'no_accepted_five_contact_line'};
elec_candidates=struct('label',{labels},'elecpos',xyz,'chanpos',xyz, ...
    'tra',eye(numel(labels)),'unit','mm','coordsys','acpc');
source_info=dir(source);
provenance=struct('ct_source',source,'ct_source_bytes',source_info.bytes, ...
    'ct_source_modified',source_info.datenum,'ct_transform',ct.transform,'ct_dim',ct.dim, ...
    'created_at',datestr(now,30),'status','UNREVIEWED_CANDIDATES', ...
    'algorithm','26-connected metal components + deterministic line/spacing heuristic', ...
    'ordering','positive dominant ACPC axis, NOT clinical contact numbering', ...
    'registration_status','existing transform reused; registration review still required');
blob_table=table((1:ncomp)',num_voxels,volume_mm3,bbox_diagonal_mm,peak_intensity, ...
    positions(:,1),positions(:,2),positions(:,3),reason, ...
    'VariableNames',{'component_id','num_voxels','volume_mm3','bbox_diagonal_mm', ...
    'peak_intensity','x_acpc_mm','y_acpc_mm','z_acpc_mm','disposition'});
save(fullfile(output_dir,'NM27_candidate_contacts.mat'),'shafts','elec_candidates', ...
    'component_ids','blob_table','hypotheses','params','provenance','-v7');
writetable(blob_table,fullfile(output_dir,'all_components_and_rejections.csv'));
T=table(labels,component_ids,xyz(:,1),xyz(:,2),xyz(:,3), ...
    'VariableNames',{'placeholder_label','component_id','x_acpc_mm','y_acpc_mm','z_acpc_mm'});
writetable(T,fullfile(output_dir,'candidate_coordinates_UNREVIEWED.csv'));
shaft_id={shafts.id}';contacts=[shafts.n]';mean_spacing_mm=[shafts.mean_spacing_mm]';
min_spacing_mm=[shafts.min_spacing_mm]';max_spacing_mm=[shafts.max_spacing_mm]';
rms_line_residual_mm=[shafts.rms_residual_mm]';max_line_residual_mm=[shafts.max_residual_mm]';
fraction_spacing_in_manual_range=[shafts.spacing_in_user_range_fraction]';
conflicting_hypotheses=[shafts.conflicting_hypotheses]';
summary=table(shaft_id,contacts,mean_spacing_mm,min_spacing_mm,max_spacing_mm, ...
    rms_line_residual_mm,max_line_residual_mm,fraction_spacing_in_manual_range,conflicting_hypotheses);
writetable(summary,fullfile(output_dir,'shaft_summary.csv'));disp(summary);
fprintf('OUTPUT_DIR=%s\nTHRESHOLD=%g SHAFTS=%d CANDIDATES=%d ELIGIBLE_UNASSIGNED=%d\n', ...
    output_dir,threshold,numel(shafts),numel(labels),numel(unassigned));
fprintf('All positions are observed component centroids, not line-snapped or gap-filled estimates.\n');
fprintf('No old electrode file loaded. Clinical shaft labels/direction and completeness remain unverified.\n');
end
