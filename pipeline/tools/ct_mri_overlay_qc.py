"""CT-on-MRI alignment QC image for a YAEL subject.

    python ct_mri_overlay_qc.py <raw_dir>/<SUBJ>/rave-imaging/coregistration <out.png>

Resamples CT_RAW.nii.gz onto MRI_reference.nii.gz using YAEL's CT_IJK_to_MR_RAS.txt
(CT voxel index -> MRI scanner RAS) and draws CT bone (cyan) and metal (red) outlines
on the T1 in axial / coronal / sagittal slices. Good alignment: cyan sits on the dark
skull band of the T1 everywhere; red (electrodes) runs through brain.
"""
import sys
import numpy as np
import nibabel as nib
from scipy.ndimage import map_coordinates
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

d, out = sys.argv[1], sys.argv[2]
t1 = nib.load(f"{d}/MRI_reference.nii.gz"); T1 = np.asanyarray(t1.dataobj).astype(np.float32)
ct = nib.load(f"{d}/CT_RAW.nii.gz"); CT = np.asanyarray(ct.dataobj).astype(np.float32)
ijk2ras = np.loadtxt(f"{d}/CT_IJK_to_MR_RAS.txt")
ras2ijk = np.linalg.inv(ijk2ras)

# T1 voxel grid -> scanner RAS -> CT voxel (0-based)
ii, jj, kk = np.meshgrid(*[np.arange(n) for n in T1.shape], indexing="ij")
vox = np.stack([ii.ravel(), jj.ravel(), kk.ravel(), np.ones(ii.size)])
ctvox = ras2ijk @ (t1.affine @ vox)
CTr = map_coordinates(CT, ctvox[:3], order=1, cval=np.nan).reshape(T1.shape)

hu_bone, hu_metal = 300.0, 2000.0
if np.nanpercentile(CT, 1) >= 0:          # stored without HU offset
    hu_bone, hu_metal = hu_bone + 1024, hu_metal + 1024
inside = np.isfinite(CTr)
print(f"CT range {np.nanmin(CT):.0f}..{np.nanmax(CT):.0f}; CT covers {inside.mean():.1%} of T1 grid; "
      f"metal voxels in T1 grid: {(CTr > hu_metal).sum()}")

def slab(vol, axis, idx):
    s = np.take(vol, idx, axis=axis)
    return np.rot90(s)

# choose levels through the electrode-rich region (metal centroid) plus spread
metal = np.argwhere(CTr > hu_metal)
c = metal.mean(0).astype(int) if len(metal) else (np.array(T1.shape) // 2)
fig, axes = plt.subplots(3, 4, figsize=(16, 12), facecolor="black")
names = ["sagittal", "coronal", "axial"]
for r, axis in enumerate([0, 1, 2]):
    lo, hi = int(T1.shape[axis] * 0.2), int(T1.shape[axis] * 0.8)
    levels = sorted(set([lo, c[axis], (c[axis] + hi) // 2, hi]))[:4]
    while len(levels) < 4: levels.append(T1.shape[axis] // 2)
    for col, lev in enumerate(levels):
        ax = axes[r, col]
        img = slab(T1, axis, lev); ctimg = slab(CTr, axis, lev)
        ax.imshow(img, cmap="gray", vmin=np.percentile(T1, 1), vmax=np.percentile(T1, 99.5))
        ax.contour(np.nan_to_num(ctimg, nan=-2000), levels=[hu_bone], colors="cyan", linewidths=0.6)
        ax.contour(np.nan_to_num(ctimg, nan=-2000), levels=[hu_metal], colors="red", linewidths=0.9)
        ax.set_title(f"{names[r]} slice {lev}", color="white", fontsize=9); ax.axis("off")
fig.suptitle("CT bone (cyan) and metal (red) on T1 — check cyan sits on the skull everywhere", color="white", fontsize=13)
plt.tight_layout(); plt.savefig(out, dpi=110, facecolor="black")
print("wrote", out)
