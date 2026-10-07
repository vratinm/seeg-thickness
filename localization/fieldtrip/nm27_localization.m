function session_dir=nm27_localization(action,session_dir)
% Guided native sEEG localization from existing FreeSurfer T1 and raw CT.
% Usage: nm27_localization('new'), ('resume',folder), ('status',folder),
%        ('review',folder), ('export_test',folder), ('finalize',folder), or ('check').
% All new anatomy and contacts stay in a separate placement session.
if nargin<1,action='start';end
if nargin<2,session_dir='';end
code_dir=fileparts(mfilename('fullpath'));
addpath(code_dir);addpath(fileparts(code_dir));
c=nm27_config();addpath(c.fieldtrip_path);ft_defaults;
root=fullfile(c.outdir,'placement_sessions');
if strcmp(action,'check')
    preflight(c);fprintf('PREFLIGHT_OK: no placement or source files changed.\n');return
end
assert(usejava('desktop')||(strcmp(action,'export_test')&&~isempty(session_dir)), ...
    'Run the interactive workflow in Quest GNOME MATLAB.');
preflight(c);
if strcmp(action,'start')
    if exist(root,'dir')==7
        choice=menu('NM27 electrode localization','Start a fresh anatomy/placement session','Resume an existing session','Cancel');
        if choice==1,action='new';elseif choice==2,action='resume';else,return;end
    else
        action='new';
    end
end
if strcmp(action,'new')
    if exist(root,'dir')~=7,mkdir(root);end
    id=char(java.util.UUID.randomUUID());
    session_dir=fullfile(root,[c.subjID '_' datestr(now,'yyyymmddTHHMMSS') '_' id(1:8)]);
    mkdir(session_dir);
    session=struct('id',id,'subject',c.subjID,'stage','mri', ...
        'created_at',datestr(now,30),'finalized',false,'labels',{{}}, ...
        'mri_source',c.t1_mgz,'ct_source',c.ct_nifti, ...
        'source_signature',source_signature(c),'version',1);
    save_session(session_dir,session);
else
    if isempty(session_dir)
        selected=uigetdir(root,'Select the NM27 placement session folder');
        if isequal(selected,0),session_dir='';return;end
        session_dir=selected;
    end
    S=load(fullfile(session_dir,'session.mat'),'session');session=S.session;
    assert(session.version==1&&strcmp(session.subject,c.subjID),'Unexpected session format or subject.');
    assert(isequaln(session.source_signature,source_signature(c)), ...
        'Source MRI/CT path, size, or modification time changed. Start a new session.');
end
fprintf('\nSESSION: %s\nSTAGE: %s\n',session_dir,session.stage);
if strcmp(action,'status')
    show_status(session_dir,session);return
end
if strcmp(action,'review')
    [mri,ct]=load_anatomy(session_dir,c.subjID);
    nm27_localization_review(mri,ct);return
end
if any(strcmp(action,{'finalize','export_test'}))
    assert(strcmp(session.stage,'place'),'Complete preparation and placement first.');
    [mri,ct]=load_anatomy(session_dir,c.subjID);context=make_context(session,mri,ct);
    elec=nm27_localization_checkpoint('load',session_dir,context);
    assert(~isempty(elec),'No placement checkpoint exists.');
    missing=setdiff(session.labels,elec.label,'stable');
    assert(isempty(missing),'%d reviewed labels remain unplaced; keep this as a draft.',numel(missing));
    duplicates=nm27_localization_checkpoint('duplicates',session_dir,context,elec);
    assert(isempty(duplicates),'Overlapping contact positions remain. Review them before finalizing.');
    if strcmp(action,'export_test')
        id=char(java.util.UUID.randomUUID());
        export_dir=fullfile(session_dir,['SANITY_CHECK_UNVERIFIED_' datestr(now,'yyyymmddTHHMMSS') '_' id(1:8)]);
        mkdir(export_dir);
        provenance=struct('status','SANITY_CHECK_UNVERIFIED', ...
            'contact_positions_verified',false,'channel_assignments_verified',false, ...
            'source_session',session_dir,'session_id',session.id, ...
            'created_at',datestr(now,30),'context',context, ...
            'mri_file',fullfile(session_dir,[c.subjID '_fsmri_acpc.mat']), ...
            'ct_file',fullfile(session_dir,[c.subjID '_ct_acpc_f.mat']));
        elec.localization_status='SANITY_CHECK_UNVERIFIED';
        nm27_localization_store(fullfile(export_dir,[c.subjID '_elec_acpc_f.mat']), ...
            struct('elec_acpc_f',elec,'provenance',provenance));
        nm27_localization_store(fullfile(export_dir,[c.subjID '_elec_acpc_fr.mat']), ...
            struct('elec_acpc_fr',elec,'provenance',provenance));
        fid=fopen(fullfile(export_dir,'README_UNVERIFIED.txt'),'w');
        assert(fid>=0,'Could not write test export note.');
        cleanup=onCleanup(@()fclose(fid)); %#ok<NASGU>
        fprintf(fid,['SANITY CHECK ONLY: positions and EDF channel assignments are unverified.\n' ...
            'Every derived figure/table must retain this status. No physiological interpretation.\n' ...
            'Use matching MRI and CT from: %s\n' ...
            'Old Step 5/6 scripts do not automatically use this session.\n' ...
            'The source session and its review status have not been changed.\n'],session_dir);
        fprintf('Unverified test export: %s\nSource session review status unchanged.\n',export_dir);
        return
    end
    choice=stage_dialog('Finalize native placement', ...
        'Export only after you have checked every contact against CT and MRI and confirmed the label/shaft numbering.', ...
        {'Export reviewed placements','Keep draft'});
    if choice~=1,return;end
    nm27_localization_store(fullfile(session_dir,[c.subjID '_elec_acpc_f.mat']),struct('elec_acpc_f',elec));
    nm27_localization_store(fullfile(session_dir,[c.subjID '_elec_acpc_fr.mat']),struct('elec_acpc_fr',elec));
    session.finalized=true;session.reviewed_at=datestr(now,30);save_session(session_dir,session);
    fprintf('Reviewed native placements exported within this session only.\n');
    fprintf('MNI normalization, labeling, and figures must use this session''s MRI and contacts.\n');
    return
