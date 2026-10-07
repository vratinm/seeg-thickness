# YAEL preprocessing for NM27 (run 2026-10-01).
# Inputs copied from Quest:
#   T1w: /projects/p32942/rut3063/RECON-ALL/T1_FILES/t1_NM27.nii.gz (pre-implant; recon-all input)
#   CT:  /projects/p32942/eov6630_fs_subjects/NM27_derived/NM27_CT.nii.gz (post-implant)
#   FreeSurfer: /projects/p32942/eov6630_fs_subjects/NM27 (7.3.2) -> rave-imaging/fs
# Steps: register CT to T1w (ANTs), then map T1w to MNI152 (ANTs, no antspynet).
# Contact placement is done afterwards by hand in the YAEL app.

base <- "~/rave_data/raw_dir/NM27"
y <- ravecore::as_yael_process("NM27")
message("work path: ", y$work_path)
y$set_input_image(file.path(base, "source_NIfTI/NM27_T1w.nii.gz"), type = "T1w", overwrite = TRUE, on_error = "error")
y$set_input_image(file.path(base, "source_NIfTI/NM27_CT.nii.gz"), type = "CT", overwrite = TRUE, on_error = "error")
message("YAEL_STEP inputs set")
y$register_to_T1w(image_type = "CT", verbose = TRUE)
message("YAEL_STEP CT registered to T1w")
y$map_to_template(template_name = "mni_icbm152_nlin_asym_09b", use_antspynet = FALSE, verbose = TRUE)
message("YAEL_STEP T1w mapped to MNI152")
message("YAEL_PREPROCESS_DONE")
