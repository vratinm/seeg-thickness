# Electrode table for one subject: every contact, where it is in the brain, and its MNI coordinates.
#   Rscript electrode_table.R <SUBJ> <out_dir> [targets.tsv]
# MNI = MNI152NLin2009bAsym through YAEL's nonlinear (affine + SyN) T1 -> template registration.
#   Run it first if needed:  prepare_yael_from_nmh.sh <SUBJ> --mni   (or YAEL's "map to template")
#   The MNI152_x/y/z columns YAEL writes into electrodes.csv are only FreeSurfer's affine estimate;
#   they can differ by several mm and are not used here.
# Brain regions come from the subject's own FreeSurfer atlases (native space, as YAEL labelled each contact).
# targets.tsv (optional): two tab-separated columns, shaft and clinical_target, from the implant plan.
args <- commandArgs(trailingOnly = TRUE)
subj <- args[[1]]; out_dir <- args[[2]]; targets_file <- if (length(args) >= 3) args[[3]] else NA
template <- "mni_icbm152_nlin_asym_09b"

y <- ravecore::as_yael_process(subj)
m <- y$get_template_mapping(template_name = template)
if (is.null(m)) stop("No nonlinear MNI mapping for ", subj, ". Run: prepare_yael_from_nmh.sh ", subj, " --mni")
e <- read.csv(file.path(raveio::raveio_getopt("data_dir"), "YAEL", subj, "rave/meta/electrodes.csv"))
e <- e[order(e$Electrode), ]
mni <- y$transform_points_to_template(as.matrix(e[, c("T1R", "T1A", "T1S")]), template_name = template, verbose = FALSE)
stopifnot(nrow(mni) == nrow(e), all(is.finite(mni)))

fs <- e$FSLabel_aparc_aseg
tissue <- ifelse(grepl("^ctx|Hippocampus|Amygdala|Thalamus|Caudate|Putamen|Pallidum|Accumbens", fs), "grey matter",
          ifelse(grepl("White-Matter|WM-hypo", fs), "white matter", "other (CSF / outside brain)"))
tab <- data.frame(
  subject = subj, edf_channel = e$Electrode, label = e$Label, shaft = e$LabelPrefix, contact = e$ContactOrder,
  hemisphere = ifelse(mni[, 1] < 0, "left", "right"),          # YAEL's Hemisphere column is often just "auto"
  region_dk = sub("^ctx-[lr]h-", "", fs),                         # Desikan-Killiany (aparc+aseg)
  region_destrieux = sub("^ctx_[lr]h_", "", e$FSLabel_aparc_a2009s_aseg),
  tissue_atlas = tissue,
  native_x = round(e$T1R, 2), native_y = round(e$T1A, 2), native_z = round(e$T1S, 2),
  mni_x = round(mni[, 1], 2), mni_y = round(mni[, 2], 2), mni_z = round(mni[, 3], 2),
  mni_space = "MNI152NLin2009bAsym (nonlinear, ANTs affine+SyN via YAEL)"
)
if (!is.na(targets_file)) {
  tg <- read.delim(targets_file, header = TRUE, col.names = c("shaft", "clinical_target"))
  tab$clinical_target <- tg$clinical_target[match(tab$shaft, tg$shaft)]
}
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
f <- file.path(out_dir, sprintf("%s_electrodes_MNI.csv", subj))
write.csv(tab, f, row.names = FALSE)
d <- sqrt(rowSums((mni - as.matrix(e[, c("MNI152_x", "MNI152_y", "MNI152_z")]))^2))
cat(sprintf("%s: %d contacts, %d shafts -> %s\n", subj, nrow(tab), length(unique(tab$shaft)), f))
cat(sprintf("nonlinear vs YAEL's affine MNI152 columns: median %.1f mm, max %.1f mm apart\n", median(d), max(d)))
print(head(tab[, c("label", "edf_channel", "region_dk", "mni_x", "mni_y", "mni_z")], 4), row.names = FALSE)
