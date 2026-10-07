#!/usr/bin/env python3
"""Figures for the NM27 pipeline presentation (2026-10-07). All data UNVERIFIED (implant sheet pending).

Writes PNGs to figures/:
  fig_method_agreement.png   FieldTrip vs YAEL: CT registration offset and SPM vs ANTs MNI difference
  fig_coverage.png           contacts per region, thickness-eligible vs not
  fig_temporal_thickness.png NM27 FreeSurfer temporal-lobe thickness, left vs right
  fig_surface_qc.png         white/pial surfaces over T1, coronal slices through the temporal lobes
Run with RAVE's Python (numpy, pandas, nibabel, matplotlib):
  ~/Library/r-rpymat/miniconda/envs/rpymat-conda-env/bin/python make_presentation_figures.py
"""
import os
import numpy as np
import pandas as pd
import nibabel as nib
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "figures"); os.makedirs(OUT, exist_ok=True)
FS = os.path.expanduser("~/rave_data/raw_dir/NM27/rave-imaging/fs")
COREG = os.path.expanduser("~/rave_data/raw_dir/NM27/rave-imaging/coregistration")
COV = os.path.join(HERE, "..", "coverage")
CONTACTS = os.path.join(COV, "inputs", "NM27_contacts_scannerRAS_UNVERIFIED.csv")       # FieldTrip (sanity check only), scanner RAS
YAEL_CONTACTS = os.path.join(COV, "inputs", "NM27_contacts_YAEL_tkrRAS_UNVERIFIED.csv")  # YAEL (primary), tkrRAS
THK = sorted(__import__("glob").glob(os.path.join(HERE, "..", "thickness_local", "outputs", "thickness_YAEL_*")))[-1]  # newest local thickness run
YAEL_VS_FT = os.path.expanduser("~/rave_data/raw_dir/NM27/yael_vs_fieldtrip_contacts_UNVERIFIED.csv")

# Reference palette (dataviz skill, light mode): series slots + text/grid tokens
BLUE, ORANGE, AQUA = "#2a78d6", "#eb6834", "#1baf7a"
INK, INK2, MUTED, GRID, NEUTRAL = "#0b0b0b", "#52514e", "#8a8984", "#e6e5e1", "#c9c8c3"
plt.rcParams.update({
    "font.family": "Helvetica", "font.size": 11, "text.color": INK, "axes.labelcolor": INK2,
    "axes.edgecolor": NEUTRAL, "xtick.color": INK2, "ytick.color": INK2, "axes.linewidth": 0.8,
    "axes.spines.top": False, "axes.spines.right": False, "savefig.dpi": 200, "savefig.bbox": "tight",
    "figure.facecolor": "white", "axes.facecolor": "white",
})


def note(fig):
    fig.text(0.01, -0.02, "NM27 · UNVERIFIED (shaft names/numbering pending implant sheet)", color=MUTED, fontsize=8)


