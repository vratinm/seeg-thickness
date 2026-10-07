% Measured signal-amplitude check; no event/activation or localization claim.
addpath(fileparts(mfilename('fullpath')));addpath(fileparts(fileparts(mfilename('fullpath'))));
c=nm27_config();addpath(c.fieldtrip_path);ft_defaults;ft_hastoolbox('spm12',1);
session_dir=fullfile(c.outdir,'placement_sessions','NM27_20260930T121609_d2f7a314');
test_dir=fullfile(session_dir,'SANITY_CHECK_UNVERIFIED_20260930T174723_f51325ba');
mni_dir=fullfile(test_dir,'MNI_SIMULATED_DEMO');
D=load(fullfile(mni_dir,'NM27_MNI_SIMULATED.mat'),'elec_mni','provenance');
Q=load(fullfile(session_dir,'session.mat'),'session');
labels=D.elec_mni.label(:);n=numel(labels);assert(n==4);
output_dir=fullfile(test_dir,'EDF_MEASURED_RMS_0_60s');
assert(exist(output_dir,'dir')~=7,'Output exists; open saved results rather than overwriting.');
[data,meta]=read_interval(c.edf_file,labels,60);
% Cross-check independent calibration/record parsing against FieldTrip.
hdr=ft_read_header(c.edf_file);
assert(all(strcmp(hdr.label(meta.indices),labels)),'FieldTrip label mismatch.');
check=ft_read_data(c.edf_file,'header',hdr,'chanindx',meta.indices, ...
    'begsample',1,'endsample',round(meta.fs));
% Installed FieldTrip read_edf applies gain but omits EDF's DC offset.
% Verify that exact convention without weakening the numerical tolerance.
gain_only=bsxfun(@minus,data(:,1:round(meta.fs)),meta.calibration_offset_uV);
delta=max(abs(check(:)-gain_only(:)));
assert(delta<1e-6,'EDF calibration disagrees with FieldTrip: %g uV',delta);
assert(isfield(Q.session,'edf_channel_map')&&~isempty(Q.session.edf_channel_map), ...
    'Missing saved EDF channel-index mapping.');
for k=1:n
    j=find(strcmp({Q.session.edf_channel_map.label},labels{k}));
    assert(isscalar(j)&&Q.session.edf_channel_map(j).edf_index_1based==meta.indices(k), ...
        'Saved EDF channel index mismatch.');
end
assert(all(isfinite(data(:))),'Nonfinite EDF data.');
dc=mean(data,2);centered=bsxfun(@minus,data,dc);
measured_values=sqrt(mean(centered.^2,2));
epoch_samples=round(2*meta.fs);epoch_rms=zeros(n,30);
for j=1:30
    ix=(j-1)*epoch_samples+(1:epoch_samples);
    epoch_rms(:,j)=sqrt(mean(centered(:,ix).^2,2));
end
peak_to_peak=max(data,[],2)-min(data,[],2);
same_fraction=mean(diff(data,1,2)==0,2);
assert(all(measured_values>0),'Flat channel detected; inspect before mapping.');
mkdir(output_dir);
elec_mni=D.elec_mni;provenance=D.provenance;
provenance.status='MEASURED_EDF_RMS_UNVERIFIED_LOCATIONS';provenance.edf_used=true;
provenance.metric='RMS after subtraction of each channel''s 60-second mean';
provenance.units='uV';provenance.interval_seconds=[0 60];
provenance.reference='As stored in EDF; acquisition reference unverified; no rereferencing';
provenance.filtering='No additional filters; acquisition filtering unknown';
provenance.artifact_rejection='None; diagnostic interval, not certified artifact-free';
provenance.baseline='None; amplitude, not activation or percent change';
provenance.edf_source=c.edf_file;provenance.edf_channel_indices=meta.indices;
provenance.normalized_mri=fullfile(mni_dir,'NM27_MRI_MNI.mat');
qc=struct('dc_uV',dc,'peak_to_peak_uV',peak_to_peak,'epoch_rms_uV',epoch_rms, ...
    'identical_adjacent_sample_fraction',same_fraction,'digital_boundary_fraction',meta.boundary_fraction, ...
    'fieldtrip_calibration_max_difference_uV',delta,'record_timing_verified',true);
save(fullfile(output_dir,'NM27_EDF_MEASURED_RMS.mat'),'elec_mni','measured_values','labels','meta','provenance','qc','-v7.3');
% Waveforms stay on Quest, alongside the audit trail.
save(fullfile(output_dir,'NM27_EDF_0_60s_QC.mat'),'data','meta','labels','qc','-v7.3');
result=table(labels,meta.indices(:),measured_values,dc,peak_to_peak, ...
    meta.boundary_fraction,same_fraction,'VariableNames', ...
    {'label','edf_index','demeaned_RMS_uV','mean_uV','peak_to_peak_uV','digital_boundary_fraction','identical_sample_fraction'});
writetable(result,fullfile(output_dir,'NM27_EDF_MEASURED_RMS.csv'));
fig=figure('Name','EDF measured amplitude QC - first 60 seconds','Color','w','Position',[30 30 1300 950]);
for k=1:n
    ax=subplot(n,2,2*k-1,'Parent',fig);
    % Min/max envelopes retain brief peaks without plotting 120k points.
    block=reshape(centered(k,:),round(.01*meta.fs),[]);t=(0:size(block,2)-1)*.01;
    plot(ax,t,min(block,[],1),'Color',[.3 .45 .7]);hold(ax,'on');plot(ax,t,max(block,[],1),'Color',[.3 .45 .7]);
    ylabel(ax,'uV');xlabel(ax,'Seconds from EDF start');xlim(ax,[0 60]);
    title(ax,sprintf('%s | 10 ms min/max envelope',labels{k}),'Interpreter','none');
    ax=subplot(n,2,2*k,'Parent',fig);plot(ax,1:2:59,epoch_rms(k,:),'-o');
    xlabel(ax,'Seconds from EDF start');ylabel(ax,'RMS (uV)');xlim(ax,[0 60]);
    title(ax,sprintf('2 s windows | full-interval RMS %.2f uV',measured_values(k)));
