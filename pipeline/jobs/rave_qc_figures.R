# Signal QC figures for one RAVE subject (spectra by Welch's method on notch-filtered voltage).
#   Rscript rave_qc_figures.R <project> <subject> <block> <example_channel>
# Writes to <subject>/figures/: line_noise_map, reference_comparison_<ch>, spectral_profile_bipolar (PDF + PNG),
# plus psd_bipolar.csv / line_noise.csv with the numbers behind them.
# Needs meta/reference_bipolar.csv (rave_reference.R); uses meta/reference_car_ampgroup.csv when present, and
# takes the amplifier groups for figure 1 from its Group column (amp1, amp2, ...).
# Shafts are shown in EDF order (by their lowest channel number).
args <- commandArgs(trailingOnly = TRUE)
project <- args[[1]]; subject_code <- args[[2]]; block <- args[[3]]; example_ch <- as.integer(args[[4]])
root <- file.path(Sys.getenv("RAVE_ROOT", "/projects/p32942/rave"), "rave_data")
raveio::raveio_setopt("raw_data_dir", file.path(root, "raw_dir")); raveio::raveio_setopt("data_dir", file.path(root, "data_dir"))
stamp <- function(...) cat(format(Sys.time(), "[%H:%M:%S] "), ..., "\n", sep = "")

s <- ravecore::RAVESubject$new(sprintf("%s/%s", project, subject_code), strict = FALSE)
fs <- unique(s$preprocess_settings$sample_rates)[1]
loc <- read.csv(file.path(s$meta_path, "electrodes.csv"))
shaft_order <- names(sort(tapply(loc$Electrode, loc$LabelPrefix, min)))
loc <- loc[order(match(loc$LabelPrefix, shaft_order), loc$ContactOrder), ]
bip <- read.csv(file.path(s$meta_path, "reference_bipolar.csv"))
car <- if (file.exists(file.path(s$meta_path, "reference_car_ampgroup.csv"))) read.csv(file.path(s$meta_path, "reference_car_ampgroup.csv")) else NULL
outdir <- file.path(dirname(s$meta_path), "..", "figures"); outdir <- normalizePath(outdir, mustWork = FALSE); dir.create(outdir, showWarnings = FALSE)
vpath <- file.path(s$preprocess_path, "voltage")
rd <- function(ch, what = "notch") as.numeric(ieegio::io_read_h5(file.path(vpath, sprintf("electrode_%d.h5", ch)), sprintf("/%s/%s", what, block), ram = TRUE))
ref_cache <- list()
rd_ref <- function(sig) {
  if (!is.null(ref_cache[[sig]])) return(ref_cache[[sig]])
  f <- file.path(s$reference_path, paste0(sig, ".h5")); nm <- ieegio::io_h5_names(f)
  d <- nm[grepl("voltage", nm, ignore.case = TRUE) & grepl(block, nm)][1]
  stopifnot(!is.na(d)); x <- as.numeric(ieegio::io_read_h5(f, d, ram = TRUE)); ref_cache[[sig]] <<- x; x
}
welch <- function(x, win = 2 * fs) {                       # one-sided PSD, 2-s Hann windows, 50% overlap
  n <- floor(length(x) / (win / 2)) - 1; w <- 0.5 - 0.5 * cos(2 * pi * (0:(win - 1)) / (win - 1))
  acc <- 0
  for (i in seq_len(n)) { seg <- x[((i - 1) * win / 2 + 1):((i - 1) * win / 2 + win)]; seg <- (seg - mean(seg)) * w; acc <- acc + Mod(fft(seg))^2 }
  p <- acc / n / (fs * sum(w^2)); f <- (0:(win - 1)) * fs / win; keep <- f > 0 & f <= fs / 2
  p <- p[keep]; f <- f[keep]; p[f < fs / 2] <- 2 * p[f < fs / 2]   # Nyquist bin has no mirror, so is not doubled
  list(f = f, p = p)
}
peak <- function(ps, f0) { mean(ps$p[abs(ps$f - f0) < 0.75]) / mean(ps$p[abs(ps$f - f0) > 3 & abs(ps$f - f0) < 8]) }
save_fig <- function(name, draw, w, h) {
  cairo_pdf(file.path(outdir, paste0(name, ".pdf")), w, h); draw(); dev.off()
  png(file.path(outdir, paste0(name, ".png")), w * 150, h * 150, res = 150, type = "cairo"); draw(); dev.off()
}
partner <- setNames(as.integer(sub("ref_", "", bip$Reference)), bip$Electrode)

