function out=nm27_localization_checkpoint(action,folder,context,value,reason)
% Versioned native-coordinate checkpoints, bound to one anatomy session.
% Context contains the session ID, reviewed labels, and MRI/CT geometry.
if nargin<4,value=[];end
if nargin<5,reason='manual';end
latest=fullfile(folder,'checkpoint_latest.mat');
switch action
    case 'load'
        if exist(latest,'file')~=2
            history=dir(fullfile(folder,'checkpoints','checkpoint_*.mat'));
            assert(isempty(history), ...
                'Latest checkpoint is missing but history exists. Recover a history file before continuing.');
            out=[];return
        end
        S=load(latest,'checkpoint');
        assert(isequaln(S.checkpoint.context,context), ...
            'Checkpoint anatomy/session/label list differs. Do not mix placement coordinate frames.');
        out=validate_elec(S.checkpoint.elec,context.labels);
    case 'save'
        elec=validate_elec(value,context.labels);
        checkpoint=struct('context',context,'elec',elec,'reason',reason, ...
            'saved_at',datestr(now,30));
        history=fullfile(folder,'checkpoints');
        if exist(history,'dir')~=7,mkdir(history);end
        [~,unique_name]=fileparts(tempname(history));
        filename=fullfile(history,['checkpoint_' datestr(now,'yyyymmddTHHMMSSFFF') '_' unique_name '.mat']);
        payload=struct('checkpoint',checkpoint);
        nm27_localization_store(filename,payload);
        nm27_localization_store(latest,payload);
        out=filename;
    case 'from_opt'
        opt=value;
        assert(isfield(opt,'markerlab')&&isfield(opt,'markerpos'), ...
            'Installed FieldTrip GUI does not expose the expected checkpoint state.');
        elec=struct('label',{{}},'elecpos',zeros(0,3),'chanpos',zeros(0,3), ...
            'tra',zeros(0),'unit','mm','coordsys','acpc');
        assert(strcmp(opt.mri{1}.unit,'mm')&&strcmp(opt.mri{1}.coordsys,'acpc'), ...
            'Unexpected coordinate frame in placement GUI.');
        for i=1:numel(opt.markerlab)
            if isempty(opt.markerlab{i}),continue;end
            label=opt.markerlab{i};if iscell(label),label=label{1};end
            elec.label{end+1,1}=label;
            elec.elecpos(end+1,:)=opt.markerpos{i};
        end
        out=validate_elec(elec,context.labels);
    case 'validate'
        out=validate_elec(value,context.labels);
    case 'duplicates'
        elec=validate_elec(value,context.labels);
        out=zeros(0,2);
        for i=1:numel(elec.label)-1
            distance=sqrt(sum((elec.elecpos(i+1:end,:)-elec.elecpos(i,:)).^2,2));
            near=find(distance<1e-3)+i;
            out=[out;repmat(i,numel(near),1) near(:)]; %#ok<AGROW>
        end
    otherwise
        error('Unknown checkpoint action: %s',action);
end
end

function elec=validate_elec(value,labels)
assert(isstruct(value)&&isfield(value,'label')&&isfield(value,'elecpos'), ...
    'Invalid electrode structure.');
assert(strcmp(value.unit,'mm')&&strcmp(value.coordsys,'acpc'), ...
    'Electrodes must be in native ACPC millimeters.');
assert(iscellstr(value.label)&&numel(unique(value.label))==numel(value.label), ...
    'Electrode labels must be unique strings.');
positions=double(value.elecpos);
if isempty(positions),positions=zeros(0,3);end
assert(isequal(size(positions),[numel(value.label) 3])&&all(isfinite(positions(:))), ...
    'Electrode positions must be a finite N-by-3 array.');
assert(all(ismember(value.label,labels)),'Unexpected labels in checkpoint.');
[keep,order]=ismember(labels,value.label);
elec=struct('label',{labels(keep)},'elecpos',positions(order(keep),:), ...
    'unit','mm','coordsys','acpc');
elec.chanpos=elec.elecpos;
elec.tra=eye(numel(elec.label));
end
