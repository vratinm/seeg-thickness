#!/usr/bin/env python3
"""Bunyamin et al. 2026 vs this project: design-comparison table as a figure (for the 2026-10-07 deck).

Bunyamin entries are paraphrased from the paper's Methods (Epilepsia 2026;67:775-790, sections 2.1-2.4).
The status column states what exists for NM27 today; NM27 values are sanity-check (implant sheet pending).
Run with RAVE's Python:
  ~/Library/r-rpymat/miniconda/envs/rpymat-conda-env/bin/python make_bunyamin_comparison.py
"""
import os
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "figures"); os.makedirs(OUT, exist_ok=True)

BLUE, ORANGE = "#2a78d6", "#eb6834"
INK, INK2, MUTED, GRID, NEUTRAL = "#0b0b0b", "#52514e", "#8a8984", "#e6e5e1", "#c9c8c3"
BLUE_TINT, GREY_TINT = "#e8f1fb", "#f4f3f0"
plt.rcParams.update({"font.family": "Helvetica", "text.color": INK, "figure.facecolor": "white"})

# (dimension, Bunyamin 2026, this project, status kind, status text)
ROWS = [
    ("What is measured",
     "Gray-matter volume (VBM, CAT12)\nmixes thickness, surface area, folding",
     "Cortical thickness (FreeSurfer)\none component of volume",
     "done", "Built · run on NM27"),
    ("How the value is read\nat a contact",
     "Template (MNI) space, 8 mm FWHM\nsmoothing, value interpolated at contact",
     "Native space, 5 mm geodesic disc\nalong the cortical surface",
     "done", "Synthetic test: error 0.00 vs\n0.09 mm for straight-line"),
    ("Contact positions",
     "Midpoints along entry–target line;\nanatomy by manual visual inspection",
     "Contacts on CT metal (YAEL),\ncross-checked with FieldTrip",
     "partial", "46 contacts, 4 of 9 shafts;\nmedian 1.7 mm between methods"),
    ("Spiking measure",
     "Top 10% of contacts vs rest\n(20 min NREM 3, automated detector)",
     "Continuous spike rate per contact",
     "planned", "Needs montage sheet\nand NREM recordings"),
    ("Mesial vs neocortex",
     "Pooled in main model; subgroup\neffects point in opposite directions",
     "Neocortex: thickness. Mesial: a\nvolume measure (thickness undefined)",
     "partial", "Eligibility rules built;\nmesial measure not chosen"),
    ("Reference for\n“abnormal”",
     "Each patient vs 51 matched\ncontrols (voxel-wise t-map)",
     "Normative thickness dataset",
     "planned", "Dataset not yet chosen"),
]
STATUS = {"done": ("●", BLUE), "partial": ("◐", BLUE), "planned": ("○", MUTED)}

W, H = 15.0, 7.95
fig = plt.figure(figsize=(W, H))
ax = fig.add_axes([0, 0, 1, 1]); ax.set_xlim(0, W); ax.set_ylim(H, 0); ax.axis("off")

x_dim, x_b, x_p, x_s, x_end = 0.35, 3.05, 7.25, 11.45, 14.65
top, head_h, row_h = 0.2, 0.62, 1.08

# no in-figure title: the slide carries it
# column panels (tinted backgrounds behind the two design columns)
body_h = head_h + row_h * len(ROWS)
ax.add_patch(FancyBboxPatch((x_b - 0.12, top), x_p - x_b - 0.12, body_h, boxstyle="round,pad=0,rounding_size=0.12",
                            fc=GREY_TINT, ec="none"))
ax.add_patch(FancyBboxPatch((x_p - 0.12, top), x_s - x_p - 0.12, body_h, boxstyle="round,pad=0,rounding_size=0.12",
                            fc=BLUE_TINT, ec="none"))
hy = top + head_h / 2
ax.text(x_b, hy, "Bunyamin et al. 2026", fontsize=15, fontweight="bold", color=INK2, va="center")
ax.text(x_p, hy, "This project", fontsize=15, fontweight="bold", color=BLUE, va="center")
ax.text(x_s, hy, "Status for NM27 today", fontsize=15, fontweight="bold", color=INK2, va="center")

for i, (dim, b, p, kind, st) in enumerate(ROWS):
    y0 = top + head_h + i * row_h; yc = y0 + row_h / 2
    ax.plot([x_dim, x_end], [y0, y0], color=GRID if i else NEUTRAL, lw=1.0, zorder=0)
    ax.text(x_dim, yc, dim, fontsize=13.5, fontweight="bold", color=INK, va="center", linespacing=1.15)
    ax.text(x_b, yc, b, fontsize=12.5, color=INK2, va="center", linespacing=1.3)
    ax.text(x_p, yc, p, fontsize=12.5, color=INK, va="center", linespacing=1.3)
    sym, col = STATUS[kind]
    ax.text(x_s, yc, sym, fontsize=17, color=col, va="center", fontfamily="DejaVu Sans")
    ax.text(x_s + 0.42, yc, st, fontsize=12, color=INK2, va="center", linespacing=1.3)
yb = top + body_h
ax.plot([x_dim, x_end], [yb, yb], color=NEUTRAL, lw=1.0)

# legend for the status symbols (symbol + word, never colour alone)
ly = yb + 0.38
for j, (kind, word) in enumerate([("done", "built and tested"), ("partial", "partly done"), ("planned", "planned")]):
    sym, col = STATUS[kind]; lx = x_s - 0.6 + (0, 1.7, 2.9)[j]
    ax.text(lx, ly, sym, fontsize=13, color=col, va="center", fontfamily="DejaVu Sans")
    ax.text(lx + 0.3, ly, word, fontsize=10.5, color=INK2, va="center")
ax.text(x_dim, ly, "Bunyamin et al., Epilepsia 2026;67:775–790 (Methods §2.1–2.4), paraphrased. "
        "NM27 values are sanity checks (implant sheet pending).",
        fontsize=9.5, color=MUTED, va="center")

fig.savefig(os.path.join(OUT, "fig_bunyamin_vs_this_project.png"), dpi=220)
print("wrote", os.path.join(OUT, "fig_bunyamin_vs_this_project.png"))
