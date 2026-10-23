function convert_nm27_edf_to_rave(outdir)
% Write NM27's 127 depth channels from NM27.edf as RAVE per-channel files:
%   <outdir>/NM27_chNNN.h5, dataset '/raw' (float32, physical units), NNN = EDF channel.
% RAVE import format: ".mat/.h5 file per electrode per block". Also writes channels.tsv.
wf=fileparts(mfilename('fullpath'));addpath(wf);addpath(fileparts(wf));
c=nm27_config();addpath(c.fieldtrip_path);ft_defaults;

sel=[1:19 21:37 44:62 72:131 136:147];                % depth contacts (EDF channel numbers)
if exist(outdir,'dir')~=7,mkdir(outdir);end
assert(isempty(dir(fullfile(outdir,'*.h5'))),'Output folder already has .h5 files: %s',outdir);

hdr=ft_read_header(c.edf_file,'chanindx',sel);       % restrict to equal-rate depth channels
n=hdr.nSamples*hdr.nTrials;
fprintf('EDF %s: %d channels at %g Hz, %d samples (%.2f min)\n',c.edf_file,hdr.nChans,hdr.Fs,n,n/hdr.Fs/60);
assert(hdr.nChans==numel(sel)&&hdr.Fs==2000,'Unexpected channel count or sample rate.');
core=regexprep(regexprep(hdr.label(:),'^(POL|EEG)\s+',''),'-Ref$','');
assert(all(~cellfun(@isempty,regexp(core,'^[OYJABCDSTL]\d+$','once'))),'A selected channel is not a depth contact.');

dat=ft_read_data(c.edf_file,'header',hdr);           % channels x samples, physical units
dat=reshape(dat,hdr.nChans,[]);
assert(size(dat,2)==n,'Read %d samples, expected %d.',size(dat,2),n);

fid=fopen(fullfile(outdir,'channels.tsv'),'w');
fprintf(fid,'rave_channel\tedf_label\tcontact\tunit\tsamples\tmin\tmax\n');
for k=1:numel(sel)
    f=fullfile(outdir,sprintf('NM27_ch%03d.h5',sel(k)));
    h5create(f,'/raw',n,'Datatype','single');
    h5write(f,'/raw',single(dat(k,:))');
    unit='';if isfield(hdr,'chanunit'),unit=hdr.chanunit{k};end
    fprintf(fid,'%d\t%s\t%s\t%s\t%d\t%.3f\t%.3f\n',sel(k),hdr.label{k},core{k},unit,n,min(dat(k,:)),max(dat(k,:)));
end
fclose(fid);
fprintf('Wrote %d files to %s\n',numel(sel),outdir);
end
