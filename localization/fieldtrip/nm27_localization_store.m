function nm27_localization_store(filename,payload)
% Write a MAT file through a temporary file in the same directory.
folder=fileparts(filename);
assert(exist(folder,'dir')==7,'Missing output directory: %s',folder);
temporary=[tempname(folder) '.mat'];
cleanup=onCleanup(@()remove_temporary(temporary)); %#ok<NASGU>
save(temporary,'-struct','payload','-v7.3');
[ok,message]=movefile(temporary,filename,'f');
assert(ok,'Could not commit %s: %s',filename,message);
end

function remove_temporary(filename)
if exist(filename,'file')==2,delete(filename);end
end
