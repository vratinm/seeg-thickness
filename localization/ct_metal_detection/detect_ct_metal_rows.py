#!/usr/bin/env python3
"""Automated CT metal detection for NM27: find straight rows of evenly spaced metal blobs (depth-electrode contacts).

Saved copy of the code first run inline on 2026-10-04 (written by Claude Code at the user's request); it produced
~/rave_data/raw_dir/NM27/yael_ct_metal_rows_tkr_UNVERIFIED.csv. Sanity check only: positions are not reviewed and
shaft identities need the implant sheet.

Method
  1. Threshold the post-implant CT at 8000 and label connected components (26-connectivity), intensity-weighted centroids.
  2. Map centroids to FreeSurfer tkrRAS with YAEL's CT-to-T1 transform (CT_IJK_to_MR_RAS.txt, ANTs rigid).
  3. Keep contact-sized blobs (5-120 voxels) in a box around the brain.
  4. RANSAC-style line search (seed 1): pick two blobs, collect blobs within 1.6 mm of the line, keep the longest run
     with consecutive gaps of 2-6 mm; repeat on the remaining blobs while a row has >= 5 blobs.
  5. Per row: deep end (closest to midline), outer end, length, median gap, and which FieldTrip shaft (if any) has
     contacts within 3 mm.
Inputs: YAEL coregistration folder, FreeSurfer aparc+aseg, FieldTrip contact list (for matching only).
Usage: python detect_ct_metal_rows.py <outdir>     (run with RAVE's Python: numpy, scipy, nibabel, pandas)
"""
import os, sys
import numpy as np, nibabel as nib, pandas as pd
from scipy import ndimage

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
os.makedirs(OUT, exist_ok=True)
H = os.path.expanduser("~/rave_data/raw_dir/NM27/rave-imaging/")
FT_CONTACTS = "/Users/vratinmankidy/Documents/Codex/2026-09-29/how/outputs/coverage/outputs/NM27_contacts.csv"

M = np.loadtxt(H + "coregistration/CT_IJK_to_MR_RAS.txt")                 # CT voxel -> T1 scanner RAS
A = np.asarray(nib.load(H + "coregistration/CT_RAW.nii.gz").dataobj).astype(float)
h = nib.load(H + "fs/mri/aparc+aseg.mgz").header
s2t = h.get_vox2ras_tkr() @ np.linalg.inv(h.get_vox2ras())                  # scanner RAS -> tkrRAS

# 1-2. metal blobs
lab, n = ndimage.label(A > 8000, structure=np.ones((3, 3, 3)))
idx = np.arange(1, n + 1)
sizes = ndimage.sum(np.ones_like(A), lab, idx)
cen = np.array(ndimage.center_of_mass(A, lab, idx))
ras = (M @ np.c_[cen, np.ones(n)].T).T[:, :3]
tkr = (s2t @ np.c_[ras, np.ones(n)].T).T[:, :3]
D = pd.DataFrame({"x": tkr[:, 0], "y": tkr[:, 1], "z": tkr[:, 2], "size": sizes})
D.to_csv(os.path.join(OUT, "ct_blobs_tkr.csv"), index=False)

# 3. contact-sized candidates near the brain
X = D[(D["size"] >= 5) & (D["size"] <= 120) & (D.x.abs() < 72) & D.y.between(-80, 60) & D.z.between(-45, 45)][["x", "y", "z"]].to_numpy()

# 4. line search
rng = np.random.default_rng(1); remaining = np.arange(len(X)); rows = []
def chain(ids, d):
    t = X[ids] @ d; o = np.argsort(t); ids, t = ids[o], t[o]
    best, cur = [ids[0]], [ids[0]]
    for k in range(1, len(ids)):
        g = t[k] - t[k - 1]
        if 2.0 <= g <= 6.0: cur.append(ids[k])
        elif g < 2.0: continue
        else: cur = [ids[k]]
        if len(cur) > len(best): best = list(cur)
    return np.array(best)
while len(remaining) >= 5:
    best = None
    for _ in range(4000):
        i, j = rng.choice(remaining, 2, replace=False)
        d = X[j] - X[i]; L = np.linalg.norm(d)
        if L < 3: continue
        d /= L; r = X[remaining] - X[i]
        inl = remaining[np.linalg.norm(r - np.outer(r @ d, d), axis=1) < 1.6]
        if len(inl) < 5: continue
        c = chain(inl, d)
        if best is None or len(c) > len(best[0]): best = (c, d)
    if best is None or len(best[0]) < 5: break
    rows.append(best[0]); remaining = np.setdiff1d(remaining, best[0])

# 5. summarize rows and match to FieldTrip shafts
FT = pd.read_csv(FT_CONTACTS)
ftk = (s2t @ np.c_[FT[["x", "y", "z"]].to_numpy(), np.ones(len(FT))].T).T[:, :3]
out = []
for k, c in enumerate(sorted(rows, key=lambda c: -len(c))):
    P = X[c]; deep = P[np.argmin(np.abs(P[:, 0]))]; outer = P[np.argmax(np.abs(P[:, 0]))]
    gaps = np.diff(np.sort(P @ ((outer - deep) / np.linalg.norm(outer - deep))))
    hit = FT.electrode[np.min(np.linalg.norm(ftk[:, None, :] - P[None], axis=2), axis=1) < 3].value_counts()
    out.append(dict(row=k + 1, n_blobs=len(c), deep_tkr=np.round(deep, 1).tolist(), outer_tkr=np.round(outer, 1).tolist(),
                    length_mm=round(float(np.linalg.norm(outer - deep)), 1), median_gap_mm=round(float(np.median(gaps)), 2),
                    fieldtrip_shaft=f"{hit.index[0]} ({hit.iloc[0]} FT contacts within 3 mm)" if len(hit) else "-"))
R = pd.DataFrame(out); R.to_csv(os.path.join(OUT, "ct_metal_rows_tkr_UNVERIFIED.csv"), index=False)
print(f"{n} metal blobs; {len(X)} contact-sized candidates -> {len(rows)} rows, {len(remaining)} unassigned")
print(R.to_string(index=False))
