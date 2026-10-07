# Unattended YAEL preprocessing for one subject: import inputs, register CT -> T1w (ANTs), map T1w -> MNI152 (ANTs).
# Same calls that ran for NM27 on 2026-10-01 (run_yael_preprocess_NM27.R), made generic.
# Contact placement is NOT automated: it is done by hand in the YAEL app afterwards.
# Usage: Rscript run_yael_batch.R <subject> <T1w.nii.gz> <CT.nii.gz> <freesurfer_subject_dir>
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 4) stop("usage: Rscript run_yael_batch.R <subject> <T1w.nii.gz> <CT.nii.gz> <freesurfer_subject_dir>")
subj <- args[1]; t1 <- normalizePath(args[2], mustWork = TRUE); ct <- normalizePath(args[3], mustWork = TRUE)
fsdir <- normalizePath(args[4], mustWork = TRUE)
stopifnot(file.exists(file.path(fsdir, "surf", "lh.pial")), file.exists(file.path(fsdir, "mri", "T1.mgz")))

y <- ravecore::as_yael_process(subj)
message("work path: ", y$work_path, "  started ", format(Sys.time()))
# FreeSurfer reconstruction: YAEL reads it from <work_path>/fs. Copy with symlinks resolved (Quest subjects are links).
dest <- file.path(y$work_path, "fs")
if (!file.exists(file.path(dest, "surf", "lh.pial"))) {
  dir.create(dest, recursive = TRUE, showWarnings = FALSE)
  ok <- system2("cp", c("-RL", shQuote(file.path(fsdir, ".")), shQuote(dest)))
  if (ok != 0) stop("copying the FreeSurfer folder failed")
}
message("YAEL_STEP FreeSurfer folder in place")
y$set_input_image(t1, type = "T1w", overwrite = TRUE, on_error = "error")
y$set_input_image(ct, type = "CT", overwrite = TRUE, on_error = "error")
message("YAEL_STEP inputs set")
y$register_to_T1w(image_type = "CT", verbose = TRUE)
message("YAEL_STEP CT registered to T1w  ", format(Sys.time()))
y$map_to_template(template_name = "mni_icbm152_nlin_asym_09b", use_antspynet = FALSE, verbose = TRUE)
message("YAEL_STEP T1w mapped to MNI152  ", format(Sys.time()))
message("YAEL_BATCH_DONE ", subj)