end
assert(any(strcmp(action,{'new','resume'})),'Unknown workflow action: %s',action);

while true
    switch session.stage
        case 'mri'
            choice=stage_dialog('1 / MRI landmarks', ...
                ['Use the existing FreeSurfer T1. Mark a = AC, p = PC, z = a midsagittal point above AC/PC, ' ...
                'and r = a known right-hemisphere point. Confirm laterality from source-image information. ' ...
                'Press q when finished.'],{'Open MRI landmark tool','Save and stop'});
            if choice~=1,return;end
            raw=ft_read_mri(c.t1_mgz);raw=ft_convert_units(raw,'mm');
            cfg=[];cfg.method='interactive';cfg.coordsys='acpc';
            fsmri_acpc=ft_volumerealign(cfg,raw);
            validate_volume(fsmri_acpc,'acpc');
            check_landmarks(fsmri_acpc,{'ac','pc','xzpoint','right'});
            f=fsmri_acpc.cfg.fiducial;
            fprintf('Marked AC-PC separation: %.2f mm. This is a measurement, not validation.\n', ...
                norm(ft_warp_apply(fsmri_acpc.transform,f.ac)-ft_warp_apply(fsmri_acpc.transform,f.pc)));
            nm27_localization_store(fullfile(session_dir,[c.subjID '_fsmri_acpc.mat']),struct('fsmri_acpc',fsmri_acpc));
            session.stage='mri_review';save_session(session_dir,session);
            clear raw fsmri_acpc
        case 'mri_review'
            S=load(fullfile(session_dir,[c.subjID '_fsmri_acpc.mat']),'fsmri_acpc');
            h=figure('Name','MRI orientation review');
            cfg=[];cfg.method='ortho';cfg.figure=h;cfg.location=[0 0 0];
            ft_sourceplot(cfg,S.fsmri_acpc);
            choice=stage_dialog('Review MRI orientation', ...
                'Inspect the MRI in all planes. Confirm AC/PC alignment, the midsagittal plane, and left/right before continuing.', ...
                {'Accept MRI','Re-mark MRI','Save and stop'});
            close_figure(h);
            if choice==1,session.stage='ct';elseif choice==2,session.stage='mri';else,return;end
            save_session(session_dir,session);clear S
        case 'ct'
            choice=stage_dialog('2 / CT preparation', ...
                ['Load the original post-implant CT and mark n = nasion, l = left preauricular point, ' ...
                'r = right preauricular point, z = a superior midline control point. Confirm laterality; press q when finished.'], ...
                {'Open CT landmark tool','Save and stop'});
            if choice~=1,return;end
            raw=ft_read_mri(c.ct_nifti);raw=ft_convert_units(raw,'mm');
            cfg=[];cfg.method='interactive';cfg.coordsys='ctf';
            ct_ctf=ft_volumerealign(cfg,raw);
            validate_volume(ct_ctf,'ctf');check_landmarks(ct_ctf,{'nas','lpa','rpa','zpoint'});
            ft_hastoolbox('spm12',1);
            ct_acpc=ft_convert_coordsys(ct_ctf,'acpc');validate_volume(ct_acpc,'acpc');
            nm27_localization_store(fullfile(session_dir,[c.subjID '_ct_acpc.mat']),struct('ct_acpc',ct_acpc));
            session.stage='fusion';save_session(session_dir,session);clear raw ct_ctf ct_acpc
        case 'fusion'
            S=load(fullfile(session_dir,[c.subjID '_fsmri_acpc.mat']),'fsmri_acpc');
            C=load(fullfile(session_dir,[c.subjID '_ct_acpc.mat']),'ct_acpc');
            ft_hastoolbox('spm12',1);
            cfg=[];cfg.method='spm';cfg.spmversion='spm12';cfg.coordsys='acpc';cfg.viewresult='no';
            ct_acpc_f=ft_volumerealign(cfg,C.ct_acpc,S.fsmri_acpc);
            validate_volume(ct_acpc_f,'acpc');
            nm27_localization_store(fullfile(session_dir,[c.subjID '_ct_acpc_f.mat']),struct('ct_acpc_f',ct_acpc_f));
            session.stage='fusion_review';save_session(session_dir,session);clear S C ct_acpc_f
        case 'fusion_review'
            [mri,ct]=load_anatomy(session_dir,c.subjID);
            h=nm27_localization_review(mri,ct);
            choice=stage_dialog('3 / Review CT-MRI fusion', ...
                ['Click through the overlay in all three planes. Check the CT skull against MRI skull/scalp boundaries, ' ...
                'including anterior/posterior and superior/inferior regions. Blue is CT, grayscale is MRI. ' ...
                'Accept only when alignment and laterality are satisfactory.'], ...
                {'Accept fusion','Redo CT landmarks','Redo MRI landmarks','Save and stop'});
            close_figure(h);
            if choice==1,session.stage='labels';session.fusion_reviewed_at=datestr(now,30);
            elseif choice==2,session.stage='ct';elseif choice==3,session.stage='mri';else,return;end
            save_session(session_dir,session);clear mri ct
        case 'labels'
            [labels,edf_channel_map]=review_labels(c);
            if isempty(labels),return;end
            session.labels=labels;session.edf_channel_map=edf_channel_map;
            session.stage='place';save_session(session_dir,session);
            write_labels(fullfile(session_dir,'reviewed_contact_labels.txt'),labels);
        case 'place'
            if session.finalized
                choice=stage_dialog('Reopen reviewed placement', ...
                    'Reopening will archive this session''s previous reviewed electrode exports and return it to draft status.', ...
                    {'Reopen for editing','Keep reviewed export'});
                if choice~=1,return;end
                archive=fullfile(session_dir,['reviewed_export_' datestr(now,'yyyymmddTHHMMSSFFF')]);mkdir(archive);
                for suffix={'_elec_acpc_f.mat','_elec_acpc_fr.mat'}
                    file=fullfile(session_dir,[c.subjID suffix{1}]);
                    if exist(file,'file')==2,movefile(file,archive);end
                end
                session.finalized=false;save_session(session_dir,session);
            end
            [mri,ct]=load_anatomy(session_dir,c.subjID);context=make_context(session,mri,ct);
            place_contacts(session_dir,context,mri,ct);
            show_status(session_dir,session);
            fprintf('Resume: nm27_localization(''resume'',''%s'')\n',session_dir);
            fprintf('After full contact review: nm27_localization(''finalize'',''%s'')\n',session_dir);
            return
        otherwise
            error('Unknown saved stage: %s',session.stage);
    end