# ---------------------------------------------------------------- 1. method agreement
def method_agreement():
    M = np.loadtxt(os.path.join(COREG, "CT_IJK_to_MR_RAS.txt"))        # YAEL/ANTs: CT voxel -> T1 scanner RAS
    A = np.asarray(nib.load(os.path.join(COREG, "CT_RAW.nii.gz")).dataobj).astype(float)
    P = pd.read_csv(CONTACTS)[["x", "y", "z"]].to_numpy()                # FieldTrip contacts, scanner RAS
    off = []
    for p in P:                                                        # distance to centre of nearest metal blob
        c = np.rint((np.linalg.inv(M) @ np.r_[p, 1])[:3]).astype(int)
        lo, hi = np.maximum(c - [6, 6, 3], 0), np.minimum(c + [7, 7, 4], A.shape)
        sub = A[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]]
        g = np.argwhere(sub > 0.5 * sub.max()) + lo
        ras = (M @ np.c_[g, np.ones(len(g))].T).T[:, :3]
        near = ras[np.linalg.norm(ras - p, axis=1) < 2.5]
        off.append(np.linalg.norm(near.mean(0) - p))
    off = np.array(off)
    loc = pd.read_csv(YAEL_VS_FT).dist_mm.to_numpy()                   # YAEL (primary) vs FieldTrip (sanity check)
    mni = pd.read_csv(os.path.expanduser("~/rave_data/raw_dir/NM27/fieldtrip_contacts_MNI_ANTs_vs_SPM_UNVERIFIED.csv")).diff_mm.to_numpy()

    fig, axes = plt.subplots(2, 1, figsize=(7.5, 3.6), sharex=True)
    rng = np.random.default_rng(0)
    for ax, vals, title in [
        (axes[0], loc, "Contact positions: YAEL (primary) vs FieldTrip (sanity check), same 46 contacts"),
        (axes[1], mni, "MNI normalization: YAEL/ANTs vs FieldTrip/SPM, same 46 contacts"),
    ]:
        y = rng.uniform(-0.25, 0.25, len(vals))
        ax.scatter(vals, y, s=34, color=BLUE, edgecolor="white", linewidth=1.2, zorder=3)
        med = np.median(vals)
        ax.axvline(med, color=INK, lw=1.5, zorder=4)
        ax.text(med + 0.06, 0.5, f"median {med:.1f} mm", ha="left", va="center", fontsize=10, color=INK)
        ax.set_ylim(-0.5, 0.75); ax.set_yticks([]); ax.spines["left"].set_visible(False)
        ax.set_title(title, loc="left", fontsize=11, color=INK2, pad=4)
        ax.grid(axis="x", color=GRID, lw=0.8); ax.set_axisbelow(True)
    axes[1].set_xlim(0, 5); axes[1].set_xlabel("Distance (mm), one dot per contact")
    fig.suptitle("YAEL localization agrees with the FieldTrip sanity check within ~2 mm", x=0.01, ha="left", fontsize=14, fontweight="bold")
    fig.tight_layout(); note(fig)
    fig.savefig(os.path.join(OUT, "fig_method_agreement.png")); plt.close(fig)
    return loc, mni


# ---------------------------------------------------------------- 2. coverage
def coverage():
    """Coverage from the thickness pipeline's eligibility (YAEL contacts, primary)."""
    T = pd.read_csv(os.path.join(THK, "YAEL_contact_thickness_UNVERIFIED.csv"))
    T["eligible"] = T.eligible.astype(str).str.lower().isin(["true", "1"])
    nice = {"middletemporal": "middle temporal", "superiortemporal": "superior temporal", "inferiortemporal": "inferior temporal",
            "transversetemporal": "Heschl's (transverse temporal)", "parahippocampal": "parahippocampal", "fusiform": "fusiform",
            "insula": "insula"}
    reason = {">4 mm from midthickness": "too far from cortex (>4 mm)", "anchor on medial wall": "nearest cortex is medial wall",
              "hippocampus/amygdala": "hippocampus / amygdala", "white matter >2 mm from white surface": "deep white matter (>2 mm)"}
    T["name"] = np.where(T.eligible, T.parcel.map(lambda r: nice.get(r, r)), T.exclusion_reason.map(lambda r: reason.get(r, r)))
    S = T.groupby("name").agg(n_contacts_total=("label", "size"), n_thickness_eligible=("eligible", "sum")).reset_index()
    S["not_elig"] = S.n_contacts_total - S.n_thickness_eligible
    S = S.sort_values(["n_thickness_eligible", "n_contacts_total"], ascending=[True, True])
    fig, ax = plt.subplots(figsize=(7.5, 3.9))
    y = np.arange(len(S))
    ax.barh(y, S.n_thickness_eligible, color=BLUE, height=0.62, label="thickness-eligible")
    ax.barh(y, S.not_elig, left=S.n_thickness_eligible, color=NEUTRAL, height=0.62,
            edgecolor="white", linewidth=2, label="no thickness value")
    for yi, (e, t) in enumerate(zip(S.n_thickness_eligible, S.n_contacts_total)):
        ax.text(t + 0.2, yi, str(t), va="center", fontsize=10, color=INK2)
    ax.set_yticks(y); ax.set_yticklabels(S.name)
    ax.set_xlabel("Contacts (left hemisphere)"); ax.grid(axis="x", color=GRID, lw=0.8); ax.set_axisbelow(True)
    ax.legend(frameon=False, loc="lower right")
    n_e, n = int(S.n_thickness_eligible.sum()), int(S.n_contacts_total.sum())
    ax.set_title(f"{n_e} of {n} YAEL contacts have a usable thickness value", loc="left", fontsize=14, fontweight="bold", pad=10)
    fig.tight_layout(); note(fig)
    fig.savefig(os.path.join(OUT, "fig_coverage.png")); plt.close(fig)
    return n_e, n


