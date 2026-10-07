% Fresh normalization of the current practice session. No EDF is read.
addpath(fileparts(mfilename('fullpath')));
addpath(fileparts(fileparts(mfilename('fullpath'))));
c=nm27_config();addpath(c.fieldtrip_path);ft_defaults;ft_hastoolbox('spm12',1);
session_dir=fullfile(c.outdir,'placement_sessions','NM27_20260930T121609_d2f7a314');
test_dir=fullfile(session_dir,'SANITY_CHECK_UNVERIFIED_20260930T174723_f51325ba');
demo_dir=fullfile(test_dir,'MNI_SIMULATED_DEMO');
assert(exist(demo_dir,'dir')~=7,'Demo directory already exists; use the saved results or choose a new output folder.');
mkdir(demo_dir);mkdir(fullfile(demo_dir,'intermediates'));
E=load(fullfile(test_dir,'NM27_elec_acpc_fr.mat'));
S=load(E.provenance.mri_file,'fsmri_acpc');
assert(strcmp(E.provenance.status,'SANITY_CHECK_UNVERIFIED'));
assert(isequaln(S.fsmri_acpc.transform,E.provenance.context.mri_transform));
cfg=[];cfg.spmversion='spm12';cfg.spmmethod='new';cfg.nonlinear='yes';
cfg.parameter='anatomy';cfg.keepinside='no';cfg.keepintermediate='yes';
cfg.intermediatename=fullfile(demo_dir,'intermediates','NM27');
mri_mni=ft_volumenormalise(cfg,S.fsmri_acpc);
assert(any(strcmp(mri_mni.coordsys,{'spm','mni'})));
mri_mni.coordsys='mni';mri_mni.unit='mm';
elec_mni=E.elec_acpc_fr;
elec_mni.elecpos=ft_warp_apply(mri_mni.params, ...
    ft_warp_apply(mri_mni.initial,elec_mni.elecpos,'homogeneous'),'individual2sn');
elec_mni.chanpos=elec_mni.elecpos;elec_mni.coordsys='mni';elec_mni.unit='mm';
assert(all(isfinite(elec_mni.elecpos(:))),'Nonfinite normalized positions.');
vox=ft_warp_apply(inv(mri_mni.transform),elec_mni.elecpos);
assert(all(all(vox>=1 & vox<=repmat(mri_mni.dim(:)',size(vox,1),1))),'Contact outside normalized image bounds.');
assert(numel(elec_mni.label)==4,'This demonstration expects the four-contact practice export.');
% Arbitrary display-test values, matched to the explicitly saved label order.
simulated_values=[-.8;-.25;.35;.9];
provenance=E.provenance;provenance.status='SIMULATED_VALUES_UNVERIFIED_POSITIONS';
provenance.metric='Arbitrary simulated value';provenance.units='a.u.';
provenance.edf_used=false;provenance.display_radius_mm=6;
provenance.source_export=fullfile(test_dir,'NM27_elec_acpc_fr.mat');
normalization=struct('params',mri_mni.params,'initial',mri_mni.initial, ...
    'source_mri',E.provenance.mri_file,'spmmethod','new','spmversion','spm12');
save(fullfile(demo_dir,'NM27_MRI_MNI.mat'),'mri_mni','provenance','-v7.3');
save(fullfile(demo_dir,'NM27_MNI_SIMULATED.mat'),'elec_mni','simulated_values','normalization','provenance','-v7.3');
w=[];w.filename=fullfile(demo_dir,'NM27_MRI_MNI');w.filetype='nifti';w.parameter='anatomy';w.datatype='float';
ft_volumewrite(w,mri_mni);
check=ft_read_mri(fullfile(demo_dir,'NM27_MRI_MNI.nii'));
assert(isequal(check.dim,mri_mni.dim));
assert(max(abs(check.transform(:)-mri_mni.transform(:)))<1e-4);
assert(max(abs(double(check.anatomy(:))-double(mri_mni.anatomy(:))))<1e-3);
fid=fopen(fullfile(demo_dir,'README_SIMULATED.txt'),'w');assert(fid>=0);
fprintf(fid,['SIMULATED VALUES; UNVERIFIED CONTACT POSITIONS AND LABELS. No EDF read.\n' ...
    'Values [-0.8 -0.25 0.35 0.9] are arbitrary units, assigned in saved label order.\n' ...
    'Cloud radius 6 mm is a display choice, not activation extent.\n' ...
    'A fresh SPM12 nonlinear normalization was fitted to this session MRI.\n' ...
    'Successful export and finite coordinates do not validate registration or localization.\n']);
fclose(fid);
fprintf('MNI_SIMULATED_NORMALIZATION_COMPLETE: %s\n',demo_dir);
