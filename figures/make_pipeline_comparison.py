#!/usr/bin/env python3
"""Side-by-side diagram: Bunyamin et al. 2026 (VBM) pipeline vs this project's (SBM) pipeline.

Writes fig_pipeline_comparison.png into the folder given as the first argument (default: current folder).
Bunyamin steps are paraphrased from the paper's Methods (Epilepsia 2026;67:775-790, sections 2.1-2.5).
"""
import os, sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, FancyArrowPatch

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
BLUE, ORANGE, GREY = "#2a78d6", "#eb6834", "#8a8984"
INK, INK2, MUTED = "#0b0b0b", "#52514e", "#8a8984"
plt.rcParams.update({"font.family": ["Helvetica", "DejaVu Sans"], "text.color": INK, "savefig.dpi": 200, "savefig.bbox": "tight",
                     "figure.facecolor": "white"})

COLS = ["Inputs", "Structural measure", "Space", "Value at each contact", "Contact labels", "Model"]
BUN = [
    "Pre-implant 3T T1\n+ 51 control T1s\nPost-implant CT",
    "VBM (CAT12)\nsegment gray matter\n= gray-matter volume",
    "Warp to MNI (DARTEL)\n8 mm 3D smoothing\npatient vs controls\n= t-map",
    "t-map warped back;\nread at bipolar midpoints\n(entry–target line,\nmanual anatomy)",
    "EZ = contacts proposed\nfor ablation\nIrritative = top 10%\n(spikes, FR, HFO×spikes)",
    "Mixed-effects\nlogistic regression\n+ AUC",
]
OURS = [
    ("Pre-implant T1\nPost-implant CT\nEDF (needs NREM)", "done"),
    ("SBM (FreeSurfer)\nwhite + pial surfaces\n= cortical thickness", "done"),
    ("Native space\nCT→T1 (ANTs, YAEL)\nT1→MNI for display", "done"),
    ("Contacts on CT metal\n(YAEL; FieldTrip check)\n5 mm geodesic disc\n+ eligibility rules", "partial"),
    ("SOZ contacts (clinical)\nContinuous spike rate\nper contact (NREM)", "todo"),
    ("Mixed-effects:\nthickness ~\nspike rate, SOZ;\nmesial: volumes", "todo"),
]
STATUS = {"done": ("● run on NM27", BLUE), "partial": ("◐ 4 of 9 shafts", BLUE), "todo": ("○ not started", GREY)}

fig, ax = plt.subplots(figsize=(16.4, 7.0)); ax.set_xlim(0, 16.4); ax.set_ylim(0.45, 7.6); ax.axis("off")
ax.text(0.2, 7.4, "Same question, two pipelines: volume blurred in template space vs thickness on the native surface",
        fontsize=16, fontweight="bold", va="top")
x0, w, gap = 2.15, 2.1, 0.22
xs = [x0 + i * (w + gap) for i in range(6)]
for x, c in zip(xs, COLS):
    ax.text(x + w / 2, 6.75, c, ha="center", va="center", fontsize=11.5, fontweight="bold", color=INK2)


def lane(y, h, items, fc, ec, label, sub):
    ax.text(0.2, y + h / 2 + 0.18, label, fontsize=13, fontweight="bold", color=ec, va="center")
    ax.text(0.2, y + h / 2 - 0.2, sub, fontsize=10, color=INK2, va="center")
    for i, (x, it) in enumerate(zip(xs, items)):
        txt = it[0] if isinstance(it, tuple) else it
        ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0,rounding_size=0.1", fc=fc, ec=ec, lw=1.3))
        ax.text(x + w / 2, y + h / 2 + (0.12 if isinstance(it, tuple) else 0), txt, ha="center", va="center",
                fontsize=10.5, color=INK, linespacing=1.3)
        if isinstance(it, tuple):
            s, col = STATUS[it[1]]
            ax.text(x + w / 2, y + 0.2, s, ha="center", va="center", fontsize=9.5, color=col, fontweight="bold",
                    fontfamily="DejaVu Sans")
        if i < 5:
            ax.add_patch(FancyArrowPatch((x + w + 0.02, y + h / 2), (x + w + gap - 0.02, y + h / 2), arrowstyle="-|>",
                                         mutation_scale=11, color=MUTED, lw=1.1))


lane(4.3, 2.1, BUN, "#f4f3f0", GREY, "Bunyamin 2026", "VBM, 50 patients")
lane(1.2, 2.35, OURS, "#e8f1fb", BLUE, "This project", "SBM, NM27 so far")

# what changes between the lanes, under the columns where it matters
notes = {1: "volume → thickness", 2: "template + blur →\nnative surface", 3: "midpoint value →\n5 mm along the sheet",
         4: "binary top 10% →\ncontinuous rate"}
for i, t in notes.items():
    ax.text(xs[i] + w / 2, 3.86, t, ha="center", va="center", fontsize=9.5, color=ORANGE, fontweight="bold",
            linespacing=1.1)
ax.text(0.2, 0.75, "Orange = the change from Bunyamin's design.  Status markers are for NM27 and are sanity checks "
        "(implant sheet pending).", fontsize=10, color=INK2)
fig.text(0.01, 0.03, "Bunyamin et al., Epilepsia 2026;67:775–790 (Methods §2.1–2.5), paraphrased.", fontsize=8.5,
         color=MUTED)
fig.savefig(os.path.join(OUT, "fig_pipeline_comparison.png")); plt.close(fig)
print("wrote", os.path.join(OUT, "fig_pipeline_comparison.png"))
