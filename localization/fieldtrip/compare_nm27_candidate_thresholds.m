function comparison=compare_nm27_candidate_thresholds(candidate_files,reference_index,output_file)
% Match geometric rows across independently thresholded CT candidate passes.
% A match requires fitted centers within 5 mm and axis angle under 15 deg.
if nargin<2||isempty(reference_index),reference_index=1;end
assert(iscell(candidate_files)&&reference_index>=1&&reference_index<=numel(candidate_files));
ref=load(candidate_files{reference_index},'shafts','params');
result={};row=0;
for k=1:numel(candidate_files)
    other=load(candidate_files{k},'shafts','params');
    for i=1:numel(ref.shafts)
        best=0;best_score=inf;best_dist=NaN;best_angle=NaN;best_pairs=0;
        for j=1:numel(other.shafts)
            a=ref.shafts(i);b=other.shafts(j);
            d=norm(a.center-b.center);
            angle=acosd(min(1,abs(dot(a.direction,b.direction))));
            if d<5&&angle<15
                cost=d+angle/3;
                if cost<best_score
                    best=j;best_score=cost;best_dist=d;best_angle=angle;
                    D=sqrt(max(0,sum(a.positions.^2,2)+sum(b.positions.^2,2)'-2*a.positions*b.positions'));
                    best_pairs=sum(min(D,[],2)<=1);
                end
            end
        end
        row=row+1;
        if best==0,other_id='';nother=0;
        else,other_id=other.shafts(best).id;nother=other.shafts(best).n;end
        result(row,:)={ref.params.threshold,ref.shafts(i).id, ...
            other.params.threshold,other_id,ref.shafts(i).n,nother, ...
            best_dist,best_angle,best_pairs}; %#ok<AGROW>
    end
end
comparison=cell2table(result,'VariableNames',{'reference_threshold','reference_row', ...
    'comparison_threshold','comparison_row','reference_contacts','comparison_contacts', ...
    'center_distance_mm','axis_angle_deg','reference_contacts_within_1mm'});
if nargin>=3&&~isempty(output_file),writetable(comparison,output_file);end
disp(comparison);
end
