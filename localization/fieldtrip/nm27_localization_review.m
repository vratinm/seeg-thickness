function h=nm27_localization_review(mri,ct)
% Anatomy-only interactive registration review. No geometry is changed.
% Resampling below is for the overlay display only, not for contact placement.
cfg=[];cfg.parameter='anatomy';cfg.interpmethod='linear';cfg.downsample=1;
on_mri=ft_sourceinterpolate(cfg,ct,mri);
viewdata=struct('dim',mri.dim,'transform',mri.transform, ...
    'unit',mri.unit,'coordsys',mri.coordsys,'anatomy',mri.anatomy, ...
    'ct_overlay',on_mri.anatomy);
sample=double(viewdata.ct_overlay(1:50:end));
sample=sort(sample(isfinite(sample)&sample>0));
assert(~isempty(sample),'No positive CT intensities overlap the MRI. Recheck initial alignment.');
high=max(1000,sample(max(1,ceil(.995*numel(sample)))));
cfg=[];cfg.method='ortho';cfg.funparameter='ct_overlay';
cfg.anaparameter='anatomy';cfg.maskparameter='ct_overlay';
cfg.funcolorlim=[0 high];cfg.opacitylim=[.15*high .8*high];
cfg.opacitymap='rampup';cfg.funcolormap=[zeros(256,1) linspace(0,.5,256)' ones(256,1)];
cfg.location=[0 0 0];cfg.locationcoordinates='head';cfg.colorbar='no';
h=figure('Name','NM27 MRI/CT fusion review','NumberTitle','off');cfg.figure=h;
ft_sourceplot(cfg,viewdata);
set(h,'Name','MRI grayscale / CT blue: inspect alignment through all three planes');
end