end
sgtitle(fig,{'MEASURED EDF SIGNAL QC | 0-60 s | per-channel mean removed', ...
    'No filtering, rereferencing, baseline comparison, or artifact rejection; acquisition reference unverified'});
savefig(fig,fullfile(output_dir,'NM27_EDF_RMS_QC.fig'));
print(fig,fullfile(output_dir,'NM27_EDF_RMS_QC.png'),'-dpng','-r130','-opengl');
fid=fopen(fullfile(output_dir,'README_MEASURED.txt'),'w');assert(fid>=0);
fprintf(fid,['Real EDF measurements, NOT simulated. Channel values are sqrt(mean((x-mean(x)).^2)) in uV over 0-60 s.\n' ...
    'Window fixed before signal inspection; no task-event or baseline claim. No additional filters or rereferencing.\n' ...
    'No artifact rejection; numerical checks and QC plots do not certify a clean neural signal.\n' ...
    'EDF index + exact label checked against saved selection; physical contact assignments remain unverified.\n' ...
    'First-second samples cross-checked against FieldTrip after accounting for its gain-only calibration (DC offset omitted).\n' ...
    'EDF+D record continuity checked for full interval. Per-channel demeaning cancels the DC offset.\n' ...
    'Six-mm clouds are visualization kernels, not extent of activation.\n']);fclose(fid);
fprintf('EDF_RMS_CHECK_COMPLETE: %d channels, %.1f seconds, calibration difference %.3g uV\n',n,meta.duration,delta);
fprintf('QC: boundary fractions %s; repeated-sample fractions %s\n',mat2str(meta.boundary_fraction'),mat2str(same_fraction'));

function [data,meta]=read_interval(file,labels,duration)
fid=fopen(file,'r','ieee-le');assert(fid>=0);cleanup=onCleanup(@()fclose(fid));
h=char(fread(fid,256,'*uint8')');assert(strcmp(strtrim(h(1:8)),'0'));
ns=str2double(h(253:256));nr=str2double(h(237:244));rd=str2double(h(245:252));hb=str2double(h(185:192));
assert(hb==256*(ns+1)&&nr>0&&rd>0);
widths=[16 80 8 8 8 8 8 80 8 32];fields=cell(10,1);
for j=1:10
    bytes=fread(fid,[widths(j),ns],'*uint8');assert(numel(bytes)==widths(j)*ns);
    fields{j}=strtrim(cellstr(char(bytes')));
end
all_labels=fields{1};units=fields{3};pmin=str2double(fields{4});pmax=str2double(fields{5});
dmin=str2double(fields{6});dmax=str2double(fields{7});spr=str2double(fields{9});
idx=zeros(numel(labels),1);
for k=1:numel(labels),i=find(strcmp(all_labels,labels{k}));assert(isscalar(i),'Ambiguous/missing EDF label.');idx(k)=i;end
assert(all(strcmp(units(idx),'uV')),'Unexpected EDF physical unit.');
assert(all(dmax(idx)>dmin(idx))&&all(pmax(idx)>pmin(idx)),'Invalid calibration.');
fs=spr(idx)/rd;assert(all(fs==fs(1)));fs=fs(1);
nread=round(duration/rd);assert(abs(nread*rd-duration)<1e-8&&nread<=nr);
offset=[0;cumsum(spr)*2];rb=offset(end);info=dir(file);assert(info.bytes==hb+nr*rb);
bytes=fread(fid,[rb,nread],'*uint8');assert(numel(bytes)==rb*nread);
ai=find(strcmp(all_labels,'EDF Annotations'));assert(isscalar(ai));onsets=zeros(nread,1);
for r=1:nread
    ann=char(bytes(offset(ai)+(1:2*spr(ai)),r)');
    token=regexp(ann,'^[+-][0-9]+(?:\.[0-9]*)?','match','once');assert(~isempty(token));onsets(r)=str2double(token);
end
assert(abs(onsets(1))<1e-5&&max(abs(diff(onsets)-rd))<1e-5,'EDF+D interval contains a gap/overlap or nonzero onset.');
data=zeros(numel(labels),round(duration*fs));boundary=zeros(numel(labels),1);
[~,~,endian]=computer;
for k=1:numel(labels)
    i=idx(k);block=bytes(offset(i)+(1:2*spr(i)),:);digital=typecast(block(:),'int16');
    if endian=='B',digital=swapbytes(digital);end
    digital=double(digital(:)');gain=(pmax(i)-pmin(i))/(dmax(i)-dmin(i));
    data(k,:)=(digital-dmin(i))*gain+pmin(i);
    boundary(k)=mean(digital<=dmin(i)|digital>=dmax(i));
end
meta=struct('indices',idx,'labels',{labels},'fs',fs,'duration',duration, ...
    'record_duration',rd,'records_read',nread,'boundary_fraction',boundary,'edf_file_bytes',info.bytes);
meta.calibration_gain_uV_per_count=(pmax(idx)-pmin(idx))./(dmax(idx)-dmin(idx));
meta.calibration_offset_uV=pmin(idx)-meta.calibration_gain_uV_per_count.*dmin(idx);
meta.physical_min=pmin(idx);meta.physical_max=pmax(idx);
meta.digital_min=dmin(idx);meta.digital_max=dmax(idx);
end
