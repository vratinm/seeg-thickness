function T = thk_contacts(S, labels, P, space)
% Full contact table: tissue class, all sampling methods, eligibility.
% P is N x 3 in the named space: 'acpc' (placement session), 'scanner', or 'tkr'.

switch space
    case 'acpc',    P_tkr = apply(S.scanner2tkr * S.acpc2scanner, P);
    case 'scanner', P_tkr = apply(S.scanner2tkr, P);
    case 'tkr',     P_tkr = P;
    otherwise, error('Unknown space %s', space);
end
C = thk_classify(S, P_tkr);
M = thk_sample(S, P_tkr);
% Eligibility is decided by distance; tissue class only excludes non-cortical
% structures (see thk_config). Reasons are assigned in priority order.
cfg = S.cfg;
excl = ismember(C.tissue_class, cfg.excluded_classes) & ~C.hipp_amyg;
far = M.dist_mid_mm > cfg.max_dist_mm;
deep_wm = strcmp(C.tissue_class, 'white_matter') & M.dist_white_mm > cfg.max_white_dist_mm;
medial = strcmp(M.parcel, 'medial_wall');
eligible = ~C.hipp_amyg & ~excl & ~far & ~deep_wm & ~medial;
reason = repmat({''}, numel(labels), 1);
reason(medial) = {'anchor on medial wall'};
reason(deep_wm) = {sprintf('white matter >%g mm from white surface', cfg.max_white_dist_mm)};
reason(far) = {sprintf('>%g mm from midthickness', cfg.max_dist_mm)};
reason(excl) = strcat('class:', C.tissue_class(excl));
reason(C.hipp_amyg) = {'hippocampus/amygdala'};
T = [table(labels(:), P_tkr(:, 1), P_tkr(:, 2), P_tkr(:, 3), 'VariableNames', {'label', 'x_tkr', 'y_tkr', 'z_tkr'}), ...
    C, M, table(eligible, reason, 'VariableNames', {'eligible', 'exclusion_reason'})];
end

function Q = apply(A, P)
Q = (A * [P ones(size(P, 1), 1)]')';Q = Q(:, 1:3);
end
