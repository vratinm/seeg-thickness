#!/usr/bin/env python3
"""Two explanatory diagrams for presenting Bunyamin et al. 2026 (Epilepsia 67:775-790).

  fig_diag_ez_vs_irritative.png    epileptogenic zone vs irritative zone: concept + how each is measured
  fig_diag_lesion_level.png        the paper's lesion-level analysis as a tree (Tables 2 and 3 numbers)
Run with RAVE's Python:
  ~/Library/r-rpymat/miniconda/envs/rpymat-conda-env/bin/python make_zone_diagrams.py
"""
import os
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Ellipse, FancyBboxPatch, FancyArrowPatch

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "figures")
BLUE, ORANGE, GREY = "#2a78d6", "#eb6834", "#8a8984"
INK, INK2, MUTED = "#0b0b0b", "#52514e", "#8a8984"
plt.rcParams.update({"font.family": "Helvetica", "text.color": INK, "savefig.dpi": 200, "savefig.bbox": "tight",
                     "figure.facecolor": "white"})
SRC = "Bunyamin et al., Epilepsia 2026;67:775–790"


def box(ax, x, y, w, h, fc, ec, lw=1.2):
    ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0,rounding_size=0.12", fc=fc, ec=ec, lw=lw))


# ---------------------------------------------------------------- 1. EZ vs irritative zone
fig, ax = plt.subplots(figsize=(13, 6.2)); ax.set_xlim(0, 13); ax.set_ylim(0, 6.2); ax.axis("off")
ax.text(0.2, 5.95, "The irritative zone is larger than the epileptogenic zone and only partly overlaps it",
        fontsize=16, fontweight="bold", va="top")
# schematic patch of cortex: irritative (large), EZ (smaller, mostly inside), MRI lesion (dashed, may or may not match EZ)
ax.add_patch(Ellipse((3.3, 2.75), 5.6, 3.9, fc=ORANGE, alpha=0.14, ec=ORANGE, lw=2))
ax.add_patch(Ellipse((3.75, 2.55), 2.5, 1.8, fc=BLUE, alpha=0.20, ec=BLUE, lw=2))
ax.add_patch(Ellipse((4.75, 2.25), 1.5, 1.1, fc="none", ec=INK2, lw=1.4, ls=(0, (4, 3))))
ax.text(1.0, 4.35, "Irritative zone", fontsize=13.5, fontweight="bold", color=ORANGE)
ax.text(1.0, 4.05, "generates interictal spikes and HFOs", fontsize=11, color=INK2)
ax.text(3.35, 3.0, "Epileptogenic\nzone (EZ)", fontsize=12.5, fontweight="bold", color=BLUE, ha="center", va="center",
        linespacing=1.1)
ax.text(5.65, 1.55, "MRI lesion\n(if visible)", fontsize=10.5, color=INK2, ha="left", va="center", linespacing=1.1)
ax.text(0.5, 0.35, "Schematic, not to scale. The EZ is where seizures are generated;\nremoving or ablating it is meant "
        "to stop them. It can sit inside,\naround or apart from a visible lesion.", fontsize=9.5, color=MUTED, va="center")

# how each zone is measured: paper vs this project
x0, w = 6.9, 5.9
box(ax, x0, 3.05, w, 2.35, "#e8f1fb", BLUE)
ax.text(x0 + 0.25, 5.15, "Epileptogenic zone: how it is measured", fontsize=12.5, fontweight="bold", color=BLUE, va="top")
ax.text(x0 + 0.25, 4.62, "Bunyamin:", fontsize=11, fontweight="bold", va="top")
ax.text(x0 + 1.45, 4.62, "contacts proposed for RF thermocoagulation\n(team consensus: ictal, interictal and\n"
        "stimulation data)", fontsize=11, color=INK2, va="top", linespacing=1.25)
ax.text(x0 + 0.25, 3.6, "Ours:", fontsize=11, fontweight="bold", va="top")
ax.text(x0 + 1.45, 3.6, "seizure-onset-zone contacts (clinical labels,\nnot yet obtained)", fontsize=11, color=INK2, va="top",
        linespacing=1.25)
box(ax, x0, 0.35, w, 2.45, "#fdf0ea", ORANGE)
ax.text(x0 + 0.25, 2.55, "Irritative zone: how it is measured", fontsize=12.5, fontweight="bold", color=ORANGE, va="top")
ax.text(x0 + 0.25, 2.02, "Bunyamin:", fontsize=11, fontweight="bold", va="top")
ax.text(x0 + 1.45, 2.02, "each patient's top 10% of contacts for spikes,\nfast ripples or HFO×spikes (20 min NREM 3,\n"
        "automated detector): yes / no", fontsize=11, color=INK2, va="top", linespacing=1.25)
