"""Check a FreeSurfer recon: white (yellow) and pial (red) surface outlines drawn on T1 slices.

    PY surface_qc.py <recon dir> <out.png>              # 15 slices: 5 coronal, 5 axial, 5 sagittal
    PY surface_qc.py <recon dir> <out.png> --temporal   # 3 zoomed coronal slices through the temporal lobes

What good looks like: yellow follows the grey/white boundary, red follows the outer edge of the grey matter,
neither leaves the brain. Look for: red running into skull or dura, yellow missing a gyrus or a chunk of
temporal lobe, outlines crossing each other. Coronal images are radiological (subject's right on the left).
"""
import sys, numpy as np, nibabel as nib, matplotlib
matplotlib.use("Agg"); import matplotlib.pyplot as plt
from matplotlib.collections import LineCollection

fs, out = sys.argv[1], sys.argv[2]
temporal = "--temporal" in sys.argv
t1 = nib.load(f"{fs}/mri/T1.mgz"); img = t1.get_fdata()
ras2vox = np.linalg.inv(t1.header.get_vox2ras_tkr())
surfs = {}
for h in ("lh", "rh"):
    for k in ("white", "pial"):
        try: v, f = nib.freesurfer.read_geometry(f"{fs}/surf/{h}.{k}")
        except (FileNotFoundError, OSError): v, f = nib.freesurfer.read_geometry(f"{fs}/surf/{h}.{k}.T1")  # symlinks lost on the share
        surfs[(h, k)] = ((ras2vox @ np.c_[v, np.ones(len(v))].T).T[:, :3], f)

def cut(vv, f, axis, s):
    """Segments where the mesh crosses the plane voxel[axis] == s."""
    d = vv[:, axis] - s; df = d[f]
    tris = f[(df.min(1) < 0) & (df.max(1) > 0)]; segs = []
    for tri in tris:
        p = []
        for i, j in ((0, 1), (1, 2), (2, 0)):
            if (d[tri[i]] < 0) != (d[tri[j]] < 0):
                t = d[tri[i]] / (d[tri[i]] - d[tri[j]]); p.append(vv[tri[i]] + t * (vv[tri[j]] - vv[tri[i]]))
        if len(p) == 2: segs.append(p)
    return np.array(segs)

# conformed T1.mgz is LIA: voxel axis 0 = right->left (sagittal), 1 = superior->inferior (axial), 2 = posterior->anterior (coronal)
# each view: (name, slice axis, slices, x axis, y axis, flip y so up is superior/anterior)
if temporal: views = [("coronal", 2, [112, 124, 136], 0, 1)]
else: views = [("coronal", 2, [90, 110, 128, 150, 170], 0, 1), ("axial", 1, [80, 100, 115, 130, 150], 0, 2),
               ("sagittal", 0, [70, 95, 128, 160, 185], 2, 1)]
ncol = max(len(v[2]) for v in views)
fig, ax = plt.subplots(len(views), ncol, figsize=(4 * ncol + (9 if temporal else 0), 4.2 * len(views) + (5 if temporal else 0)), facecolor="black", squeeze=False)
for r, (name, axis, sl, xa, ya) in enumerate(views):
    for c, s in enumerate(sl):
        a = ax[r, c]; im = np.take(img, s, axis=axis)               # 2D array indexed by the two remaining axes
        rem = [i for i in range(3) if i != axis]
        im2 = im if rem == [ya, xa] else im.T                         # rows = y axis, columns = x axis
        a.imshow(im2, cmap="gray", origin="upper" if name != "axial" else "lower")
        for (h, k), (vv, f) in surfs.items():
            sg = cut(vv, f, axis, s)
            if len(sg): a.add_collection(LineCollection(sg[:, :, [xa, ya]], colors="yellow" if k == "white" else "red", linewidths=0.6 if not temporal else 0.9))
        if temporal: a.set_xlim(40, 216); a.set_ylim(190, 60)
        a.set_title(f"{name} {s}", color="white", fontsize=10); a.axis("off")
    for c in range(len(sl), ncol): ax[r, c].axis("off")
plt.tight_layout(); plt.savefig(out, dpi=90, facecolor="black"); print(f"wrote {out}")
