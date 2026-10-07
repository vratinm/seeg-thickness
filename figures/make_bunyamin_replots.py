#!/usr/bin/env python3
"""Re-plots of Bunyamin et al. 2026 (Epilepsia 67:775-790) published numbers, for presenting the paper.

  fig_bunyamin_ez_by_location.png   Tables 2 and 3: GMV vs epileptogenic-zone contacts, by location and MRI status
  fig_bunyamin_irritative.png       Table 4: GMV vs top-10% spikes / fast ripples / HFO*spikes contacts

Numbers are typed from the tables (OR, 95% CI, FDR-corrected p, AUC). Filled marker = FDR p < .05 as marked
by the paper's asterisks; CIs are as reported. Run with RAVE's Python:
  ~/Library/r-rpymat/miniconda/envs/rpymat-conda-env/bin/python make_bunyamin_replots.py
"""
import os
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "figures"); os.makedirs(OUT, exist_ok=True)
BLUE, ORANGE = "#2a78d6", "#eb6834"
INK, INK2, MUTED, GRID, NEUTRAL = "#0b0b0b", "#52514e", "#8a8984", "#e6e5e1", "#c9c8c3"
plt.rcParams.update({
    "font.family": "Helvetica", "font.size": 11, "text.color": INK, "axes.labelcolor": INK2,
    "axes.edgecolor": NEUTRAL, "xtick.color": INK2, "ytick.color": INK2, "axes.linewidth": 0.8,
    "axes.spines.top": False, "axes.spines.right": False, "axes.spines.left": False,
    "savefig.dpi": 200, "savefig.bbox": "tight", "figure.facecolor": "white",
})
TICKS = [0.25, 0.5, 1, 2]
SRC = "Data: Bunyamin et al., Epilepsia 2026;67:775–790"

# (group, row label, OR, lo, hi, significant, AUC)
EZ = [
    ("All contacts", "whole cohort", 1.21, 1.11, 1.31, True, .77),
    ("All contacts", "MRI-positive", 1.45, 1.28, 1.64, True, .80),
    ("All contacts", "MRI-negative", 1.04, .92, 1.17, False, .75),
    ("Mesial temporal", "whole cohort", .53, .33, .84, True, .92),
    ("Mesial temporal", "MRI-positive", .36, .18, .71, True, .91),
    ("Mesial temporal", "MRI-negative", .86, .45, 1.64, False, .93),
    ("Neocortex", "whole cohort", 1.32, 1.21, 1.44, True, .72),
    ("Neocortex", "MRI-positive", 1.66, 1.45, 1.90, True, .74),
    ("Neocortex", "MRI-negative", 1.07, .94, 1.21, False, .71),
    ("MRI-positive patients", "inside the lesion", 1.50, 1.19, 1.89, True, .84),
    ("MRI-positive patients", "outside the lesion", .98, .78, 1.24, False, .83),
]

# Table 4: group, label, then (OR, lo, hi, p, AUC) for spikes, fast ripples, HFO*spikes
IRR = [
    ("All contacts", "whole cohort", (.99, .91, 1.08, .895, .61), (.98, .90, 1.07, .810, .70), (.99, .91, 1.08, .938, .63)),
    ("All contacts", "MRI-positive", (1.07, .93, 1.24, .568, .66), (1.12, .98, 1.29, .252, .70), (.94, .80, 1.11, .683, .65)),
    ("All contacts", "MRI-negative", (.94, .84, 1.04, .416, .67), (.92, .83, 1.02, .252, .70), (1.02, .92, 1.12, .853, .64)),
    ("Mesial temporal", "whole cohort", (.84, .61, 1.14, .479, .82), (.78, .61, 1.00, .141, .75), (.83, .64, 1.09, .385, .76)),
    ("Mesial temporal", "MRI-positive", (.49, .28, .87, .055, .88), (.62, .41, .94, .081, .79), (.51, .30, .87, .053, .86)),
    ("Mesial temporal", "MRI-negative", (1.07, .71, 1.60, .083, .80), (.86, .63, 1.18, .583, .73), (1.07, .78, 1.48, .810, .74)),
    ("Neocortex", "whole cohort", (1.01, .91, 1.11, .938, .63), (1.02, .93, 1.11, .810, .65), (1.02, .93, 1.13, .810, .63)),
    ("Neocortex", "MRI-positive", (1.22, 1.05, 1.42, .040, .63), (1.27, 1.10, 1.47, .008, .62), (1.08, .91, 1.28, .599, .54)),
    ("Neocortex", "MRI-negative", (.91, .81, 1.02, .252, .63), (.92, .82, 1.02, .284, .65), (1.00, .89, 1.13, .950, .63)),
]


def positions(groups):
    """y positions top-down with a gap between groups; returns ys and header positions."""
    ys, heads, y, prev = [], [], 0.0, None
    for g in groups:
        if g != prev:
            if prev is not None: y += 0.7
            heads.append((g, y)); y += 0.85; prev = g
        ys.append(y); y += 1
    return np.array(ys), heads