ax.text(x0 + 0.25, 0.95, "Ours:", fontsize=11, fontweight="bold", va="top")
ax.text(x0 + 1.45, 0.95, "continuous spike rate per contact\n(NREM sleep)", fontsize=11, color=INK2, va="top")
fig.text(0.01, -0.01, f"Definitions and measures: {SRC} (Methods, Discussion). The overlap between zones is usually modest.",
         fontsize=8.5, color=MUTED)
fig.savefig(os.path.join(OUT, "fig_diag_ez_vs_irritative.png")); plt.close(fig)

# ---------------------------------------------------------------- 2. lesion-level analysis tree
fig, ax = plt.subplots(figsize=(13, 6.3)); ax.set_xlim(0, 13); ax.set_ylim(0.2, 6.5); ax.axis("off")
ax.text(0.2, 6.45, "Lesion-level analysis: the volume–EZ link lives inside visible lesions", fontsize=16,
        fontweight="bold", va="top")
ax.text(0.2, 5.95, "Each box: does more gray-matter volume at a contact raise the odds it is EZ?  OR per unit GMV t-score "
        "(95% CI), AUC.  Blue = significant (FDR p < .05), grey = not.", fontsize=10.5, color=INK2, va="top")


def node(cx, cy, w, h, title, sub, stat, sig):
    col = BLUE if sig else GREY
    box(ax, cx - w / 2, cy - h / 2, w, h, "#e8f1fb" if sig else "#f4f3f0", col, lw=1.6 if sig else 1.1)
    ax.text(cx, cy + h / 2 - 0.22, title, ha="center", va="top", fontsize=12.5, fontweight="bold")
    ax.text(cx, cy + h / 2 - 0.55, sub, ha="center", va="top", fontsize=10, color=INK2)
    ax.text(cx, cy - h / 2 + 0.2, stat, ha="center", va="bottom", fontsize=11.5, fontweight="bold", color=col)


def link(x1, y1, x2, y2):
    ax.add_patch(FancyArrowPatch((x1, y1), (x2, y2), arrowstyle="-|>", mutation_scale=12, color=MUTED, lw=1.2,
                                 connectionstyle="arc3,rad=0"))


W, H = 3.1, 1.25
node(2.0, 4.6, W, H, "All patients", "46 patients · 4,891 contacts", "OR 1.21 (1.11–1.31) · AUC .77", True)
node(6.5, 4.6, W, H, "MRI-positive", "12 patients · 1,196 contacts", "OR 1.45 (1.28–1.64) · AUC .80", True)
node(6.5, 2.35, W, H, "MRI-negative", "34 patients · 3,695 contacts", "OR 1.04 (0.92–1.17) · n.s.", False)
node(11.0, 4.6, W, H, "Inside the lesion", "169 contacts · 54% are EZ", "OR 1.50 (1.19–1.89) · AUC .84", True)
node(11.0, 2.35, W, H, "Outside the lesion", "1,027 contacts · 11% are EZ", "OR 0.98 (0.78–1.24) · n.s.", False)
link(2.0 + W / 2, 4.6, 6.5 - W / 2, 4.6)
link(2.0 + W / 2 - 0.4, 4.6 - H / 2, 6.5 - W / 2, 2.35)
link(6.5 + W / 2, 4.6, 11.0 - W / 2, 4.6)
link(6.5 + W / 2 - 0.4, 4.6 - H / 2, 11.0 - W / 2, 2.35)
ax.text(4.25, 4.72, "split by MRI", ha="center", fontsize=9.5, color=MUTED)
ax.text(8.75, 4.72, "split by lesion", ha="center", fontsize=9.5, color=MUTED)
ax.text(0.2, 0.95, "Inside-lesion contacts by pathology: heterotopia (PVNH) 55.6%, polymicrogyria 24.9%, "
        "mesial temporal sclerosis 18.3%, hypothalamic hamartoma 1.2%.", fontsize=10.5, color=INK2)
ax.text(0.2, 0.5, "Lesion boundaries judged by one researcher with two epileptologists. The location-level analysis "
        "(mesial vs neocortex) is a separate split.", fontsize=10.5, color=INK2)
fig.text(0.01, -0.01, f"Numbers: {SRC}, Tables 2 and 3 and Results §3.2.1. Re-drawn.", fontsize=8.5, color=MUTED)
fig.savefig(os.path.join(OUT, "fig_diag_lesion_level.png")); plt.close(fig)
print("wrote fig_diag_ez_vs_irritative.png, fig_diag_lesion_level.png")
