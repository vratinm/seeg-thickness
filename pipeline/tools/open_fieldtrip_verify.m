function open_fieldtrip_verify(subj)
% Open a subject's YAEL contacts in FieldTrip's electrode GUI on the CT and T1 (prepared by prepare_fieldtrip_verify).
%   open_fieldtrip_verify('NM29')   (after prepare_fieldtrip_verify wrote <data_dir>/YAEL/NM29/fieldtrip/)
% For checking only: changes made here are not written back to YAEL or RAVE.
addpath('/projects/p32942/fieldtrip');ft_defaults;
d=fullfile('/projects/p32942/rave/rave_data/data_dir/YAEL',subj,'fieldtrip');
S=load(fullfile(d,[subj '_fieldtrip_verify.mat']));
fprintf('%s: %d YAEL contacts loaded on CT (first volume) and T1 (second volume).\n',subj,numel(S.elec.label));
cfg=[];cfg.elec=S.elec;
ft_electrodeplacement(cfg,S.ct,S.mri);
end