## 1. Line-noise map: raw / notch / bipolar / CAR, contacts in shaft order, amplifier groups marked
stamp("line-noise map ...")
ln <- do.call(rbind, lapply(loc$Electrode, function(ch) {
  r <- rd(ch, "raw"); n <- rd(ch, "notch")
  sp <- list(raw = welch(r), notch = welch(n))
  if (!is.na(partner[as.character(ch)])) sp$bipolar <- welch(n - rd(partner[as.character(ch)]))
  if (!is.null(car)) { sig <- car$Reference[car$Electrode == ch]; if (sig != "noref") sp$car <- welch(n - rd_ref(sig)) }
  do.call(rbind, lapply(names(sp), function(k) data.frame(channel = ch, label = loc$Label[loc$Electrode == ch], condition = k,
                                                           r60 = peak(sp[[k]], 60), r180 = peak(sp[[k]], 180))))
}))
write.csv(ln, file.path(outdir, "line_noise.csv"), row.names = FALSE)
cond <- c(raw = "#9E9E9E", notch = "#E69F00", car = "#009E73", bipolar = "#0072B2")
cond <- cond[names(cond) %in% ln$condition]
lab_cond <- c(raw = "raw", notch = "notch only", car = "notch + common average (per amplifier group)", bipolar = "notch + bipolar (along shaft)")
x_of <- setNames(seq_len(nrow(loc)), loc$Electrode)
amp <- if (!is.null(car)) car$Group[match(loc$Electrode, car$Electrode)] else rep("", nrow(loc))
draw_ln <- function() {
  par(mfrow = c(2, 1), mar = c(2.5, 4.8, 3.2, 1), oma = c(3.2, 0, 0, 0), mgp = c(2.6, 0.7, 0))
  sh <- rle(loc$LabelPrefix); ends <- cumsum(sh$lengths); starts <- c(1, head(ends, -1) + 1)
  ag <- rle(amp); ag_end <- cumsum(ag$lengths); ag_start <- c(1, head(ag_end, -1) + 1)
  for (hz in c(60, 180)) {
    y <- log10(ln[[paste0("r", hz)]]); x <- x_of[as.character(ln$channel)]
    plot(NA, xlim = c(0.5, nrow(loc) + 0.5), ylim = c(-0.6, max(3.7, max(y, na.rm = TRUE) + 0.2)), xaxs = "i", xaxt = "n", yaxt = "n",
         xlab = "", ylab = "peak / neighbouring\nfrequencies")
    mtext(sprintf("%s: %d Hz line noise per contact", subject_code, hz), side = 3, line = 1.6, cex = 1.05)
    for (i in seq_along(ag$values)) if (nzchar(ag$values[i])) {
      if (i %% 2 == 0) rect(ag_start[i] - 0.5, -1, ag_end[i] + 0.5, 10, col = "#F2F2F2", border = NA)
      chs <- loc$Electrode[ag_start[i]:ag_end[i]]
      mtext(sprintf("amplifier group %s (channels %s)", sub("amp", "", ag$values[i]), dipsaus::deparse_svec(sort(chs))),
            side = 3, at = (ag_start[i] + ag_end[i]) / 2, line = 0.3, cex = 0.7, col = "grey35")
    }
    axis(2, at = 0:3, labels = c("1x", "10x", "100x", "1000x"), las = 1, cex.axis = 0.85)
    abline(h = 0, lty = 2, col = "grey55"); abline(v = head(ends, -1) + 0.5, col = "grey80")
    axis(1, at = (starts + ends) / 2, labels = sh$values, tick = FALSE, line = -0.6, font = 2, cex.axis = 0.85)
    for (k in names(cond)) { sel <- ln$condition == k; points(x[sel], y[sel], pch = 16, cex = 0.55, col = cond[k]) }
  }
  par(fig = c(0, 1, 0, 1), oma = c(0, 0, 0, 0), mar = c(0, 0, 0, 0), new = TRUE); plot.new()
  legend("bottom", legend = lab_cond[names(cond)], col = cond, pch = 16, ncol = 2, bty = "n", cex = 0.85, inset = 0.005)
}
save_fig("line_noise_map", draw_ln, 11, 6.8)

