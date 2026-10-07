% run_thk_local.m: cortical thickness at NM27 contacts, YAEL contacts as primary.
% UNVERIFIED (shaft names pending the implant sheet). Run from this folder:
%   /Applications/MATLAB_R2025b.app/bin/matlab -batch run_thk_local
% Steps
%   1. Reproducibility: FieldTrip contacts (sanity check, scanner RAS) through this local
%      copy, compared with the Quest run of 2026-09-30 (reference_quest/). Must match.
%   2. Primary: YAEL contacts (tkrRAS) -> all four methods, tissue class, eligibility.
%   3. Agreement: YAEL vs FieldTrip per contact (FieldTrip S/L were numbered from the
%      outer end, so FT Sk <-> YAEL S(13-k), FT Lk <-> YAEL L(13-k)).
% Writes outputs/thickness_YAEL_<timestamp>/ (never overwritten).
here = fileparts(mfilename('fullpath'));addpath(here);
base = fileparts(here);cov = fullfile(fileparts(base), 'coverage', 'inputs');
cfg = thk_config();
outdir = fullfile(cfg.out_root, ['thickness_YAEL_' datestr(now, 'yyyymmddTHHMMSS')]);
assert(exist(outdir, 'dir') ~= 7, 'Output exists');mkdir(outdir);
copyfile(fullfile(here, '*.m'), outdir);diary(fullfile(outdir, 'log.txt'));
fprintf('THK_LOCAL start %s\nFreeSurfer subject: %s\n', outdir, cfg.subj_dir);disp(cfg);
S = thk_load_subject(cfg);
fprintf('THK_LOAD ok (tkr vox2ras matches mri_info); mean midthickness edge %.2f / %.2f mm\n', S.surf(1).mean_edge_mm, S.surf(2).mean_edge_mm);

cols = {'m1_nearest_pial', 'm2_geodesic_disc', 'm3_gauss', 'm4_parcel', 'dist_mid_mm'};

%% 1. Reproducibility against Quest (FieldTrip contacts)
F = readtable(fullfile(cov, 'NM27_contacts_scannerRAS_UNVERIFIED.csv'));
TF = thk_contacts(S, F.contact, [F.x F.y F.z], 'scanner');
Q = readtable(fullfile(base, 'reference_quest', 'fieldtrip_contact_thickness_QUEST_20260930.csv'));
[ok, j] = ismember(TF.label, Q.label);assert(all(ok), 'FieldTrip labels missing from the Quest reference');
Q = Q(j, :);
% the Quest run used geodesic_scale = 1.06 already (v2 config); report the largest difference per method
for c = cols
    d = abs(TF.(c{1}) - Q.(c{1}));d = d(~isnan(d));
    fprintf('REPRO %-17s max |local - Quest| = %.2e (n=%d)\n', c{1}, max([d; 0]), numel(d));
end
fprintf('REPRO eligibility identical: %d/%d; tissue class identical: %d/%d\n', ...
    nnz(TF.eligible == Q.eligible), height(TF), nnz(strcmp(TF.tissue_class, Q.tissue_class)), height(TF));
writetable(TF, fullfile(outdir, 'fieldtrip_contact_thickness_LOCAL_sanitycheck.csv'));

%% 2. Primary: YAEL contacts
Y = readtable(fullfile(cov, 'NM27_contacts_YAEL_tkrRAS_UNVERIFIED.csv'));
TY = thk_contacts(S, Y.contact, [Y.x Y.y Y.z], 'tkr');
TY.status = repmat({'UNVERIFIED'}, height(TY), 1);
writetable(TY, fullfile(outdir, 'YAEL_contact_thickness_UNVERIFIED.csv'));
disp(TY(:, {'label', 'tissue_class', 'tissue_label', 'dist_mid_mm', 'dist_white_mm', 'm1_nearest_pial', ...
    'm2_geodesic_disc', 'm3_gauss', 'm4_parcel', 'parcel', 'eligible', 'exclusion_reason'}));
e = TY.eligible;
fprintf('YAEL eligible %d/%d; m2 range %.2f-%.2f mm (median %.2f)\n', nnz(e), height(TY), min(TY.m2_geodesic_disc(e)), max(TY.m2_geodesic_disc(e)), median(TY.m2_geodesic_disc(e)));
fprintf('YAEL method agreement over eligible (Pearson r): m1-m2 %.2f, m2-m3 %.2f, m2-m4 %.2f\n', ...
    corr(TY.m1_nearest_pial(e), TY.m2_geodesic_disc(e), 'rows', 'complete'), ...
    corr(TY.m2_geodesic_disc(e), TY.m3_gauss(e), 'rows', 'complete'), corr(TY.m2_geodesic_disc(e), TY.m4_parcel(e), 'rows', 'complete'));
[g, r] = findgroups(TY.exclusion_reason(~e));
fprintf('YAEL exclusions:\n');for k = 1:numel(r), fprintf('  %-45s %d\n', r{k}, nnz(g == k)); end

%% 3. YAEL vs FieldTrip, per contact
map = TF.label;yl = cell(size(map));
for k = 1:numel(map)
    t = regexp(map{k}, '^(?:POL|EEG) ([A-Z]+)(\d+)', 'tokens', 'once');n = str2double(t{2});
    if any(strcmp(t{1}, {'S', 'L'})), n = 13 - n; end
    yl{k} = sprintf('%s%d', t{1}, n);
end
[ok, j] = ismember(yl, TY.label);assert(all(ok));A = TY(j, :);
both = TF.eligible & A.eligible;
fprintf('AGREE eligibility same on %d/%d contacts (both eligible %d; FT only %d; YAEL only %d)\n', nnz(TF.eligible == A.eligible), height(A), ...
    nnz(both), nnz(TF.eligible & ~A.eligible), nnz(~TF.eligible & A.eligible));
for c = {'m1_nearest_pial', 'm2_geodesic_disc', 'm3_gauss', 'm4_parcel'}
    d = abs(TF.(c{1})(both) - A.(c{1})(both));
    fprintf('AGREE %-17s |YAEL - FT| median %.2f, 90th %.2f, max %.2f mm; r = %.2f\n', c{1}, median(d), prctile(d, 90), max(d), ...
        corr(TF.(c{1})(both), A.(c{1})(both)));
end
fprintf('AGREE same parcel where both eligible: %d/%d\n', nnz(strcmp(TF.parcel(both), A.parcel(both))), nnz(both));
P = table(TF.label, A.label, TF.eligible, A.eligible, TF.m2_geodesic_disc, A.m2_geodesic_disc, TF.parcel, A.parcel, ...
    'VariableNames', {'fieldtrip_label', 'yael_label', 'ft_eligible', 'yael_eligible', 'ft_m2', 'yael_m2', 'ft_parcel', 'yael_parcel'});
writetable(P, fullfile(outdir, 'YAEL_vs_FieldTrip_thickness.csv'));
fprintf('THK_LOCAL_COMPLETE %s\n', outdir);diary off
