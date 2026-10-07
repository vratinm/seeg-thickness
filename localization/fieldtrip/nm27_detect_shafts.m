function [shafts,unassigned,hypotheses]=nm27_detect_shafts(points)
% Deterministic line/spacing heuristic for CT blob candidates (not labels).
% Input/output positions are millimeters. No prior contact locations used.
prototype=struct('indices',[],'positions',[],'n',0,'center',[], ...
    'direction',[],'rms_residual_mm',0,'max_residual_mm',0, ...
    'spacing_mm',[],'mean_spacing_mm',0,'min_spacing_mm',0, ...
    'max_spacing_mm',0,'spacing_in_user_range_fraction',0, ...
    'id','','review_status','','conflicting_hypotheses',0);
hypotheses=repmat(prototype,0,1);
shafts=repmat(prototype,0,1);n=size(points,1);
if n<5,unassigned=(1:n)';return;end
distance=sqrt(max(0,sum(points.^2,2)+sum(points.^2,2)'-2*(points*points')));
[ia,ib]=find(triu(distance>=9 & distance<=35,1));
seen=containers.Map('KeyType','char','ValueType','logical');
for seed=1:numel(ia)
    center=points(ia(seed),:);direction=points(ib(seed),:)-center;
    direction=direction/norm(direction);
    groups=line_groups(points,center,direction,1.1,2.8,5.2);
    for g=1:numel(groups)
        idx=groups{g};if numel(idx)<4,continue;end
        for iter=1:3
            [center,direction]=line_fit(points(idx,:));
            candidates=line_groups(points,center,direction,.85,3.2,4.8);
            overlap=cellfun(@(v)numel(intersect(v,idx)),candidates);
            if isempty(overlap)||max(overlap)<3,break;end
            [~,best]=max(overlap);next=candidates{best};
            if isequal(idx,next),break;end
            idx=next;
        end
        if numel(idx)<5,continue;end
        [center,direction]=line_fit(points(idx,:));
        projection=(points(idx,:)-center)*direction';
        [~,order]=sort(projection);idx=idx(order);
        residual=vecnorm((points(idx,:)-center)-((points(idx,:)-center)*direction')*direction,2,2);
        spacing=vecnorm(diff(points(idx,:),1,1),2,2);
        if max(residual)>.85||any(spacing<3.2|spacing>4.8),continue;end
        key=sprintf('%d_',sort(idx));if isKey(seen,key),continue;end
        seen(key)=true;
        h=prototype;
        h.indices=idx(:);h.positions=points(idx,:);h.n=numel(idx);
        h.center=center;h.direction=direction;
        h.rms_residual_mm=sqrt(mean(residual.^2));h.max_residual_mm=max(residual);
        h.spacing_mm=spacing;h.mean_spacing_mm=mean(spacing);
        h.min_spacing_mm=min(spacing);h.max_spacing_mm=max(spacing);
        h.spacing_in_user_range_fraction=mean(spacing>=3.6&spacing<=4.3);
        hypotheses(end+1)=h; %#ok<AGROW>
    end
end
if isempty(hypotheses),unassigned=(1:n)';return;end
score=[hypotheses.n]*100-[hypotheses.rms_residual_mm]*10;
[~,order]=sort(score,'descend');used=false(n,1);
for j=order
    h=hypotheses(j);
    if any(used(h.indices)),continue;end
    h.id=sprintf('C%02d',numel(shafts)+1);
    h.review_status='UNREVIEWED_CANDIDATE';
    h.conflicting_hypotheses=sum(arrayfun(@(v)~isempty(intersect(h.indices,v.indices))&&~all(ismember(v.indices,h.indices)),hypotheses));
    shafts(end+1)=h; %#ok<AGROW>
    used(h.indices)=true;
end
unassigned=find(~used);
end

function groups=line_groups(points,center,direction,radius,minstep,maxstep)
relative=points-center;along=relative*direction';
residual=vecnorm(relative-along*direction,2,2);
idx=find(residual<=radius);[s,order]=sort(along(idx));idx=idx(order);
breaks=[0;find(diff(s)<minstep|diff(s)>maxstep);numel(idx)];
groups=cell(numel(breaks)-1,1);
for j=1:numel(groups),groups{j}=idx(breaks(j)+1:breaks(j+1));end
end

function [center,direction]=line_fit(points)
center=mean(points,1);[~,~,v]=svd(points-center,0);direction=v(:,1)';
% Deterministic geometric ordering only; not implant numbering direction.
[~,axis]=max(abs(direction));if direction(axis)<0,direction=-direction;end
end
