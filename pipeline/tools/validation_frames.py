"""Validation fly-through: for every shaft, the CT and T1 cut along the shaft's own path with the YAEL contacts drawn on.
A correct localization shows each numbered dot on a bright metal blob in the CT panel.

    python validation_frames.py <raw_dir>/<SUBJ>/rave-imaging <electrodes.csv> <out_dir> [<ct_check>/yael_vs_ct.tsv] [targets.tsv]

Writes <out_dir>/frames/<SUBJ>_<nn>_<shaft>.png (one per shaft, also usable as static figures) and
<out_dir>/<SUBJ>_validation.gif (3 s per shaft). For an MP4, on Quest:
    module load ffmpeg/6.0-gcc-10.4.0
    ffmpeg -framerate 1/3 -pattern_type glob -i 'frames/*.png' -vf "scale=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p" -r 30 <SUBJ>_validation.mp4
"""
import sys, os, csv, numpy as np, nibabel as nib
from scipy.ndimage import map_coordinates
import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
from PIL import Image

d, elec, out = sys.argv[1:4]
check = sys.argv[4] if len(sys.argv) > 4 and sys.argv[4] else None
tfile = sys.argv[5] if len(sys.argv) > 5 else None
os.makedirs(f"{out}/frames", exist_ok=True)
ct = nib.load(f"{d}/coregistration/CT_RAW.nii.gz"); CT = np.asanyarray(ct.dataobj).astype(np.float32)
if np.nanpercentile(CT, 1) >= 0: CT -= 1024
Ai = np.linalg.inv(np.loadtxt(f"{d}/coregistration/CT_IJK_to_MR_RAS.txt"))
t1 = nib.load(f"{d}/coregistration/MRI_reference.nii.gz"); T1 = np.asanyarray(t1.dataobj).astype(np.float32); T1i = np.linalg.inv(t1.affine)
rows = list(csv.DictReader(open(elec)))
subj = rows[0].get("SubjectCode") or os.path.basename(os.path.dirname(os.path.dirname(os.path.dirname(elec))))
verdict = {r["shaft"]: r for r in csv.DictReader(open(check), delimiter="\t")} if check else {}
target = {r["shaft"]: r["clinical_target"] for r in csv.DictReader(open(tfile), delimiter="\t")} if tfile else {}
by = {}
for r in rows: by.setdefault(r["LabelPrefix"], []).append(r)
order = sorted(by, key=lambda s: min(int(r["Electrode"]) for r in by[s]))
t1lo, t1hi = np.percentile(T1[T1 > 0], [1, 99.5])

def sample(vol, inv, pts):
    return map_coordinates(vol, (inv @ np.c_[pts, np.ones(len(pts))].T)[:3], order=1, cval=np.nan)

frames = []
for n, s in enumerate(order):
    g = sorted(by[s], key=lambda r: int(r["ContactOrder"]))
    X = np.array([[float(r["T1R"]), float(r["T1A"]), float(r["T1S"])] for r in g])
    c = X.mean(0); u = np.linalg.svd(X - c)[2][0]
    if (X[-1] - X[0]) @ u < 0: u = -u                       # u points from the deep end outward
    ref = np.array([0, 0, 1.0]) if abs(u[2]) < 0.9 else np.array([1.0, 0, 0])
    v = np.cross(u, ref); v /= np.linalg.norm(v); w = np.cross(u, v)
    along = (X - c) @ u
    tt = np.arange(along.min() - 12, along.max() + 18, 0.25)     # 12 mm past the tip, 18 mm past the outermost contact
    ss = np.arange(-14, 14.01, 0.25)
    T, S = np.meshgrid(tt, ss)
    base = c + T.reshape(-1, 1) * u + S.reshape(-1, 1) * v
    slab = np.max([sample(CT, Ai, base + k * w) for k in np.arange(-1.5, 1.51, 0.5)], axis=0).reshape(T.shape)
    anat = sample(T1, T1i, base).reshape(T.shape)
    pt = (X - c) @ u; ps = (X - c) @ v
    fig, ax = plt.subplots(2, 1, figsize=(12, 6.2), facecolor="black")
    for a, img, lo, hi, title in [(ax[0], slab, -200, 2500, "CT along the shaft (3 mm slab, maximum)"), (ax[1], anat, t1lo, t1hi, "T1 along the same path")]:
        a.imshow(np.nan_to_num(img, nan=lo), cmap="gray", vmin=lo, vmax=hi, origin="lower", aspect="equal",
                 extent=[tt[0], tt[-1], ss[0], ss[-1]])
        a.plot(pt, ps, "o", ms=9, mfc="none", mec="#ffcc00", mew=1.6)
        for k, r in enumerate(g):
            a.text(pt[k], ps[k] + 3.2, r["Label"], color="#ffcc00", fontsize=7, ha="center")
        a.set_title(title, color="white", fontsize=9, loc="left"); a.axis("off")
    ax[0].annotate("deep", (tt[0] + 1, ss[0] + 1), color="#aaaaaa", fontsize=8)
    ax[0].annotate("surface", (tt[-1] - 1, ss[0] + 1), color="#aaaaaa", fontsize=8, ha="right")
    v_ = verdict.get(s)
    line2 = (f"CT check: {v_['ct_contacts']} contacts in CT | median {v_['median_mm']} mm, max {v_['max_mm']} mm from CT contacts | {v_['flags']}"
             if v_ else "CT check: not run")
    fig.suptitle(f"{subj}  shaft {s}  ({len(g)} contacts, EDF channels {g[0]['Electrode']}...)  "
                 f"{('target: ' + target[s]) if s in target else ''}\n{line2}", color="white", fontsize=10.5)
    plt.tight_layout(rect=[0, 0, 1, 0.92])
    f = f"{out}/frames/{subj}_{n:02d}_{s}.png"; plt.savefig(f, dpi=110, facecolor="black"); plt.close(fig)
    frames.append(f); print("frame", f)

ims = [Image.open(f).convert("P", palette=Image.ADAPTIVE) for f in frames]
ims[0].save(f"{out}/{subj}_validation.gif", save_all=True, append_images=ims[1:], duration=3000, loop=0)
print("wrote", f"{out}/{subj}_validation.gif")
