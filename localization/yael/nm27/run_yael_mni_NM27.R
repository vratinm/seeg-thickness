# YAEL step 2 for NM27: map the T1w to the MNI152 template with ANTs.
# Step 1 (CT -> T1w registration) already finished on 2026-10-01 via run_yael_preprocess_NM27.R
# and is saved in rave-imaging/coregistration/. Expect roughly 30-90 minutes on a laptop.
y <- ravecore::as_yael_process("NM27")
message("work path: ", y$work_path)
y$map_to_template(template_name = "mni_icbm152_nlin_asym_09b", use_antspynet = FALSE, verbose = TRUE)
message("YAEL_STEP T1w mapped to MNI152")
message("YAEL_MNI_DONE")