end
end

function preflight(c)
for name={'t1_mgz','ct_nifti'}
    assert(exist(c.(name{1}),'file')==2,'Missing source: %s',c.(name{1}));
end
assert(exist(fullfile(c.fieldtrip_path,'ft_electrodeplacement.m'),'file')==2,'FieldTrip is unavailable.');
ft_hastoolbox('spm12',1);
fprintf('MRI: %s\nCT: %s\n',c.t1_mgz,c.ct_nifti);
fprintf('Existing recon-all output is reused. No EEG signal data are required.\n');
end

function signature=source_signature(c)
signature=struct();
for name={'t1_mgz','ct_nifti'}
    file=c.(name{1});info=dir(file);
    signature.(name{1})=struct('path',file,'bytes',info.bytes,'modified',info.datenum);
end
end

function save_session(folder,session)
nm27_localization_store(fullfile(folder,'session.mat'),struct('session',session));
end

function validate_volume(vol,frame)
assert(strcmp(vol.coordsys,frame)&&strcmp(vol.unit,'mm'),'Unexpected volume coordinate system or units.');
assert(isequal(size(vol.transform),[4 4])&&all(isfinite(vol.transform(:))) ...
    &&rcond(vol.transform)>1e-12,'Invalid volume transform.');
end

function check_landmarks(vol,names)
assert(isfield(vol,'cfg')&&isfield(vol.cfg,'fiducial'),'Landmarks were not saved by FieldTrip.');
for k=1:numel(names)
    name=names{k};
    assert(isfield(vol.cfg.fiducial,name)&&numel(vol.cfg.fiducial.(name))==3 ...
        &&all(isfinite(vol.cfg.fiducial.(name))), ...
        'Required landmark %s is missing. Repeat the landmark stage.',name);
