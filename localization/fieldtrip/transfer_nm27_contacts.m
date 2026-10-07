function out_tsv=transfer_nm27_contacts(src_session,dst_session,src_tsv)
% Move placed contacts from one placement session's ACPC frame to another's,
% e.g. after redoing the AC/PC landmarks. Exact rigid transform through scanner
% space; no re-clicking. Both sessions must hold the same FreeSurfer T1 (checked
% voxel for voxel). Contacts stay at the same physical position.
%   out_tsv=transfer_nm27_contacts(src_session,dst_session)
%   out_tsv=transfer_nm27_contacts(src_session,dst_session,src_tsv)
% src_tsv defaults to src_session/native_contacts_DRAFT.tsv. Writes, in
% dst_session: native_contacts_TRANSFERRED_<timestamp>_UNVERIFIED.tsv and a
% matching _provenance.txt. Also reports the destination session's CT
% intensity at each moved contact: if its CT registration agrees with the
% source session's, every contact still lands on metal.

if nargin<3||isempty(src_tsv),src_tsv=fullfile(src_session,'native_contacts_DRAFT.tsv');end
code_dir=fileparts(mfilename('fullpath'));addpath(code_dir);addpath(fileparts(code_dir));
c=nm27_config();
A=load(fullfile(src_session,[c.subjID '_fsmri_acpc.mat']),'fsmri_acpc');A=A.fsmri_acpc;
B=load(fullfile(dst_session,[c.subjID '_fsmri_acpc.mat']),'fsmri_acpc');B=B.fsmri_acpc;
assert(strcmp(A.coordsys,'acpc')&&strcmp(B.coordsys,'acpc'),'Both session MRIs must be ACPC.');
assert(isequal(size(A.anatomy),size(B.anatomy))&&isequal(A.anatomy,B.anatomy)&&max(abs(A.transformorig(:)-B.transformorig(:)))<1e-6, ...
    'The two sessions do not hold the same T1 voxel grid; refusing to transfer.');
dst_from_src=(B.transform/B.transformorig)*(A.transformorig/A.transform);   % src ACPC -> scanner -> dst ACPC

T=readtable(src_tsv,'FileType','text','Delimiter','\t');
assert(all(ismember({'label','x_acpc_mm','y_acpc_mm','z_acpc_mm'},T.Properties.VariableNames)),'Unexpected contact table.');
P=[T.x_acpc_mm T.y_acpc_mm T.z_acpc_mm];
Q=(dst_from_src*[P ones(size(P,1),1)]')';Q=Q(:,1:3);
R=(inv(dst_from_src)*[Q ones(size(Q,1),1)]')';
assert(max(sqrt(sum((R(:,1:3)-P).^2,2)))<1e-9,'Round trip failed.');
% Distances between contacts must be unchanged (rigid)
dP=pdist2(P,P);dQ=pdist2(Q,Q);assert(max(abs(dP(:)-dQ(:)))<1e-9,'Transfer is not rigid.');

% Destination CT at the moved contacts
C=load(fullfile(dst_session,[c.subjID '_ct_acpc_f.mat']),'ct_acpc_f');ct=C.ct_acpc_f;clear C
v=round(ct.transform\[Q ones(size(Q,1),1)]');v=v(1:3,:)';
in=all(v>=1&v<=size(ct.anatomy),2);val=nan(size(Q,1),1);
val(in)=ct.anatomy(sub2ind(size(ct.anatomy),v(in,1),v(in,2),v(in,3)));
mx=nan(size(Q,1),1);[gi,gj,gk]=ndgrid(-2:2,-2:2,-1:1);
for k=find(in)'
    w=v(k,:)+[gi(:) gj(:) gk(:)];w=w(all(w>=1&w<=size(ct.anatomy),2),:);
    mx(k)=max(ct.anatomy(sub2ind(size(ct.anatomy),w(:,1),w(:,2),w(:,3))));
end
fprintf('TRANSFER %d contacts %s -> %s\n',size(P,1),src_session,dst_session);
fprintf('TRANSFER destination CT at contacts: median %.0f, min %.0f; max within ~1 mm: min %.0f (metal threshold 3200); %d/%d contacts on metal\n', ...
    median(val,'omitnan'),min(val),min(mx),nnz(mx>3200),numel(mx));

out_tsv=fullfile(dst_session,['native_contacts_TRANSFERRED_' datestr(now,'yyyymmddTHHMMSS') '_UNVERIFIED.tsv']);
assert(exist(out_tsv,'file')~=2,'Output exists.');
O=table(T.label,Q(:,1),Q(:,2),Q(:,3),'VariableNames',{'label','x_acpc_mm','y_acpc_mm','z_acpc_mm'});
writetable(O,out_tsv,'FileType','text','Delimiter','\t');
fid=fopen(strrep(out_tsv,'.tsv','_provenance.txt'),'w');
fprintf(fid,'Transferred by transfer_nm27_contacts.m on %s\nsource session: %s\nsource table: %s\ndestination session: %s\n', ...
    datestr(now,31),src_session,src_tsv,dst_session);
fprintf(fid,'dst_from_src (ACPC mm -> ACPC mm):\n%s\n',mat2str(dst_from_src,8));
fprintf(fid,'Destination CT within ~1 mm of each contact > 3200: %d/%d\nStatus: UNVERIFIED (shaft names and numbering await the implant sheet)\n',nnz(mx>3200),numel(mx));
fclose(fid);
fprintf('TRANSFER wrote %s\n',out_tsv);
end
