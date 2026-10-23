function prepare_fieldtrip_verify(subj,outdir,ft_path)
% Put a YAEL localization into FieldTrip for visual checking (no ACPC step, nothing clicked).
%   prepare_fieldtrip_verify('NM29','/projects/p32942/rave/rave_data/data_dir/YAEL/NM29/fieldtrip','/projects/p32942/fieldtrip')
% Reads from the lab RAVE folders on Quest:
%   raw_dir/<subj>/rave-imaging/coregistration/MRI_reference.nii.gz YAEL's copy of the T1 given to recon-all (scanner RAS)
%   raw_dir/<subj>/rave-imaging/coregistration/CT_RAW.nii.gz       post-implant CT
%   raw_dir/<subj>/rave-imaging/coregistration/CT_IJK_to_MR_RAS.txt YAEL's CT voxel (0-based) -> T1 scanner RAS
%   data_dir/YAEL/<subj>/rave/meta/electrodes.csv                  YAEL contacts (T1R/T1A/T1S = scanner RAS)
% Writes <outdir>/<subj>_fieldtrip_verify.mat (mri, ct, elec in scanner RAS, mm), a CT metal check,
% and <subj>_fieldtrip_left.png (contacts on the left pial surface). Open with open_fieldtrip_verify.
addpath(ft_path);ft_defaults;
rave='/projects/p32942/rave/rave_data';
raw=fullfile(rave,'raw_dir',subj);
if exist(outdir,'dir')~=7,mkdir(outdir);end

mri=ft_read_mri(fullfile(raw,'rave-imaging','coregistration','MRI_reference.nii.gz'));
mri.coordsys='scanras';mri=ft_convert_units(mri,'mm');
ct=ft_read_mri(fullfile(raw,'rave-imaging','coregistration','CT_RAW.nii.gz'));
A=load(fullfile(raw,'rave-imaging','coregistration','CT_IJK_to_MR_RAS.txt'));
ct.transform=A*[eye(3) -ones(3,1);0 0 0 1];          % FieldTrip voxels are 1-based
ct.coordsys='scanras';ct.unit='mm';

T=readtable(fullfile(rave,'data_dir','YAEL',subj,'rave','meta','electrodes.csv'));
T=sortrows(T,'Electrode');
elec=struct('label',{T.Label},'elecpos',[T.T1R T.T1A T.T1S],'unit','mm','coordsys','scanras');
elec.chanpos=elec.elecpos;elec.tra=eye(numel(elec.label));
fprintf('%s: %d contacts, %d shafts\n',subj,numel(elec.label),numel(unique(T.LabelPrefix)));

% Each contact should sit on CT metal (max within a 3x3x3-voxel block)
v=round(ct.transform\[elec.elecpos ones(numel(elec.label),1)]');v=v(1:3,:)';
peak=nan(numel(elec.label),1);
for n=1:numel(elec.label)
    lo=max(v(n,:)-1,1);hi=min(v(n,:)+1,ct.dim);
    b=ct.anatomy(lo(1):hi(1),lo(2):hi(2),lo(3):hi(3));peak(n)=max(double(b(:)));
end
off=peak<2000;
fprintf('CT check: %d/%d contacts have metal (> 2000 HU) within ~1 voxel.\n',nnz(~off),numel(off));
if any(off),fprintf('  Not on metal: %s\n',strjoin(elec.label(off)',', '));end

save(fullfile(outdir,[subj '_fieldtrip_verify.mat']),'mri','ct','elec','-v7.3');
fprintf('saved %s\n',fullfile(outdir,[subj '_fieldtrip_verify.mat']));

% 3D check figure: FreeSurfer surfaces are in tkrRAS, so use YAEL's Coord_x/y/z for the plot
surf=fullfile(raw,'rave-imaging','fs','surf','lh.pial');
if exist(surf,'file')~=2,surf=[surf '.T1'];end      % lh.pial is a symlink to lh.pial.T1; copies via the lab share lose it
pial=ft_read_headshape(surf);pial.unit='mm';
shafts=unique(T.LabelPrefix,'stable');
cols=[136 34 85;221 204 119;17 119 51;51 34 136;0 114 178;213 94 0;68 170 153;86 180 233;230 159 0;204 102 119;170 68 153;153 153 51;102 17 0;102 153 204]/255;
f=figure('Visible','off','Color','w','Position',[0 0 1400 900]);
ft_plot_mesh(pial,'facecolor',[0.82 0.82 0.82],'facealpha',0.25,'edgecolor','none');hold on
for s=1:numel(shafts)
    k=strcmp(T.LabelPrefix,shafts{s});
    e=struct('label',{T.Label(k)},'elecpos',[T.Coord_x(k) T.Coord_y(k) T.Coord_z(k)],'unit','mm');
    ft_plot_sens(e,'elecshape','sphere','elecsize',2,'facecolor',cols(mod(s-1,size(cols,1))+1,:));
    [~,deep]=min(T.ContactOrder(k));p=e.elecpos(deep,:);
    text(p(1)-8,p(2),p(3)+4,shafts{s},'FontWeight','bold','FontSize',13,'Color',cols(mod(s-1,size(cols,1))+1,:)*0.8);
end
view([-90 0]);camlight;lighting gouraud;material dull;axis off;axis vis3d
title(sprintf('%s: %d contacts on the left pial surface (FieldTrip)',subj,numel(elec.label)));
print(f,fullfile(outdir,[subj '_fieldtrip_left.png']),'-dpng','-r150');
fprintf('saved %s\n',fullfile(outdir,[subj '_fieldtrip_left.png']));
end