def axis_style(ax, ymax, xlo=0.15, xhi=2.4):
    ax.set_xscale("log"); ax.set_xlim(xlo, xhi); ax.set_ylim(ymax + 0.6, -0.6)
    ax.set_xticks(TICKS); ax.set_xticklabels([str(t) for t in TICKS]); ax.minorticks_off()
    ax.axvline(1, color=INK, lw=1.0, zorder=1)
    for t in TICKS:
        if t != 1: ax.axvline(t, color=GRID, lw=0.8, zorder=0)
    ax.set_yticks([]); ax.tick_params(axis="x", length=3)


def point(ax, y, o, lo, hi, sig, col, s=110):
    ax.plot([lo, hi], [y, y], color=col, lw=2.2, solid_capstyle="round", zorder=2)
    ax.scatter([o], [y], s=s, color=col if sig else "white", edgecolor=col, linewidth=2, zorder=3)


# ---------------------------------------------------------------- EZ by location
def ez_by_location():
    ys, heads = positions([r[0] for r in EZ])
    fig, ax = plt.subplots(figsize=(10.5, 6.6))
    axis_style(ax, ys.max())
    for (g, lab, o, lo, hi, sig, auc), y in zip(EZ, ys):
        point(ax, y, o, lo, hi, sig, BLUE)
        ax.text(0.135, y, lab, ha="right", va="center", fontsize=12, color=INK2)
        ax.text(2.75, y, f"{o:.2f} ({lo:.2f}–{hi:.2f})", va="center", fontsize=11, color=INK2)
        ax.text(4.9, y, f"{auc:.2f}", va="center", fontsize=11, color=INK2)
    for g, y in heads:
        ax.text(0.135, y, g, ha="right", va="center", fontsize=12.5, fontweight="bold", color=INK)
    ax.text(2.75, -0.55, "OR (95% CI)", fontsize=11, fontweight="bold", color=INK2, va="center")
    ax.text(4.9, -0.55, "AUC", fontsize=11, fontweight="bold", color=INK2, va="center")
    ax.annotate("", xy=(0.4, ys.max() + 2.05), xytext=(0.9, ys.max() + 2.05), annotation_clip=False,
                arrowprops=dict(arrowstyle="->", color=MUTED, lw=1))
    ax.annotate("", xy=(2.2, ys.max() + 2.05), xytext=(1.12, ys.max() + 2.05), annotation_clip=False,
                arrowprops=dict(arrowstyle="->", color=MUTED, lw=1))
    ax.text(0.4, ys.max() + 2.05, "less GMV at EZ  ", ha="right", va="center", fontsize=10, color=MUTED)
    ax.text(2.2, ys.max() + 2.05, "  more GMV at EZ", ha="left", va="center", fontsize=10, color=MUTED)
    ax.set_xlabel("Odds ratio for an epileptogenic-zone contact, per unit GMV difference (log scale)", labelpad=40)
    fig.text(0.01, -0.08, f"{SRC}, Tables 2 and 3. Filled = significant after FDR correction. Re-plotted.",
             fontsize=8.5, color=MUTED)
    fig.savefig(os.path.join(OUT, "fig_bunyamin_ez_by_location.png")); plt.close(fig)


# ---------------------------------------------------------------- irritative zone, small multiples
def irritative():
    ys, heads = positions([r[0] for r in IRR])
    fig, axes = plt.subplots(1, 3, figsize=(14, 6.4), sharey=True)
    names = ["Top 10% spikes", "Top 10% fast ripples", "Top 10% HFO × spikes"]
    for k, ax in enumerate(axes):
        axis_style(ax, ys.max(), xlo=0.22, xhi=2.2)
        ax.set_title(names[k], loc="left", fontsize=13, fontweight="bold", pad=10)
        for row, y in zip(IRR, ys):
            o, lo, hi, p, auc = row[2 + k]
            point(ax, y, o, lo, hi, p < .05, ORANGE, s=80)
        if k == 1: ax.set_xlabel("Odds ratio per unit GMV difference (log scale)")
    for (g, lab, *_), y in zip(IRR, ys):
        axes[0].text(0.2, y, lab, ha="right", va="center", fontsize=11.5, color=INK2)
    for g, y in heads:
        axes[0].text(0.2, y, g, ha="right", va="center", fontsize=12, fontweight="bold", color=INK)
    fig.tight_layout(w_pad=2.5)
    fig.text(0.01, -0.03, f"{SRC}, Table 4. Filled = significant after FDR correction (neocortex, MRI-positive: "
             "spikes p = .040, fast ripples p = .008; AUC .63 and .62). CIs as reported. Re-plotted.",
             fontsize=8.5, color=MUTED)
    fig.savefig(os.path.join(OUT, "fig_bunyamin_irritative.png")); plt.close(fig)


if __name__ == "__main__":
    ez_by_location(); irritative()
    print("wrote fig_bunyamin_ez_by_location.png, fig_bunyamin_irritative.png")
