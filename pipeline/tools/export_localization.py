"""Deliverable electrode table: one row per contact -> name, MNI x, y, z, grey/white.
Writes <SUBJ>_electrodes.npy and <SUBJ>_electrodes.csv (nElec x 5); then make the .mat (a real MATLAB table) with
electrodes_to_mat.m:  matlab -batch "addpath('~/seeg_tools'); electrodes_to_mat('<out_dir>/<SUBJ>_electrodes.csv')"

    python export_localization.py <SUBJ>_electrodes_MNI.csv <raw_dir>/<SUBJ>/rave-imaging <out_dir> [clinical_chart.tsv]

Input 1 is the output of electrode_table.R (nonlinear MNI152NLin2009bAsym coordinates).
Tissue rule (FreeSurfer aparc+aseg of the subject's own MRI, at the contact's native position):
  "grey"    a grey-matter voxel lies within 1.0 mm of the contact centre (about half a 2 mm contact)
  "white"   otherwise, inside the brain
  "outside" more than 1.2 mm from any grey or white matter (CSF, sulcus, outside the brain)
Calibrated on NM28's clinical grey-white chart: 83% agreement on contacts the chart calls grey or white;
yellow (outside) cells were all > 1.2 mm from brain tissue except one. Contacts on the grey/white boundary
are inherently ambiguous.
clinical_chart.tsv (optional): label and clinical_tissue columns, added to the CSV only, for comparison.

Load in MATLAB:  load('NM28_electrodes.mat')   -> variable `electrodes`, a 166 x 5 table
Load in Python:  a = np.load('NM28_electrodes.npy'); a['name'], a['mni_x'], a['tissue']
"""
import sys, os, csv, numpy as np, nibabel as nib
from scipy import ndimage as ndi

table, imaging, out = sys.argv[1:4]; chart_file = sys.argv[4] if len(sys.argv) > 4 else None
GREY_MM, OUTSIDE_MM = 1.0, 1.2
rows = list(csv.DictReader(open(table)))
subj = rows[0]["subject"]
aa = nib.load(f"{imaging}/fs/mri/aparc+aseg.mgz"); A = np.asanyarray(aa.dataobj)
assert np.allclose(aa.header.get_zooms()[:3], 1, atol=0.01), "expects FreeSurfer's 1 mm conformed volume (distances are in voxels)"
WM = [2, 41, 7, 46, 77, 78, 79, 251, 252, 253, 254, 255]           # cerebral + cerebellar WM, hypointensities, corpus callosum
NOT_BRAIN = [0, 4, 5, 14, 15, 24, 43, 44, 31, 63, 72]              # unknown, ventricles, CSF, choroid plexus
white = np.isin(A, WM); grey = ~white & ~np.isin(A, NOT_BRAIN)
d_grey = ndi.distance_transform_edt(~grey); d_brain = ndi.distance_transform_edt(~(grey | white))
X = np.array([[float(r["native_x"]), float(r["native_y"]), float(r["native_z"])] for r in rows])
v = (np.linalg.inv(aa.affine) @ np.c_[X, np.ones(len(X))].T)[:3]
dg = ndi.map_coordinates(d_grey, v, order=1); db = ndi.map_coordinates(d_brain, v, order=1)
tissue = np.where(db > OUTSIDE_MM, "outside", np.where(dg <= GREY_MM, "grey", "white"))

name = np.array([r["label"] for r in rows])
mni = np.array([[float(r["mni_x"]), float(r["mni_y"]), float(r["mni_z"])] for r in rows])
os.makedirs(out, exist_ok=True); base = f"{out}/{subj}_electrodes"

# .csv (5 columns)
with open(base + ".csv", "w", newline="") as f:
    w = csv.writer(f); w.writerow(["name", "mni_x", "mni_y", "mni_z", "tissue"])
    for n, (x, y, z), t in zip(name, mni, tissue): w.writerow([n, f"{x:.2f}", f"{y:.2f}", f"{z:.2f}", t])
# .npy: structured array, loads without pickle
arr = np.zeros(len(name), dtype=[("name", "U8"), ("mni_x", "f8"), ("mni_y", "f8"), ("mni_z", "f8"), ("tissue", "U7")])
arr["name"], arr["mni_x"], arr["mni_y"], arr["mni_z"], arr["tissue"] = name, mni[:, 0], mni[:, 1], mni[:, 2], tissue
np.save(base + ".npy", arr)
# full table: electrode_table.R columns + tissue (+ clinical chart if given)
extra = {}
if chart_file:
    extra = {r["label"]: r["clinical_tissue"] for r in csv.DictReader(open(chart_file), delimiter="\t")}
with open(f"{out}/{subj}_electrodes_full.csv", "w", newline="") as f:
    cols = list(rows[0]) + ["tissue", "mm_to_grey", "mm_to_brain"] + (["clinical_tissue"] if extra else [])
    w = csv.DictWriter(f, fieldnames=cols); w.writeheader()
    for r, t, a, b in zip(rows, tissue, dg, db):
        r = dict(r, tissue=t, mm_to_grey=f"{a:.2f}", mm_to_brain=f"{b:.2f}")
        if extra: r["clinical_tissue"] = extra.get(r["label"], "")
        w.writerow(r)
u, c = np.unique(tissue, return_counts=True)
print(f"{subj}: {len(name)} contacts | " + ", ".join(f"{a} {b}" for a, b in zip(u, c)))
if extra:
    pairs = [(t, extra.get(n)) for n, t in zip(name, tissue) if extra.get(n) in ("grey", "white") and t in ("grey", "white")]
    print(f"agreement with clinical chart (grey/white contacts): {sum(a == b for a, b in pairs)}/{len(pairs)}")
print("wrote", ", ".join(os.path.basename(base) + e for e in [".npy", ".csv", "_full.csv"]), "| next: electrodes_to_mat.m for the .mat")