# ---------------------------------------------------------------- 3. temporal thickness L vs R
def read_stats(h):
    rows = {}
    for line in open(os.path.join(FS, "stats", f"{h}.aparc.stats")):
        if line.startswith("#") or not line.strip():
            continue
        p = line.split(); rows[p[0]] = float(p[4])                    # ThickAvg column
    return rows


def temporal_thickness():
    regions = ["temporalpole", "middletemporal", "superiortemporal", "entorhinal", "inferiortemporal",
               "bankssts", "parahippocampal", "transversetemporal", "fusiform"]
    names = {"temporalpole": "temporal pole", "middletemporal": "middle temporal", "superiortemporal": "superior temporal",
             "entorhinal": "entorhinal", "inferiortemporal": "inferior temporal", "bankssts": "banks of STS",
             "parahippocampal": "parahippocampal", "transversetemporal": "Heschl's (transverse)", "fusiform": "fusiform"}
    L, R = read_stats("lh"), read_stats("rh")
    regions = sorted(regions, key=lambda r: L[r])
    fig, ax = plt.subplots(figsize=(7.5, 3.9))
    y = np.arange(len(regions))
    for yi, r in enumerate(regions):
        ax.plot([L[r], R[r]], [yi, yi], color=NEUTRAL, lw=2, zorder=1)
    ax.scatter([L[r] for r in regions], y, s=70, color=BLUE, edgecolor="white", linewidth=2, zorder=3, label="left (implanted)")
    ax.scatter([R[r] for r in regions], y, s=70, color=ORANGE, edgecolor="white", linewidth=2, zorder=3, label="right")
    ax.set_yticks(y); ax.set_yticklabels([names[r] for r in regions])
    ax.set_xlabel("Mean cortical thickness (mm), FreeSurfer aparc"); ax.grid(axis="x", color=GRID, lw=0.8); ax.set_axisbelow(True)
    ax.legend(frameon=False, loc="lower right")
    ax.set_title("Thickest: temporal pole & lateral gyri · thinnest: Heschl's & ventral-mesial", loc="left",
                 fontsize=13, fontweight="bold", pad=10)
    fig.tight_layout()
    fig.text(0.01, -0.02, "NM27 · single patient, no normative comparison · entorhinal/temporal pole are FreeSurfer's least reliable regions",
             color=MUTED, fontsize=8)
    fig.savefig(os.path.join(OUT, "fig_temporal_thickness.png")); plt.close(fig)
    return L, R


