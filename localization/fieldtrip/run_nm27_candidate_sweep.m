function out=run_nm27_candidate_sweep(thresholds)
% Independent threshold sweep over existing fused CT; no contacts as input.
if nargin<1,thresholds=[2800 3200 3600 4000 4400];end
assert(isnumeric(thresholds)&&isvector(thresholds)&&all(isfinite(thresholds)) ...
    &&all(thresholds>0),'Thresholds must be positive stored CT intensity values.');
here=fileparts(mfilename('fullpath'));addpath(here);
output_dirs=cell(numel(thresholds),1);counts=zeros(numel(thresholds),1);nshaft=counts;
for k=1:numel(thresholds)
    output_dirs{k}=step4a_auto_contact_detection(thresholds(k));
    render_nm27_candidates(fullfile(output_dirs{k},'NM27_candidate_contacts.mat'));
    S=load(fullfile(output_dirs{k},'NM27_candidate_contacts.mat'),'shafts','elec_candidates','blob_table');
    counts(k)=numel(S.elec_candidates.label);nshaft(k)=numel(S.shafts);
end
threshold=thresholds(:);
summary=table(threshold,nshaft,counts,output_dirs, ...
    'VariableNames',{'threshold','candidate_rows','candidate_contacts','output_dir'});
disp(summary);
out=fullfile(fileparts(output_dirs{1}),'threshold_sweep_summary.mat');
save(out,'summary','thresholds','-v7');
writetable(summary,fullfile(fileparts(output_dirs{1}),'threshold_sweep_summary.csv'));
fprintf('Threshold sweep results: %s\n',fileparts(output_dirs{1}));
end