## 2. Reference comparison for one contact
stamp("reference comparison for channel ", example_ch, " ...")
lab <- loc$Label[loc$Electrode == example_ch]; n <- rd(example_ch, "notch")
spx <- list(`no reference (raw)` = welch(rd(example_ch, "raw")), `notch only` = welch(n))
if (!is.null(car)) spx$`notch + common average` <- welch(n - rd_ref(car$Reference[car$Electrode == example_ch]))
if (!is.na(partner[as.character(example_ch)])) spx[[sprintf("notch + bipolar (%s-%s)", lab, loc$Label[loc$Electrode == partner[as.character(example_ch)]])]] <- welch(n - rd(partner[as.character(example_ch)]))
draw_ref <- function() {
  par(mar = c(4.2, 4.8, 3, 1)); cc <- c("#999999", "#E69F00", "#009E73", "#0072B2")
  yl <- range(unlist(lapply(spx, function(z) log10(z$p[z$f >= 1 & z$f <= 250]))))
  plot(NA, xlim = c(1, 250), ylim = yl, log = "x", xlab = "Frequency (Hz)", ylab = expression(log[10]~power~(mu*V^2/Hz)),
       main = sprintf("%s %s (channel %d): effect of notch and reference", subject_code, lab, example_ch), las = 1, font.main = 1)
  abline(v = c(60, 120, 180), col = "grey88", lty = 3)
  for (i in seq_along(spx)) { z <- spx[[i]]; k <- z$f >= 1 & z$f <= 250; lines(z$f[k], log10(z$p[k]), col = cc[i], lwd = 1.3) }
  legend("bottomleft", legend = names(spx), col = cc[seq_along(spx)], lwd = 2, bty = "n", cex = 0.85)
}
save_fig(sprintf("reference_comparison_ch%d", example_ch), draw_ref, 8, 5.5)

## 3. Spectral profile: bipolar pairs x frequency, shafts top to bottom in EDF order, every pair labelled
stamp("spectral profile (bipolar) ...")
pairs <- bip[bip$Type == "Bipolar Reference", ]
pairs$label <- sprintf("%s-%s", loc$Label[match(pairs$Electrode, loc$Electrode)], loc$Label[match(as.integer(sub("ref_", "", pairs$Reference)), loc$Electrode)])
pairs$shaft <- loc$LabelPrefix[match(pairs$Electrode, loc$Electrode)]
pairs$order <- loc$ContactOrder[match(pairs$Electrode, loc$Electrode)]
pairs <- pairs[order(match(pairs$shaft, shaft_order), pairs$order), ]
f <- 2:200
P <- t(sapply(seq_len(nrow(pairs)), function(i) { z <- welch(rd(pairs$Electrode[i]) - rd(as.integer(sub("ref_", "", pairs$Reference[i])))); approx(z$f, z$p, xout = f)$y }))
write.csv(data.frame(pair = pairs$label, shaft = pairs$shaft, setNames(as.data.frame(P), paste0(f, "Hz")), check.names = FALSE),
          file.path(outdir, "psd_bipolar.csv"), row.names = FALSE)
Z <- scale(log10(P)); np <- nrow(P)                    # each frequency z-scored across pairs
draw_prof <- function() {
  layout(matrix(1:2, 1), widths = c(6, 0.7)); par(mar = c(4.4, 5.2, 3.2, 4.2))
  zl <- c(-2.5, 2.5); Zc <- pmin(pmax(Z, zl[1]), zl[2]); pal <- colorRampPalette(c("#2166AC", "#F7F7F7", "#B2182B"))(101)
  image(f, seq_len(np), t(Zc[np:1, ]), col = pal, zlim = zl, log = "x", xlab = "Frequency (Hz)", ylab = "", yaxt = "n", xaxt = "n",
        main = sprintf("%s bipolar pairs: relative power\n(z-scored across pairs at each frequency)", subject_code), font.main = 1, cex.main = 1)
  axis(1, at = c(2, 4, 8, 16, 30, 60, 100, 200))
  abline(v = c(4, 8, 13, 30, 70), col = "grey40", lty = 3, lwd = 0.6)
  mtext(c("δ", "θ", "α", "β", "γ", "high γ"), side = 3, at = c(2.8, 5.7, 10.2, 20, 46, 120), line = 0.1, cex = 0.75, col = "grey30")
  sh <- rle(pairs$shaft); ends <- cumsum(sh$lengths); starts <- c(1, head(ends, -1) + 1)
  yy <- function(i) np + 1 - i
  abline(h = yy(head(ends, -1)) - 0.5, col = "black", lwd = 0.9)
  axis(2, at = yy((starts + ends) / 2), labels = sh$values, las = 1, tick = FALSE, font = 2, cex.axis = 1.1)
  axis(4, at = yy(seq_len(np)), labels = pairs$label, las = 1, cex.axis = 0.3, tick = FALSE, line = -0.8)
  par(mar = c(4.4, 0.3, 3.2, 2.6))
  image(1, seq(zl[1], zl[2], length.out = 101), t(seq(zl[1], zl[2], length.out = 101)), col = pal, xaxt = "n", yaxt = "n", xlab = "", ylab = "")
  axis(4, las = 1, cex.axis = 0.8); mtext("z", side = 3, line = 0.4)
}
save_fig("spectral_profile_bipolar", draw_prof, 9, 11)
stamp("figures written to ", outdir); print(list.files(outdir))
