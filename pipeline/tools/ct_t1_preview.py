"""Quick look at a converted T1 and CT before using them: are they the right scans?

    PY ct_t1_preview.py <T1.nii.gz> <CT.nii.gz> <out.png>

Top row: middle slices of the T1 (should be a clean, sharp, non-contrast 3D T1 of the whole brain).
Bottom row: maximum-intensity projections of the CT (the SEEG shafts and their wires must be visible; if the
skull is empty of metal this is a pre-implant CT and cannot be used for localization).
Also prints voxel sizes, orientation, and a count of metal clusters (> 2500 HU, >= 100 voxels).
"""
import sys, numpy as np, nibabel as nib, matplotlib
matplotlib.use("Agg"); import matplotlib.pyplot as plt
from scipy import ndimage

t1p, ctp, out = sys.argv[1:4]
for p in (t1p, ctp):
    im = nib.load(p); print(f"{p.split('/')[-1]}: shape {im.shape}, voxel {np.round(im.header.get_zooms()[:3], 3)} mm, orientation {''.join(nib.aff2axcodes(im.affine))}")
t1 = nib.load(t1p).get_fdata(); ct = nib.load(ctp).get_fdata()
lab, n = ndimage.label(ct > 2500)
sizes = np.bincount(lab.ravel())[1:]
big = int((sizes >= 100).sum()); vol = float((ct > 2500).sum() * np.prod(nib.load(ctp).header.get_zooms()[:3]))
# high-resolution CTs show each shaft as one continuous piece, so judge by metal volume, not cluster count
present = vol > 2000 or big >= 10
print(f"CT metal: {vol / 1000:.1f} ml in {big} clusters >= 100 voxels " + ("(electrodes likely present: confirm in the image)" if present else "(little metal: is this the post-implant CT?)"))
fig, ax = plt.subplots(2, 3, figsize=(12, 8), facecolor="black")
for i in range(3):
    s = [slice(None)] * 3; s[i] = t1.shape[i] // 2
    ax[0, i].imshow(np.rot90(t1[tuple(s)]), cmap="gray"); ax[0, i].axis("off")
    ax[1, i].imshow(np.rot90(np.clip(ct.max(axis=i), -200, 3000)), cmap="gray"); ax[1, i].axis("off")
ax[0, 0].set_title("T1 middle slices", color="white"); ax[1, 0].set_title("CT maximum-intensity projections", color="white")
plt.tight_layout(); plt.savefig(out, dpi=80, facecolor="black"); print(f"wrote {out}")
