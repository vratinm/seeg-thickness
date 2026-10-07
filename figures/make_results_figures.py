#!/usr/bin/env python3
"""Plain results figures for the NM27 show-and-tell (sanity check: implant sheet pending).

  fig_res_thickness_by_region.png  5 mm disc thickness at eligible YAEL contacts, by Desikan region,
                                   with the region's whole-parcel mean (m4) for reference
  fig_res_shaft_profiles.png       thickness along each of the 9 shafts, contact 1 = deep end
  fig_res_method_comparison.png    nearest vertex / Gaussian / parcel mean vs the 5 mm disc, same contacts
Run with RAVE's Python:
  ~/Library/r-rpymat/miniconda/envs/rpymat-conda-env/bin/python make_results_figures.py
"""
import os, glob
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "figures")
THK = sorted(glob.glob(os.path.join(HERE, "..", "thickness_local", "outputs", "thickness_YAEL_*")))[-1]
Y = pd.read_csv(os.path.join(THK, "YAEL_contact_thickness_UNVERIFIED.csv"))
A = pd.read_csv(os.path.join(OUT, "all9_shafts_contacts_SANITYCHECK.csv"))
for d in (Y, A):
    d["eligible"] = d["eligible"].astype(str).str.lower().isin(["1", "true"])
plt.rcParams.update({"font.size": 11, "savefig.dpi": 180, "savefig.bbox": "tight"})
NOTE = "NM27, YAEL contacts · sanity check (implant sheet pending)"

# ---------------------------------------------------------------- thickness by region
E = Y[Y.eligible].copy()
order = E.groupby("parcel").m2_geodesic_disc.median().sort_values().index
fig, ax = plt.subplots(figsize=(8, 4.6))
for i, p in enumerate(order):
    v = E.loc[E.parcel == p, "m2_geodesic_disc"].values
    ax.scatter(np.full(len(v), i) + np.linspace(-0.12, 0.12, len(v)), v, s=30, color="C0", zorder=3)
    ax.plot([i - 0.3, i + 0.3], [E.loc[E.parcel == p, "m4_parcel"].iloc[0]] * 2, color="k", lw=1.5, zorder=2)
    ax.text(i, 1.85, f"n={len(v)}", ha="center", fontsize=9, color="0.4")
NAMES = {"superiortemporal": "superior temporal", "middletemporal": "middle temporal", "inferiortemporal": "inferior temporal",
         "transversetemporal": "Heschl's", "parahippocampal": "parahippocampal", "fusiform": "fusiform", "insula": "insula"}
ax.set_xticks(range(len(order))); ax.set_xticklabels([NAMES.get(p, p) for p in order], rotation=20, ha="right")
ax.set_ylim(1.75, 3.9); ax.set_ylabel("thickness (mm)")
ax.set_title(f"5 mm disc thickness at {len(E)} eligible contacts (dots) vs whole-region mean (line)")
ax.grid(axis="y", alpha=0.3)
fig.text(0.01, -0.14, NOTE, fontsize=8, color="0.4")
fig.savefig(os.path.join(OUT, "fig_res_thickness_by_region.png")); plt.close(fig)

# ---------------------------------------------------------------- profiles along shafts
fig, axes = plt.subplots(3, 3, figsize=(11, 7.2), sharey=True)
for k, ax in enumerate(axes.flat, start=1):
    S = A[A.shaft_id == k].reset_index(drop=True)
    n = np.arange(1, len(S) + 1)
    e = S.eligible.values
    ax.plot(n[e], S.m2_geodesic_disc[e], "o", color="C0", ms=5)
    ax.plot(n[~e], np.full((~e).sum(), 1.85), "x", color="0.55", ms=5)
    src = "YAEL" if S.source.iloc[0] == "YAEL placed" else "CT-detected, approx."
    ax.set_title(f"shaft {k} ({src})", fontsize=10)
    ax.set_xlim(0, 14); ax.set_ylim(1.7, 3.9); ax.grid(alpha=0.3)
    if k > 6: ax.set_xlabel("contact (1 = deep end)")
    if k % 3 == 1: ax.set_ylabel("thickness (mm)")
fig.suptitle(f"Thickness along each shaft: {A.eligible.sum()} of {len(A)} contacts usable (x = no usable value)", y=1.0)
fig.tight_layout()
fig.text(0.01, -0.02, "NM27 · shaft IDs 1–9 front to back (names pending implant sheet) · CT-detected rows: positions "
         "spaced evenly from the deep end, not reviewed · sanity check", fontsize=8, color="0.4")
fig.savefig(os.path.join(OUT, "fig_res_shaft_profiles.png")); plt.close(fig)

# ---------------------------------------------------------------- method comparison
meths = [("m1_nearest_pial", "nearest vertex"), ("m3_gauss", "Gaussian (σ 2.5 mm)"), ("m4_parcel", "parcel mean")]
fig, axes = plt.subplots(1, 3, figsize=(11, 3.9), sharey=True)
for ax, (c, name) in zip(axes, meths):
    x, y = E.m2_geodesic_disc, E[c]
    ax.plot([1.5, 4], [1.5, 4], color="0.7", lw=1)
    ax.scatter(x, y, s=22, color="C0")
    d = (y - x).abs()
    ax.set_title(f"{name}\nr = {x.corr(y):.2f}, median |diff| {d.median():.2f} mm, max {d.max():.2f}", fontsize=10)
    ax.set_xlim(1.5, 4); ax.set_ylim(1.2, 4.2); ax.set_xlabel("5 mm disc (mm)"); ax.grid(alpha=0.3)
axes[0].set_ylabel("other method (mm)")
fig.tight_layout()
fig.text(0.01, -0.04, f"Same {len(E)} eligible contacts. " + NOTE, fontsize=8, color="0.4")
fig.savefig(os.path.join(OUT, "fig_res_method_comparison.png")); plt.close(fig)

print("eligible", len(E), "median m2", round(E.m2_geodesic_disc.median(), 2),
      "range", round(E.m2_geodesic_disc.min(), 2), round(E.m2_geodesic_disc.max(), 2))
for c, name in meths:
    d = (E[c] - E.m2_geodesic_disc).abs()
    print(name, "r", round(E.m2_geodesic_disc.corr(E[c]), 2), "n", E[c].notna().sum(), "median", round(d.median(), 2), "max", round(d.max(), 2))
print("all9 usable", A.eligible.sum(), "/", len(A))
print(E.groupby("parcel").m2_geodesic_disc.agg(["count", "median"]).round(2))
