function review_dir=review_nm27_candidates(candidate_file,shaft_ids,review_dir)
% Open independent candidate shafts in FieldTrip; save a separate draft.
% Candidate order/labels are geometric placeholders, not clinical identities.
% Supply the same review_dir as third argument to resume those edited points.
here=fileparts(mfilename('fullpath'));addpath(here);addpath(fileparts(here));
c=nm27_config();addpath(c.fieldtrip_path);ft_defaults;
if nargin<1||isempty(candidate_file)
    [file,folder]=uigetfile('*.mat','Choose NM27_candidate_contacts.mat',c.outdir);
    if isequal(file,0),review_dir='';return;end
    candidate_file=fullfile(folder,file);
end
S=load(candidate_file,'shafts','elec_candidates','provenance');
assert(strcmp(S.provenance.status,'UNREVIEWED_CANDIDATES'),'Unexpected candidate file.');
if nargin<2||isempty(shaft_ids)
    choices=arrayfun(@(s)sprintf('%s: %d candidates, mean spacing %.3f mm',s.id,s.n,s.mean_spacing_mm),S.shafts,'UniformOutput',false);
    [selected,ok]=listdlg('ListString',choices,'SelectionMode','multiple', ...
        'ListSize',[500 400],'PromptString','Choose candidate rows to inspect. Labels are placeholders.');
    if ~ok,review_dir='';return;end
    shaft_ids={S.shafts(selected).id};
end
if ischar(shaft_ids),shaft_ids={shaft_ids};end
assert(~isempty(shaft_ids)&&all(ismember(shaft_ids,{S.shafts.id})),'Unknown candidate row ID.');
take=false(numel(S.elec_candidates.label),1);
for k=1:numel(shaft_ids),take=take|startsWith(S.elec_candidates.label,[shaft_ids{k} '_']);end
seed=S.elec_candidates;seed.label=seed.label(take);seed.elecpos=seed.elecpos(take,:);
seed.chanpos=seed.elecpos;seed.tra=eye(numel(seed.label));
C=load(S.provenance.ct_source,'ct_acpc_f');ct=C.ct_acpc_f;
M=load(fullfile(c.outdir,[c.subjID '_fsmri_acpc.mat']),'fsmri_acpc');mri=M.fsmri_acpc;
assert(isequal(ct.transform,S.provenance.ct_transform)&&isequal(ct.dim,S.provenance.ct_dim),'Source CT geometry changed.');
source_info=dir(S.provenance.ct_source);
assert(source_info.bytes==S.provenance.ct_source_bytes&&source_info.datenum==S.provenance.ct_source_modified,'Source CT file changed.');
assert(strcmp(mri.coordsys,'acpc')&&strcmp(mri.unit,'mm'),'Unexpected MRI frame.');
context=struct('session_id',candidate_file,'labels',{seed.label}, ...
    'mri_transform',mri.transform,'mri_dim',mri.dim,'ct_transform',ct.transform, ...
    'ct_dim',ct.dim,'coordsys','acpc','unit','mm');
if nargin<3||isempty(review_dir)
    id=char(java.util.UUID.randomUUID());
    review_dir=fullfile(fileparts(candidate_file),['review_' datestr(now,'yyyymmddTHHMMSS') '_' id(1:8)]);
    mkdir(review_dir);
    nm27_localization_checkpoint('save',review_dir,context,seed,'initial_automated_candidates');
end
previous=nm27_localization_checkpoint('load',review_dir,context);
assert(~isempty(previous),'No review checkpoint. Start a new review instead of seeding an old folder.');
assert(isempty(findall(groot,'Type','figure','Name','ft_electrodeplacement')),'Close the existing placement GUI first.');
h=figure('Visible','off');last_saved=previous;warned=false;
t=timer('ExecutionMode','fixedSpacing','Period',15,'StartDelay',5,'BusyMode','drop','TimerFcn',@autosave);
cleanup=onCleanup(@()stop_own_timer(t)); %#ok<NASGU>
cfg=[];cfg.method='volume';cfg.figure=h;cfg.channel=seed.label;cfg.elec=previous;
cfg.magtype='peakweighted';cfg.magradius=1;
fprintf('UNREVIEWED CANDIDATES. Check CT centers, missing contacts, row membership and registration.\n');
fprintf('No clinical labels assigned. q saves draft; avoid the built-in scatter window.\nREVIEW_DIR=%s\n',review_dir);
start(t);
try
    edited_candidates=ft_electrodeplacement(cfg,ct,mri);
    nm27_localization_checkpoint('save',review_dir,context,edited_candidates,'normal_exit');
    nm27_localization_store(fullfile(review_dir,'edited_candidates_UNVERIFIED.mat'), ...
        struct('edited_candidates',edited_candidates,'context',context,'status','LABELS_AND_COMPLETENESS_UNVERIFIED'));
catch err
    autosave([],[]);if isgraphics(h),delete(h);end;rethrow(err);
end
fprintf('Saved review draft in %s. No original electrode file changed.\n',review_dir);
    function autosave(~,~)
        if ~isgraphics(h)||~isappdata(h,'opt'),return;end
        try
            current=nm27_localization_checkpoint('from_opt',review_dir,context,getappdata(h,'opt'));
            if ~isequaln(current,last_saved)
                nm27_localization_checkpoint('save',review_dir,context,current,'autosave');last_saved=current;
            end
        catch err
            if ~warned,warning('NM27:CandidateAutosave','%s',err.message);warned=true;end
        end
    end
end

function stop_own_timer(t)
if isvalid(t),stop(t);delete(t);end
end