# ---------------------------------------------------------------- 4. surface QC montage
def surface_qc():
    t1 = nib.load(os.path.join(FS, "mri", "T1.mgz")); vol = np.asarray(t1.dataobj).astype(float)
    tkr = t1.header.get_vox2ras_tkr(); inv = np.linalg.inv(tkr)
    s2t = tkr @ np.linalg.inv(t1.header.get_vox2ras())
    surf = {}
    for h in ("lh", "rh"):
        for s in ("white", "pial"):
            v, _ = nib.freesurfer.read_geometry(os.path.join(FS, "surf", f"{h}.{s}")); surf[(h, s)] = v
    Ptkr = pd.read_csv(YAEL_CONTACTS)[["x", "y", "z"]].to_numpy()           # YAEL contacts, already tkrRAS
    ys = [-40, -30, -20, -10, 0, 10]                                     # coronal slices through temporal lobe (tkr y, mm)
    fig, axes = plt.subplots(2, 3, figsize=(10, 6.6))
    for ax, yv in zip(axes.ravel(), ys):
        k = int(round((inv @ np.array([0, yv, 0, 1]))[2]))               # conformed LIA: voxel axis 2 = anterior
        img = vol[:, :, k].T                                             # rows = voxel j (superior->inferior), cols = voxel i (right->left)
        # tkr x of column i, tkr z of row j
        xs = (tkr @ np.c_[np.arange(256), np.zeros(256), np.full(256, k), np.ones(256)].T)[0]
        zs = (tkr @ np.c_[np.zeros(256), np.arange(256), np.full(256, k), np.ones(256)].T)[2]
        ax.imshow(img, cmap="gray", extent=[xs[0], xs[-1], zs[-1], zs[0]], origin="upper", vmin=0, vmax=np.percentile(vol[vol > 0], 99.5))
        for (h, s), v in surf.items():
            m = np.abs(v[:, 1] - yv) < 0.5
            ax.plot(v[m, 0], v[m, 2], ".", ms=0.8, color=("#3c8cff" if s == "white" else "#ff5a5a"))
        c = np.abs(Ptkr[:, 1] - yv) < 2.5
        ax.plot(Ptkr[c, 0], Ptkr[c, 2], "o", ms=5, mfc="none", mec="#ffd400", mew=1.4)
        ax.set_xlim(-75, 75); ax.set_ylim(-55, 40)                      # temporal/insular level, left on the left
        ax.set_title(f"coronal y = {yv} mm", fontsize=10, color=INK2)
        ax.set_xticks([]); ax.set_yticks([])
        for sp in ax.spines.values(): sp.set_visible(False)
        ax.text(-72, 36, "L", color="white", fontsize=10, va="top"); ax.text(72, 36, "R", color="white", fontsize=10, va="top", ha="right")
    fig.suptitle("Surface check: white (blue) and pial (red) surfaces on NM27's T1; yellow = YAEL contacts within 2.5 mm",
                 x=0.01, ha="left", fontsize=12, fontweight="bold")
    fig.tight_layout()
    fig.text(0.01, -0.01, "For review: look for pial running into dura/skull or white surface cutting off white matter, especially temporal poles. "
             "NM27 · UNVERIFIED", color=MUTED, fontsize=8)
    fig.savefig(os.path.join(OUT, "fig_surface_qc.png")); plt.close(fig)


# ---------------------------------------------------------------- 5. thickness robust to localization
def thickness_robustness():
    P = pd.read_csv(os.path.join(THK, "YAEL_vs_FieldTrip_thickness.csv"))
    for c in ("ft_eligible", "yael_eligible"):
        P[c] = P[c].astype(str).str.lower().isin(["true", "1"])
    B = P[P.ft_eligible & P.yael_eligible]
    d = (B.yael_m2 - B.ft_m2).abs()
    fig, ax = plt.subplots(figsize=(5.2, 4.6))
    lo, hi = 1.9, 3.8
    ax.plot([lo, hi], [lo, hi], color=NEUTRAL, lw=1.5, zorder=1)
    ax.scatter(B.ft_m2, B.yael_m2, s=46, color=BLUE, edgecolor="white", linewidth=1.5, zorder=3)
    ax.set_xlim(lo, hi); ax.set_ylim(lo, hi); ax.set_aspect("equal")
    ax.set_xlabel("FieldTrip contacts (sanity check), mm"); ax.set_ylabel("YAEL contacts (primary), mm")
    ax.grid(color=GRID, lw=0.8); ax.set_axisbelow(True)
    ax.text(lo + 0.05, hi - 0.08, f"n = {len(B)} contacts eligible in both\nmedian absolute difference {d.median():.2f} mm (max {d.max():.2f})\nr = {np.corrcoef(B.ft_m2, B.yael_m2)[0, 1]:.2f}",
            va="top", fontsize=10, color=INK2)
    ax.set_title("5 mm geodesic-disc thickness is robust\nto 1–2 mm of localization difference", loc="left", fontsize=13, fontweight="bold")
    fig.tight_layout(); note(fig)
    fig.savefig(os.path.join(OUT, "fig_thickness_robustness.png")); plt.close(fig)
    return len(B), d.median(), d.max()


if __name__ == "__main__":
    off, mni = method_agreement()
    print(f"YAEL vs FieldTrip contacts median {np.median(off):.2f} mm (max {off.max():.2f}); MNI diff median {np.median(mni):.2f} mm")
    print("coverage eligible/total:", coverage())
    temporal_thickness(); surface_qc()
    print("thickness robustness (n, median, max):", thickness_robustness())
    print("figures in", OUT, sorted(os.listdir(OUT)))
