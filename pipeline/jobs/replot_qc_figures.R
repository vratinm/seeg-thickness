# Redraw NM27 QC figures 1 and 3 from the saved numbers (line_noise.csv, psd_bipolar.csv).
#   Rscript replot_qc_figures.R <figure_dir> <electrodes.csv>
args <- commandArgs(trailingOnly = TRUE)
dir <- args[[1]]; loc <- read.csv(args[[2]])
shaft_order <- c("O", "Y", "J", "A", "B", "C", "D", "S", "T", "L")
loc <- loc[order(match(loc$LabelPrefix, shaft_order), loc$ContactOrder), ]
amp2 <- loc$Electrode >= 72                                    # second amplifier group (channels 72-147)

## Figure 1: line noise per contact, ordered by shaft and contact
L <- read.csv(file.path(dir, "line_noise.csv"))
cond <- c(raw = "#9E9E9E", notch = "#E69F00", car = "#009E73", bipolar = "#0072B2")
lab_cond <- c(raw = "raw", notch = "notch only", car = "notch + common average (per amplifier group)", bipolar = "notch + bipolar (along shaft)")
x_of <- setNames(seq_len(nrow(loc)), loc$Electrode)
draw_ln <- function() {
  par(mfrow = c(2, 1), mar = c(2.5, 4.8, 3.2, 1), oma = c(3.2, 0, 0, 0), mgp = c(2.6, 0.7, 0))
  sh <- rle(loc$LabelPrefix); ends <- cumsum(sh$lengths); starts <- c(1, head(ends, -1) + 1)
  for (hz in c(60, 180)) {
    y <- log10(L[[paste0("r", hz)]]); x <- x_of[as.character(L$channel)]
    plot(NA, xlim = c(0.5, nrow(loc) + 0.5), ylim = c(-0.6, 3.7), xaxs = "i", xaxt = "n", yaxt = "n", xlab = "",
         ylab = "peak / neighbouring\nfrequencies", main = "", font.main = 1)
    mtext(sprintf("%d Hz line noise per contact", hz), side = 3, line = 1.6, cex = 1.05)
    rect(min(which(amp2)) - 0.5, -1, max(which(amp2)) + 0.5, 5, col = "#F2F2F2", border = NA)
    axis(2, at = 0:3, labels = c("1x", "10x", "100x", "1000x"), las = 1, cex.axis = 0.85)
    abline(h = 0, lty = 2, col = "grey55"); abline(v = head(ends, -1) + 0.5, col = "grey80")
    axis(1, at = (starts + ends) / 2, labels = sh$values, tick = FALSE, line = -0.6, font = 2)
    for (k in names(cond)) { s <- L$condition == k; points(x[s], y[s], pch = 16, cex = 0.6, col = cond[k]) }
    mtext("amplifier group 1 (channels 1-62)", side = 3, at = mean(which(!amp2)), line = 0.3, cex = 0.8, col = "grey35")
    mtext("amplifier group 2 (channels 72-147, shaded)", side = 3, at = mean(which(amp2)), line = 0.3, cex = 0.8, col = "grey35")
  }
  par(fig = c(0, 1, 0, 1), oma = c(0, 0, 0, 0), mar = c(0, 0, 0, 0), new = TRUE); plot.new()
  legend("bottom", legend = lab_cond[names(cond)], col = cond, pch = 16, ncol = 2, bty = "n", cex = 0.85, inset = 0.005, text.width = c(0.25, 0.42))
}
cairo_pdf(file.path(dir, "line_noise_map.pdf"), 11, 6.8); draw_ln(); dev.off()
png(file.path(dir, "line_noise_map.png"), 1650, 1020, res = 150); draw_ln(); dev.off()

## Figure 3: bipolar spectral profile, O at top, every pair labelled
P <- read.csv(file.path(dir, "psd_bipolar.csv"), check.names = FALSE); f <- 2:200; M <- as.matrix(P[, -(1:2)])
P$shaft <- factor(P$shaft, levels = shaft_order); o <- order(P$shaft, as.integer(sub("^[A-Z]+([0-9]+)-.*", "\\1", P$pair)))
P <- P[o, ]; M <- M[o, ]; Z <- scale(log10(M)); n <- nrow(M)
draw_prof <- function() {
  layout(matrix(1:2, 1), widths = c(6, 0.7)); par(mar = c(4.4, 5.2, 3.2, 4.2))
  zl <- c(-2.5, 2.5); Zc <- pmin(pmax(Z, zl[1]), zl[2]); pal <- colorRampPalette(c("#2166AC", "#F7F7F7", "#B2182B"))(101)
  image(f, seq_len(n), t(Zc[n:1, ]), col = pal, zlim = zl, log = "x", xlab = "Frequency (Hz)", ylab = "", yaxt = "n", xaxt = "n",
        main = "NM27 bipolar pairs: relative power\n(z-scored across pairs at each frequency)", font.main = 1, cex.main = 1)
  axis(1, at = c(2, 4, 8, 16, 30, 60, 100, 200))
  abline(v = c(4, 8, 13, 30, 70), col = "grey40", lty = 3, lwd = 0.6)
  mtext(c("δ", "θ", "α", "β", "γ", "high γ"), side = 3, at = c(2.8, 5.7, 10.2, 20, 46, 120), line = 0.1, cex = 0.75, col = "grey30")
  sh <- rle(as.character(P$shaft)); ends <- cumsum(sh$lengths); starts <- c(1, head(ends, -1) + 1)
  yy <- function(i) n + 1 - i
  abline(h = yy(head(ends, -1)) - 0.5, col = "black", lwd = 0.9)
  axis(2, at = yy((starts + ends) / 2), labels = sh$values, las = 1, tick = FALSE, font = 2, cex.axis = 1.1)
  axis(4, at = yy(seq_len(n)), labels = P$pair, las = 1, cex.axis = 0.33, tick = FALSE, line = -0.8)
  par(mar = c(4.4, 0.3, 3.2, 2.6))
  image(1, seq(zl[1], zl[2], length.out = 101), t(seq(zl[1], zl[2], length.out = 101)), col = pal, xaxt = "n", yaxt = "n", xlab = "", ylab = "")
  axis(4, las = 1, cex.axis = 0.8); mtext("z", side = 3, line = 0.4)
}
cairo_pdf(file.path(dir, "spectral_profile_bipolar.pdf"), 9, 11); draw_prof(); dev.off()
png(file.path(dir, "spectral_profile_bipolar.png"), 1350, 1650, res = 150); draw_prof(); dev.off()
cat("redrawn\n")