end
end

function [mri,ct]=load_anatomy(folder,subject)
S=load(fullfile(folder,[subject '_fsmri_acpc.mat']),'fsmri_acpc');
C=load(fullfile(folder,[subject '_ct_acpc_f.mat']),'ct_acpc_f');
mri=S.fsmri_acpc;ct=C.ct_acpc_f;validate_volume(mri,'acpc');validate_volume(ct,'acpc');
end

function context=make_context(session,mri,ct)
context=struct('session_id',session.id,'labels',{session.labels(:)}, ...
    'mri_transform',mri.transform,'mri_dim',mri.dim, ...
    'ct_transform',ct.transform,'ct_dim',ct.dim,'coordsys','acpc','unit','mm');
end

function [labels,edf_channel_map]=review_labels(c)
labels={};edf_channel_map=struct('edf_index_1based',{},'label',{});
file=fullfile(c.outdir,[c.subjID '_channel_lists.mat']);
choice=stage_dialog('4 / Confirm implanted contact labels', ...
    ['Use the implant/lead sheet to confirm shaft names, contact counts, and numbering. ' ...
    'The old automatically filtered list is only a proposal; scalp and monitoring channels must not be placed as depth contacts.'], ...
    {'Review saved channel list','Load a label text file','Read an EDF header','Save and stop'});
if choice==1
    assert(exist(file,'file')==2,'No saved channel list. Supply a text file with one exact label per line.');
    S=load(file,'all_labels','candidate_depth_channels');
    all_labels=unique(S.all_labels(:),'stable');
    initial=find(ismember(all_labels,S.candidate_depth_channels));
    [selected,ok]=listdlg('ListString',all_labels,'InitialValue',initial, ...
        'SelectionMode','multiple','ListSize',[420 550], ...
        'PromptString',{'Select the verified implanted depth contacts.','Use the implant/lead sheet, not the label pattern alone.'});
    if ~ok,return;end
    labels=all_labels(selected);
elseif choice==2
    [name,folder]=uigetfile({'*.txt','Contact labels: one per line'},'Select verified contact labels');
    if isequal(name,0),return;end
    labels=regexp(fileread(fullfile(folder,name)),'\r\n|\n|\r','split')';
    labels=strtrim(labels);labels=labels(~cellfun(@isempty,labels));
