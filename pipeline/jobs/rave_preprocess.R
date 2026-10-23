# Lab RAVE preprocessing on Quest: import -> notch -> wavelet, one subject per run.
#
#   Rscript rave_preprocess.R <project> <subject> <steps> [block] [channels] [srate]
#     steps: comma list of import,notch,wavelet (e.g. "import,notch,wavelet")
#     import expects  $RAVE_ROOT/rave_data/raw_dir/<subject>/<block>/<name>_chNNN.h5
#     (one file per channel, dataset /raw, physical units; NNN = EDF channel number).
#
# Uses RAVE's own pipelines with their standard settings:
#   notch   59-61, 118-122, 178-182 Hz
#   wavelet 2-200 Hz (100 frequencies, 3-20 cycles), output 100 Hz, precision double
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) >= 3)
project <- args[[1]]; subject_code <- args[[2]]; steps <- strsplit(args[[3]], ",")[[1]]
block <- if (length(args) >= 4) args[[4]] else "rec01"
channels <- if (length(args) >= 5) args[[5]] else NA
srate <- if (length(args) >= 6) as.numeric(args[[6]]) else 2000

root <- file.path(Sys.getenv("RAVE_ROOT", "/projects/p32942/rave"), "rave_data")
raveio::raveio_setopt("raw_data_dir", file.path(root, "raw_dir"))
raveio::raveio_setopt("data_dir", file.path(root, "data_dir"))
raveio::raveio_setopt("tensor_temp_path", file.path(root, "cache_dir"))
cores <- as.integer(Sys.getenv("SLURM_CPUS_PER_TASK", "4"))
raveio::raveio_setopt("max_worker", cores)
stamp <- function(...) cat(format(Sys.time(), "[%Y-%m-%d %H:%M:%S] "), ..., "\n", sep = "")
stamp("RAVE ", as.character(utils::packageVersion("rave")), " | ", project, "/", subject_code,
      " | steps: ", paste(steps, collapse = ","), " | workers: ", cores)

subject_info <- function() {
  s <- ravecore::RAVESubject$new(sprintf("%s/%s", project, subject_code), strict = FALSE)
  ps <- s$preprocess_settings
  list(subject = s, electrodes = ps$electrodes, notch = ps$notch_filtered)
}

if ("import" %in% steps) {
  stopifnot(!is.na(channels))
  stamp("import: block ", block, ", channels ", channels, ", ", srate, " Hz")
  p <- ravepipeline::pipeline("import_signals")
  p$set_settings(project_name = project, subject_code = subject_code,
                 import_format = "native_matlab", import_blocks = block,
                 lfp_channels = channels, lfp_sample_rate = srate,
                 microwire_channels = "", microwire_sample_rate = NA,
                 auxiliary_channels = "", auxiliary_sample_rate = NA,
                 compose_setup = list(), force_import = TRUE, skip_validation = FALSE)
  v <- p$run(names = "validation_result")
  if (!is.null(v$validation_result)) v <- v$validation_result   # run() returns results named by target
  # one result per signal type (lfp / microwire / auxiliary); unused types are NULL
  checks <- Filter(Negate(is.null), v[intersect(c("lfp", "microwire", "auxiliary"), names(v))])
  if (!length(checks)) checks <- list(v)
  ok <- vapply(checks, function(x) isTRUE(x$passed), logical(1))
  if (!all(ok)) { str(checks, max.level = 2); stop("Import validation failed: ", paste(names(checks)[!ok], collapse = ", ")) }
  stamp("import validation passed")
  p$run(names = "preprocess_info")
  info <- subject_info()
  loc_file <- file.path(info$subject$meta_path, "electrodes.csv")
  if (file.exists(loc_file)) {
    loc <- read.csv(loc_file)
    stamp("import done: ", length(info$electrodes), " channels | all have a localized contact: ",
          all(info$electrodes %in% loc$Electrode), " | all contacts imported: ", all(loc$Electrode %in% info$electrodes))
  } else stamp("import done: ", length(info$electrodes), " channels (no electrodes.csv yet)")
}

if ("notch" %in% steps) {
  stamp("notch: 60/120/180 Hz")
  p <- ravepipeline::pipeline("notch_filter")
  p$set_settings(project_name = project, subject_code = subject_code,
                 notch_filter_lowerbound = c(59, 118, 178), notch_filter_upperbound = c(61, 122, 182),
                 channel_types = "LFP")
  p$run(names = c("apply_notch", "diagnostic_plots"))
  info <- subject_info()
  stamp("notch done: ", sum(info$notch), " of ", length(info$notch), " channels filtered")
}

if ("wavelet" %in% steps) {
  p <- ravepipeline::pipeline("wavelet_module")
  k <- p$get_settings()$kernel_table            # RAVE standard kernel table
  stamp("wavelet: ", length(k$Frequency), " frequencies ", min(k$Frequency), "-", max(k$Frequency),
        " Hz, cycles ", min(k$Cycles), "-", max(k$Cycles), ", output 100 Hz")
  p$set_settings(project_name = project, subject_code = subject_code, kernel_table = k,
                 target_sample_rate = 100, precision = "double", pre_downsample = 1)
  p$run(names = "wavelet_params")
  s <- subject_info()$subject
  wp <- s$preprocess_settings$wavelet_params
  stamp("wavelet done: ", length(wp$electrodes), " channels | ", length(wp$frequencies), " frequencies | downsample to ",
        wp$downsample_to, " Hz | data: ", s$data_path)
}
stamp("finished")
