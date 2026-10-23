function electrode_views(subj,outdir,ft_path)
% Sagittal, axial and coronal views of a subject's localized contacts on their own pial surfaces.
%   electrode_views('NM28','/projects/p32942/rave/rave_data/data_dir/YAEL/NM28/figures','/projects/p32942/fieldtrip')
% Reads the YAEL localization (electrodes.csv, Coord_x/y/z = FreeSurfer surface space) and the recon's
% lh/rh pial surfaces from the lab RAVE folders on Quest. Runs without a display (matlab -batch).
% Writes <subj>_electrodes_3views.png plus one PNG per view (no PDF: an image PDF of these surfaces is ~200 MB). Sagittal shows the implanted hemisphere only;
% axial and coronal show both, with L/R and A/P marked (coronal is seen from the front, so left is on the right).
% Surfaces are reduced to 15% of their faces for speed (no visible difference at this transparency).
addpath(ft_path);ft_defaults;
rave='/projects/p32942/rave/rave_data';
T=readtable(fullfile(rave,'data_dir','YAEL',subj,'rave','meta','electrodes.csv'));
fsdir=fullfile(rave,'raw_dir',subj,'rave-imaging','fs','surf');
if exist(outdir,'dir')~=7,mkdir(outdir);end

hemi={'lh','rh'};mesh=cell(1,2);
for h=1:2
    f=fullfile(fsdir,[hemi{h} '.pial']);
    if exist(f,'file')~=2,f=[f '.T1'];end            % lh.pial is a symlink to lh.pial.T1; copies via the lab share lose it
    m=ft_read_headshape(f);r=reducepatch(struct('faces',m.tri,'vertices',m.pos),0.15);
    mesh{h}=struct('pos',r.vertices,'tri',r.faces,'unit','mm');
end
[~,first]=unique(T.LabelPrefix,'stable');
[~,o]=sort(arrayfun(@(i) min(T.Electrode(strcmp(T.LabelPrefix,T.LabelPrefix{i}))),first));
shafts=T.LabelPrefix(first(o));                    % EDF order
pal=[136 34 85;221 204 119;17 119 51;51 34 136;0 114 178;213 94 0;68 170 153;86 180 233;230 159 0;204 102 119; ...
     170 68 153;153 153 51;102 17 0;102 153 204;136 136 136;0 158 115]/255;
side=sign(median(T.Coord_x));                       % implanted hemisphere: -1 left, +1 right
views={'sagittal',[90*side 0];'axial',[0 90];'coronal',[180 0]};
names={'sagittal (lateral)','axial (from above)','coronal (from front)'};

fig=figure('Visible','off','Color','w','Units','pixels','Position',[0 0 2400 900]);
for v=1:3
    ax=subplot(1,3,v);draw(ax,views{v,2},v);title(names{v},'FontSize',14,'FontWeight','normal');
end
lg=arrayfun(@(s) plot3(nan,nan,nan,'o','MarkerFaceColor',pal(mod(s-1,size(pal,1))+1,:),'MarkerEdgeColor','none','MarkerSize',9),1:numel(shafts));
legend(lg,shafts,'Orientation','horizontal','Location','southoutside','Box','off','FontSize',12);
sgtitle(sprintf('%s: %d contacts on %d shafts',subj,height(T),numel(shafts)),'FontSize',16);
exportgraphics(fig,fullfile(outdir,[subj '_electrodes_3views.png']),'Resolution',200);
for v=1:3
    f1=figure('Visible','off','Color','w','Units','pixels','Position',[0 0 1200 1000]);
    draw(gca,views{v,2},v);title(sprintf('%s, %s',subj,names{v}),'FontSize',14,'FontWeight','normal');
    exportgraphics(f1,fullfile(outdir,sprintf('%s_electrodes_%s.png',subj,views{v,1})),'Resolution',200);close(f1);
end
fprintf('wrote %s\n',fullfile(outdir,[subj '_electrodes_3views.png']));

    function draw(ax,vw,which)
        axes(ax);hold on
        hs=1:2;if which==1,hs=1+(side>0);end        % sagittal: implanted hemisphere only
        for hh=hs
            ft_plot_mesh(mesh{hh},'facecolor',[0.8 0.8 0.8],'facealpha',0.18,'edgecolor','none');
        end
        for s=1:numel(shafts)
            k=find(strcmp(T.LabelPrefix,shafts{s}));col=pal(mod(s-1,size(pal,1))+1,:);
            P=[T.Coord_x(k) T.Coord_y(k) T.Coord_z(k)];
            [~,oo]=sort(T.ContactOrder(k));P=P(oo,:);
            plot3(P(:,1),P(:,2),P(:,3),'-','Color',col*0.8,'LineWidth',1);
            scatter3(P(:,1),P(:,2),P(:,3),22,col,'filled','MarkerEdgeColor',col*0.6);
            out=P(end,:)+3*(P(end,:)-P(1,:))/max(norm(P(end,:)-P(1,:)),eps);   % label beyond the outermost contact
            text(out(1),out(2),out(3),shafts{s},'Color',col*0.75,'FontWeight','bold','FontSize',11,'HorizontalAlignment','center');
        end
        allp=[mesh{1}.pos;mesh{2}.pos];lo=min(allp);hi=max(allp);mid=(lo+hi)/2;
        if which==1
            text(mid(1),hi(2)+8,mid(3),'A','FontSize',13,'Color',[0.4 0.4 0.4]);text(mid(1),lo(2)-8,mid(3),'P','FontSize',13,'Color',[0.4 0.4 0.4]);
        else
            text(lo(1)-8,mid(2),mid(3)+(which==2)*0,'L','FontSize',13,'Color',[0.4 0.4 0.4]);text(hi(1)+8,mid(2),mid(3),'R','FontSize',13,'Color',[0.4 0.4 0.4]);
            if which==2,text(mid(1),hi(2)+8,mid(3),'A','FontSize',13,'Color',[0.4 0.4 0.4]);text(mid(1),lo(2)-8,mid(3),'P','FontSize',13,'Color',[0.4 0.4 0.4]);end
        end
        view(vw);axis equal off vis3d;camlight('headlight');lighting gouraud;material dull
    end
end