elseif choice==3
    [name,folder]=uigetfile({'*.edf;*.EDF','EDF recording'},'Select the recording for this implant');
    if isequal(name,0),return;end
    hdr=ft_read_header(fullfile(folder,name));
    display_labels=arrayfun(@(i)sprintf('%d | %s',i,hdr.label{i}), ...
        (1:numel(hdr.label))','UniformOutput',false);
    [selected,ok]=listdlg('ListString',display_labels,'InitialValue',[], ...
        'SelectionMode','multiple','ListSize',[420 550], ...
        'PromptString',{'Select verified implanted depth contacts only.','Confirm against the implant/lead sheet.'});
    if ~ok,return;end
    labels=hdr.label(selected);
    edf_channel_map=repmat(struct('edf_index_1based',0,'label',''),numel(selected),1);
    for i=1:numel(selected)
        edf_channel_map(i).edf_index_1based=selected(i);
        edf_channel_map(i).label=hdr.label{selected(i)};
    end
else
    return
end
assert(~isempty(labels)&&numel(unique(labels))==numel(labels), ...
    'Selected contact labels must be nonempty and unique. Exclude unnamed/duplicate monitoring channels or resolve their mapping.');
labels=labels(:);
end

function place_contacts(folder,context,mri,ct)
assert(isempty(findall(groot,'Type','figure','Name','ft_electrodeplacement')), ...
    'Finish the existing FieldTrip placement window before opening another.');
previous=nm27_localization_checkpoint('load',folder,context);
h=figure('Visible','off');last_saved=previous;warned=false;
t=timer('ExecutionMode','fixedSpacing','Period',15,'StartDelay',5, ...
    'BusyMode','drop','TimerFcn',@autosave);
cleanup=onCleanup(@()stop_timer(t)); %#ok<NASGU>
cfg=[];cfg.method='volume';cfg.figure=h;cfg.channel=context.labels;
cfg.magtype='peakweighted';cfg.magradius=1; % mm, adjustable in the placement GUI
if ~isempty(previous),cfg.elec=previous;end
fprintf('Click a CT contact center, then its exact label. Use CT/MRI to check anatomy.\n');
fprintf('Magnet snapping is optional; inspect the center in all three planes.\n');
fprintf('Checkpoints are saved on changes about every 15 seconds and on normal exit. Press q to finish.\n');
fprintf('Avoid the built-in scatter window on this FieldTrip install; a prior cleanup error was observed.\n');
start(t);
try
    elec=ft_electrodeplacement(cfg,ct,mri);
    nm27_localization_checkpoint('save',folder,context,elec,'normal_exit');
catch err
    autosave([],[]);
    close_figure(h);
    rethrow(err)
end

    function autosave(~,~)
        if ~isgraphics(h)||~isappdata(h,'opt'),return;end
        try
            current=nm27_localization_checkpoint('from_opt',folder,context,getappdata(h,'opt'));
            if ~isequaln(current,last_saved)
                nm27_localization_checkpoint('save',folder,context,current,'autosave');
                last_saved=current;
                fprintf('Checkpoint: %d/%d contacts.\n',numel(current.label),numel(context.labels));
            end
        catch err
            if ~warned,warning('NM27:Autosave','Autosave failed: %s. Finish normally with q to save.',err.message);warned=true;end
        end
    end
end

function stop_timer(t)
if isvalid(t),stop(t);delete(t);end
end

function show_status(folder,session)
fprintf('Stage: %s | reviewed export: %d\n',session.stage,session.finalized);
if ~strcmp(session.stage,'place'),return;end
[mri,ct]=load_anatomy(folder,session.subject);context=make_context(session,mri,ct);
elec=nm27_localization_checkpoint('load',folder,context);
if isempty(elec),fprintf('No contacts placed yet.\n');return;end
missing=setdiff(session.labels,elec.label,'stable');
duplicates=nm27_localization_checkpoint('duplicates',folder,context,elec);
fprintf('Placed: %d / %d. Missing: %d. Overlapping pairs: %d.\n', ...
    numel(elec.label),numel(session.labels),numel(missing),size(duplicates,1));
for i=1:size(duplicates,1)
    fprintf('  Check overlap: %s / %s\n',elec.label{duplicates(i,1)},elec.label{duplicates(i,2)});
end
write_labels(fullfile(folder,'unplaced_contact_labels.txt'),missing);
xyz=elec.elecpos;
T=table(elec.label,xyz(:,1),xyz(:,2),xyz(:,3),'VariableNames',{'label','x_acpc_mm','y_acpc_mm','z_acpc_mm'});
writetable(T,fullfile(folder,'native_contacts_DRAFT.tsv'),'FileType','text','Delimiter','\t');
end

function write_labels(file,labels)
fid=fopen(file,'w');assert(fid>=0,'Cannot write %s',file);
cleanup=onCleanup(@()fclose(fid)); %#ok<NASGU>
for i=1:numel(labels),fprintf(fid,'%s\n',labels{i});end
end

function choice=stage_dialog(title,message,options)
% Modeless: anatomy/registration figures remain usable while this waits.
h=dialog('Name',title,'WindowStyle','normal','Position',[100 100 760 250]);
setappdata(h,'choice',0);set(h,'CloseRequestFcn',@(~,~)uiresume(h));
uicontrol(h,'Style','text','String',message,'Units','normalized', ...
    'Position',[.035 .40 .93 .54],'FontSize',12,'HorizontalAlignment','left');
for i=1:numel(options)
    uicontrol(h,'Style','pushbutton','String',options{i},'Units','normalized', ...
        'Position',[.02+(i-1)*.96/numel(options) .12 .92/numel(options) .19], ...
        'Callback',@(~,~)select(i));
end
uiwait(h);choice=getappdata(h,'choice');delete(h);
    function select(index)
        setappdata(h,'choice',index);uiresume(h);
    end
end

function close_figure(h)
if isgraphics(h),delete(h);end
end
