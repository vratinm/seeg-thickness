function convert_edf_to_rave(edf_file, subj, sel, outdir, ft_path)
% Write selected EDF channels as RAVE per-channel files (RAVE import format "native_matlab"):
%   <outdir>/<subj>_chNNN.h5, dataset '/raw' (float32, physical units), NNN = EDF channel number.
% Also writes channels.tsv (channel, EDF label, unit, samples, range).
%   convert_edf_to_rave('/path/NM28.edf','NM28',[1:19 21:37 44:69 72:130 136:180],'/path/rec01','/path/fieldtrip')
% Generalized from convert_nm27_edf_to_rave.m.
addpath(ft_path); ft_defaults;
if exist(outdir,'dir')~=7, mkdir(outdir); end
assert(isempty(dir(fullfile(outdir,'*.h5'))),'Output folder already has .h5 files: %s',outdir);

hdr=ft_read_header(edf_file,'chanindx',sel);          % restrict to the (equal-rate) depth channels
n=hdr.nSamples*hdr.nTrials;
fprintf('EDF %s: %d channels at %g Hz, %d samples (%.2f min)\n',edf_file,hdr.nChans,hdr.Fs,n,n/hdr.Fs/60);
assert(hdr.nChans==numel(sel),'Selected %d channels, header has %d.',numel(sel),hdr.nChans);
core=regexprep(regexprep(hdr.label(:),'^(POL|EEG)\s+',''),'-Ref$','');
bad=cellfun(@isempty,regexp(core,'^[A-Z]{1,3}\d+$','once'));
assert(~any(bad),'Not a depth contact: %s',strjoin(core(bad)',', '));

dat=ft_read_data(edf_file,'header',hdr);              % channels x samples, physical units
dat=reshape(dat,hdr.nChans,[]);
assert(size(dat,2)==n,'Read %d samples, expected %d.',size(dat,2),n);

fid=fopen(fullfile(outdir,'channels.tsv'),'w');
fprintf(fid,'rave_channel\tedf_label\tcontact\tunit\tsamples\tmin\tmax\n');
for k=1:numel(sel)
    f=fullfile(outdir,sprintf('%s_ch%03d.h5',subj,sel(k)));
    h5create(f,'/raw',n,'Datatype','single');
    h5write(f,'/raw',single(dat(k,:))');
    unit=''; if isfield(hdr,'chanunit'), unit=hdr.chanunit{k}; end
    fprintf(fid,'%d\t%s\t%s\t%s\t%d\t%.3f\t%.3f\n',sel(k),hdr.label{k},core{k},unit,n,min(dat(k,:)),max(dat(k,:)));
end
fclose(fid);
fprintf('Wrote %d files to %s\n',numel(sel),outdir);
end
