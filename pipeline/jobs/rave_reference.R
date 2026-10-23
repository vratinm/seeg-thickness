# Create RAVE reference schemes for one subject (non-destructive: writes meta/reference_<name>.csv
# and, for common averages, a reference signal under rave/data/reference/; stored data is untouched).
#
#   Rscript rave_reference.R <project> <subject> <car_groups>
#     car_groups: amplifier groups for common-average reference, ";"-separated channel lists,
#                 e.g. "1-19,21-37,44-62;72-131,136-147"   (use "none" to skip CAR)
#
# Schemes written:
#   bipolar       each contact minus the next contact on the same shaft, ordered by ContactOrder
#                 from electrodes.csv (safe for shafts whose channel numbers are out of order);
#                 the outermost contact of each shaft has no partner -> "noref", group "Bipolar-last-electrode"
#   car_ampgroup  each contact minus the mean of its amplifier group
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) >= 3)
project <- args[[1]]; subject_code <- args[[2]]; car_spec <- args[[3]]
root <- file.path(Sys.getenv("RAVE_ROOT", "/projects/p32942/rave"), "rave_data")
raveio::raveio_setopt("raw_data_dir", file.path(root, "raw_dir"))
raveio::raveio_setopt("data_dir", file.path(root, "data_dir"))
stamp <- function(...) cat(format(Sys.time(), "[%Y-%m-%d %H:%M:%S] "), ..., "\n", sep = "")

subject <- ravecore::RAVESubject$new(sprintf("%s/%s", project, subject_code), strict = FALSE)
loc <- read.csv(file.path(subject$meta_path, "electrodes.csv"))
lfp <- subject$electrodes
stopifnot(all(loc$Electrode %in% lfp), all(lfp %in% loc$Electrode))
save_ref <- function(tab, name) {
  tab <- tab[order(tab$Electrode), c("Electrode", "Group", "Reference", "Type")]
  path <- file.path(subject$meta_path, sprintf("reference_%s.csv", name))
  if (file.exists(path)) file.copy(path, sub("\\.csv$", sprintf("_backup_%s.csv", format(Sys.time(), "%Y%m%dT%H%M%S")), path))
  ravecore:::safe_write_csv(tab, path, row.names = FALSE)
  stamp("saved ", path, " (", nrow(tab), " channels)")
}

## Bipolar along each shaft, by contact order
bip <- do.call(rbind, lapply(split(loc, loc$LabelPrefix), function(d) {
  d <- d[order(d$ContactOrder), ]
  n <- nrow(d)
  data.frame(Electrode = d$Electrode,
             Group = c(rep(d$LabelPrefix[1], n - 1), "Bipolar-last-electrode"),
             Reference = c(sprintf("ref_%d", d$Electrode[-1]), "noref"),
             Type = c(rep("Bipolar Reference", n - 1), "No Reference"))
}))
save_ref(bip, "bipolar")
pairs <- bip[bip$Type == "Bipolar Reference", ]
stamp("bipolar: ", nrow(pairs), " pairs across ", length(unique(loc$LabelPrefix)), " shafts; e.g. ",
      paste(sprintf("%s(ch%d)-%s", loc$Label[match(head(pairs$Electrode, 3), loc$Electrode)], head(pairs$Electrode, 3),
                    loc$Label[match(as.integer(sub("ref_", "", head(pairs$Reference, 3))), loc$Electrode)]), collapse = ", "))
o <- pairs[loc$LabelPrefix[match(pairs$Electrode, loc$Electrode)] == "O", ]
if (nrow(o)) stamp("O pairs: ", paste(sprintf("%s-%s", loc$Label[match(o$Electrode, loc$Electrode)],
                                              loc$Label[match(as.integer(sub("ref_", "", o$Reference)), loc$Electrode)]), collapse = " "))

## Common average within amplifier groups
if (!identical(car_spec, "none")) {
  groups <- lapply(strsplit(car_spec, ";")[[1]], dipsaus::parse_svec)
  stopifnot(!anyDuplicated(unlist(groups)), all(unlist(groups) %in% lfp))
  car <- data.frame(Electrode = lfp, Group = "", Reference = "noref", Type = "No Reference")
  for (i in seq_along(groups)) {
    g <- sort(groups[[i]]); sig <- sprintf("ref_%s", dipsaus::deparse_svec(g))
    stamp("CAR group ", i, ": ", length(g), " channels -> generating ", sig)
    ravecore::generate_reference(subject = subject$subject_id, electrodes = g)
    f <- file.path(subject$reference_path, paste0(sig, ".h5"))
    stamp("  reference file: ", f, " exists: ", file.exists(f), " | datasets: ", paste(head(ieegio::io_h5_names(f), 6), collapse = ", "))
    sel <- car$Electrode %in% g
    car$Group[sel] <- sprintf("amp%d", i); car$Reference[sel] <- sig; car$Type[sel] <- "Common Average Reference"
  }
  save_ref(car, "car_ampgroup")
}
stamp("reference schemes now available: ", paste(subject$reference_names, collapse = ", "))
