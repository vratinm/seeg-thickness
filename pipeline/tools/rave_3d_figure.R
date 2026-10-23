# Implant figure in the RAVE/YAEL 3D viewer, pre-styled for screenshots, for any subject.
#   Rscript rave_3d_figure.R <SUBJ> <out_dir> [targets.tsv] [left|right]
# Writes <out_dir>/<SUBJ>_figure.html (open in Chrome) and <SUBJ>_electrode_values.csv.
# In the viewer: Default -> "Screenshot" saves a PNG; "Display Data" switches Shaft / Tissue / Region / Target.
# Tissue and Region come from the FreeSurfer atlas label YAEL stored for each contact (FSLabel_aparc_aseg).
# targets.tsv (optional): tab-separated shaft and clinical_target, from the implant plan.
args <- commandArgs(trailingOnly = TRUE)
subj <- args[[1]]; out_dir <- args[[2]]
targets_file <- if (length(args) >= 3 && args[[3]] != "") args[[3]] else NA
side <- if (length(args) >= 4) args[[4]] else "left"

loc <- read.csv(file.path(raveio::raveio_getopt("data_dir"), "YAEL", subj, "rave/meta/electrodes.csv"))
shafts <- names(sort(tapply(loc$Electrode, loc$LabelPrefix, min)))            # EDF order
pal <- c("#882255", "#DDCC77", "#117733", "#332288", "#0072B2", "#D55E00", "#44AA99", "#56B4E9",
         "#E69F00", "#CC6677", "#AA4499", "#999933", "#661100", "#6699CC", "#888888", "#009E73")
shaft_colors <- setNames(rep(pal, length.out = length(shafts)), shafts)
fs <- loc$FSLabel_aparc_aseg
tissue <- ifelse(grepl("^ctx|Hippocampus|Amygdala", fs), "Grey matter",
          ifelse(grepl("White-Matter", fs), "White matter", "Other (CSF / outside)"))
values <- data.frame(Electrode = loc$Electrode,
                     Shaft = factor(loc$LabelPrefix, levels = shafts),
                     Tissue = factor(tissue, levels = c("Grey matter", "White matter", "Other (CSF / outside)")),
                     Region = sub("^ctx-[lr]h-", "", fs))
if (!is.na(targets_file)) {
  tg <- read.delim(targets_file, header = TRUE, col.names = c("shaft", "clinical_target"))
  values$Target <- factor(tg$clinical_target[match(loc$LabelPrefix, tg$shaft)])
}
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
write.csv(values, file.path(out_dir, sprintf("%s_electrode_values.csv", subj)), row.names = FALSE)

brain <- raveio::rave_brain(sprintf("YAEL/%s", subj))
brain$set_electrode_values(values)
other <- if (side == "left") "Right Hemisphere" else "Left Hemisphere"
ctl <- list("Display Data" = "Shaft", "Show Legend" = TRUE, "Show Time" = FALSE, "Info Text" = FALSE,
            "Highlight Box" = FALSE, "Text Visibility" = FALSE, "Electrode Shape" = "prototype+sphere",
            "Outlines" = "on", "Camera Position" = side, "Background Color" = "#FFFFFF")
ctl[[if (side == "left") "Left Opacity" else "Right Opacity"]] <- 0.35       # see shafts through the cortex
ctl[[other]] <- "hidden"
widget <- brain$plot(background = "#FFFFFF", side_display = FALSE,
                     palettes = list(Shaft = unname(shaft_colors), Tissue = c("#7F7F7F", "#F2F2F2", "#D9D9D9")),
                     controllers = ctl)
f <- file.path(out_dir, sprintf("%s_figure.html", subj))
threeBrain::save_brain(widget, path = f, title = sprintf("%s implant", subj))
cat("wrote", f, "\n")
