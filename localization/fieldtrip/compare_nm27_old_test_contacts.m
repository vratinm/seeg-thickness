function compare_nm27_old_test_contacts(candidate_file)
% Informational only: run AFTER independent candidates have been exported.
S=load(candidate_file,'shafts','elec_candidates');folder=fileparts(candidate_file);
here=fileparts(mfilename('fullpath'));addpath(fileparts(here));
c=nm27_config();C=load(fullfile(c.outdir,'NM27_elec_acpc_fr.mat'),'elec_acpc_fr');
old=C.elec_acpc_fr;assert(strcmp(old.coordsys,'acpc')&&strcmp(old.unit,'mm'));
D=sqrt(max(0,sum(old.elecpos.^2,2)+sum(S.elec_candidates.elecpos.^2,2)'-2*old.elecpos*S.elec_candidates.elecpos'));
[distance,idx]=min(D,[],2);
T=table(old.label,S.elec_candidates.label(idx),distance, ...
    'VariableNames',{'old_test_label','nearest_candidate_placeholder','distance_mm'});
writetable(T,fullfile(folder,'old_test_positions_INFORMATION_ONLY.csv'));disp(T);
oldD=sqrt(max(0,sum(old.elecpos.^2,2)+sum(old.elecpos.^2,2)'-2*old.elecpos*old.elecpos'));
[a,b]=find(triu(oldD<.001,1));
fprintf('OLD_POINTS=%d OLD_UNIQUE_POSITIONS=%d WITHIN_1MM=%d WITHIN_2MM=%d\n', ...
    numel(old.label),size(unique(old.elecpos,'rows'),1),sum(distance<=1),sum(distance<=2));
for j=1:numel(a),fprintf('OLD_DUPLICATE=%s / %s\n',old.label{a(j)},old.label{b(j)});end
fprintf('This comparison did not contribute to detection, threshold choice, or candidate acceptance.\n');
end
