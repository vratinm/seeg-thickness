% FieldTrip tutorial-style rendering of the existing NM27 contact snapshot.
% Read-only inputs. No registration, projection, or contact edits are performed.
restoredefaultpath
export_dir=fileparts(mfilename('fullpath'));
addpath('/projects/p32942/fieldtrip'); ft_defaults;
set(groot,'defaultFigureVisible','off');
opengl software
N=load(fullfile(export_dir,'NM27_native_surfaces_ACPC.mat'), ...
    'surface_to_acpc','elec_acpc');
E=load(fullfile(export_dir,'NM27_elec_MNI_export.mat'),'elec_mni_export');
assert(isequal(N.elec_acpc.label(:),E.elec_mni_export.label(:)));
assert(strcmp(N.elec_acpc.coordsys,'acpc'));
assert(strcmp(E.elec_mni_export.coordsys,'mni'));
assert(numel(N.elec_acpc.label)==9);
L=ft_read_headshape('/projects/p32942/eov6630_fs_subjects/NM27/surf/lh.pial');
R=ft_read_headshape('/projects/p32942/eov6630_fs_subjects/NM27/surf/rh.pial');
L.pos=ft_warp_apply(N.surface_to_acpc,L.pos);
R.pos=ft_warp_apply(N.surface_to_acpc,R.pos);
L.coordsys='acpc';R.coordsys='acpc';L.unit='mm';R.unit='mm';
TL=load('/projects/p32942/fieldtrip/template/anatomy/surface_pial_left.mat');
TR=load('/projects/p32942/fieldtrip/template/anatomy/surface_pial_right.mat');
fprintf('Full-resolution native vertices: %d / %d; template: %d / %d\n', ...
    size(L.pos,1),size(R.pos,1),size(TL.mesh.pos,1),size(TR.mesh.pos,1));

for mode=1:2
    if mode==1
        alpha=1; angle=[-80 20];
        stem='NM27_FieldTrip_opaque';
        heading='NM27  |  FieldTrip cortical surface views';
        note='Opaque cortex: depth contacts inside the brain are occluded.';
    else
        alpha=.18; angle=[-40 65];
        stem='NM27_FieldTrip_depth';
        heading='NM27  |  FieldTrip depth-contact views';
        note='Transparent cortex reveals the saved sEEG positions; contacts remain at their original depths.';
    end
    fig=figure('Name',heading,'Color','w','Position',[40 40 1400 760], ...
        'Renderer','opengl','InvertHardcopy','off');
    annotation(fig,'textbox',[.03 .925 .94 .055],'String',heading, ...
        'EdgeColor','none','Color',[.10 .12 .14],'FontName','Helvetica', ...
        'FontSize',18,'FontWeight','bold','HorizontalAlignment','center');
    ax1=axes('Parent',fig,'Position',[.035 .19 .44 .58]);
    draw_cortex(ax1,L,R,N.elec_acpc,alpha,angle);
    annotation(fig,'textbox',[.035 .80 .44 .09], ...
        'String',{'Native ACPC','NM27 FreeSurfer pial surface'}, ...
        'EdgeColor','none','FontSize',13,'HorizontalAlignment','center');
    ax2=axes('Parent',fig,'Position',[.525 .19 .44 .58]);
    draw_cortex(ax2,TL.mesh,TR.mesh,E.elec_mni_export,alpha,angle);
    annotation(fig,'textbox',[.525 .80 .44 .09], ...
        'String',{'MNI space','Template cortex + normalized NM27 contacts'}, ...
        'EdgeColor','none','FontSize',13,'HorizontalAlignment','center');
    annotation(fig,'textbox',[.035 .080 .93 .045],'String',note, ...
        'EdgeColor','none','FontSize',12,'HorizontalAlignment','center');
    annotation(fig,'textbox',[.035 .020 .93 .060], ...
        'String',{'Partial snapshot: 9 labels / 8 unique positions (O14 and O15 overlap).', ...
        'Existing placement and CT alignment require review; these figures do not validate localization.'}, ...
        'EdgeColor','none','Color',[.35 .35 .35],'FontSize',10, ...
        'HorizontalAlignment','center');
    rotate3d(fig,'on');
    drawnow
    savefig(fig,fullfile(export_dir,[stem '.fig']));
    print(fig,fullfile(export_dir,[stem '.png']),'-dpng','-r160');
    close(fig)
    fprintf('Rendered %s using ft_plot_mesh and ft_plot_sens.\n',stem);
end
fprintf('FIELDTRIP_STYLE_RENDER_COMPLETE\n');

function draw_cortex(ax,left,right,elec,opacity,angle)
axes(ax);hold(ax,'on');
ft_plot_mesh(left,'facecolor',[.78 .78 .68],'edgecolor','none','facealpha',opacity);
ft_plot_mesh(right,'facecolor',[.78 .78 .68],'edgecolor','none','facealpha',opacity);
ft_plot_sens(elec,'style','k.','label','off','fiducial',false);
set(findobj(ax,'Type','line'),'MarkerSize',20);
axis(ax,'equal');axis(ax,'tight');axis(ax,'off');
view(ax,angle);camproj(ax,'orthographic');
material(ax,'dull');lighting(ax,'gouraud');
camlight(ax,'headlight');
set(ax,'Clipping','off');
end
