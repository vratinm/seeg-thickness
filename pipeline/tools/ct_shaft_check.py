"""Independent check of a YAEL localization against the CT.
Finds every sEEG shaft in the registered CT (metal voxels inside the brain, fitted with straight lines),
counts its contacts from the intensity profile along the line, then matches each YAEL shaft to a CT shaft.
Limits: contacts in the skull or anchor bolt are outside the brain mask and not counted; on CTs with an extended
intensity range or thick slices (NM27: 1 mm slices, contacts at 30,000-57,000) some shafts can be missed or split.
Always confirm with validation_frames.py, which shows every YAEL contact on the CT along its shaft.

    python ct_shaft_check.py <raw_dir>/<SUBJ>/rave-imaging [<data_dir>/YAEL/<SUBJ>/rave/meta/electrodes.csv] <out_dir>

Without electrodes.csv it only lists the CT shafts (useful before localizing: how many shafts, how many
contacts each, where they enter and end). Writes ct_shafts.tsv, ct_shaft_profiles.png and, with
electrodes.csv, yael_vs_ct.tsv. Run with YAEL's Python (has nibabel/scipy/matplotlib):
    ~/Library/r-rpymat/miniconda/envs/rpymat-conda-env/bin/python -I ct_shaft_check.py ...
"""
import sys, os, csv, numpy as np, nibabel as nib
from scipy import ndimage as ndi
from scipy.ndimage import map_coordinates, gaussian_filter1d
from scipy.signal import find_peaks
import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt

d = sys.argv[1]; elec = sys.argv[2] if len(sys.argv) == 4 else None; out = sys.argv[-1]
os.makedirs(out, exist_ok=True)
METAL, SPACING = 2500.0, 3.5          # HU threshold for contacts; nominal contact spacing (mm)
rng = np.random.default_rng(0)
ct = nib.load(f"{d}/coregistration/CT_RAW.nii.gz"); CT = np.asanyarray(ct.dataobj).astype(np.float32)
if np.nanpercentile(CT, 1) >= 0: CT = CT - 1024                  # stored without the HU offset
A = np.loadtxt(f"{d}/coregistration/CT_IJK_to_MR_RAS.txt"); Ai = np.linalg.inv(A)
bm = nib.load(f"{d}/fs/mri/brainmask.mgz"); BM0 = np.asanyarray(bm.dataobj) > 0
BM = ndi.binary_dilation(BM0, iterations=2)
aa = nib.load(f"{d}/fs/mri/aparc+aseg.mgz"); AA = np.asanyarray(aa.dataobj)
lut = {}
lutfile = os.path.join(os.environ.get("FREESURFER_HOME", "/Applications/freesurfer/8.2.0"), "FreeSurferColorLUT.txt")
for line in open(lutfile):
    p = line.split()
    if len(p) >= 2 and p[0].isdigit(): lut[int(p[0])] = p[1]
def vox(x, img): return np.rint((np.linalg.inv(img.affine) @ np.c_[x, np.ones(len(x))].T)[:3].T).astype(int)
def region(x): return lut.get(int(AA[tuple(np.clip(vox(x[None], aa)[0], 0, np.array(AA.shape) - 1))]), "?")

# 1. metal voxels inside the (slightly dilated) brain, in scanner RAS
def metal_in_brain(thr):
    ijk = np.argwhere(CT > thr); val = CT[tuple(ijk.T)]
    ras = (A @ np.c_[ijk, np.ones(len(ijk))].T)[:3].T
    v = vox(ras, bm); ok = np.all((v >= 0) & (v < BM.shape), 1)
    keep = np.zeros(len(ras), bool); keep[ok] = BM[tuple(v[ok].T)]
    return ras[keep], val[keep], len(ras)
P, W, n_all = metal_in_brain(METAL)
top = np.percentile(W, 99.9) if len(W) else 0
if top > 4000:                       # extended-range CT (e.g. NM27, contacts at 30,000-57,000): 2500 HU catches the
    METAL = 0.12 * top               # blooming around contacts and merges them into rods, so scale to the scan
    P, W, n_all = metal_in_brain(METAL)
print(f"metal voxels > {METAL:.0f} HU: {n_all}; inside brain: {len(P)}")

# 2. sequential RANSAC: take the best-supported straight segment, remove it, repeat
centre = (bm.affine @ np.r_[np.array(BM0.shape) / 2, 1])[:3]
alive = np.ones(len(P), bool); lines = []
while alive.sum() > 40:
    idx = np.flatnonzero(alive); Q = P[idx]; best = None
    for _ in range(3000):
        a, b = Q[rng.choice(len(Q), 2, replace=False)]; u = b - a; L = np.linalg.norm(u)
        if L < 8: continue
        u /= L; r = Q - a; n = (np.linalg.norm(r - np.outer(r @ u, u), axis=1) < 1.0).sum()
        if best is None or n > best[0]: best = (n, a, u)
    _, a, u = best; r = Q - a
    inl = np.linalg.norm(r - np.outer(r @ u, u), axis=1) < 1.2
    X = Q[inl]; c = X.mean(0); u = np.linalg.svd(X - c)[2][0]
    t = (Q - c) @ u; inl = np.linalg.norm((Q - c) - np.outer(t, u), axis=1) < 1.2
    ts = np.sort(t[inl]); seg = max(np.split(ts, np.flatnonzero(np.diff(ts) > 6) + 1), key=len)
    sel = inl & (t >= seg[0]) & (t <= seg[-1])
    if sel.sum() < 40: break
    # remove everything within 2.5 mm of the segment: CT blooming makes shafts wider than the 1.2 mm fit tube,
    # and leftovers would otherwise be fitted again as a second, parallel "shaft"
    gone = (np.linalg.norm((Q - c) - np.outer(t, u), axis=1) < 2.5) & (t >= seg[0] - 2) & (t <= seg[-1] + 2)
    alive[idx[gone | sel]] = False
    tt = t[sel]; deep, ent = c + u * tt.max(), c + u * tt.min()
    if np.linalg.norm(deep - centre) > np.linalg.norm(ent - centre): deep, ent = ent, deep
    if seg[-1] - seg[0] > 15: lines.append(dict(deep=deep, entry=ent))

# 3. contacts: CT intensity along each line (max in a 1.5 mm tube), periodic peaks from the deep tip
shafts = []
for s in lines:
    deep, ent = s["deep"], s["entry"]; u = (ent - deep) / np.linalg.norm(ent - deep)
    e1 = np.cross(u, [0, 0, 1.0]); e1 /= np.linalg.norm(e1); e2 = np.cross(u, e1)
    t = np.arange(-4, np.linalg.norm(ent - deep) + 25, 0.1); prof = np.full(t.shape, -2000.0)
    for rad in np.linspace(0, 1.5, 4):
        for th in (np.linspace(0, 2 * np.pi, 8, endpoint=False) if rad else [0]):
            x = deep + np.outer(t, u) + rad * (np.cos(th) * e1 + np.sin(th) * e2)
            prof = np.maximum(prof, map_coordinates(CT, (Ai @ np.c_[x, np.ones(len(x))].T)[:3], order=1, cval=-1000))
    ps = gaussian_filter1d(prof, 3); pk, _ = find_peaks(ps, distance=25, prominence=max(150, 0.1 * METAL))
    run = [pk[0]] if len(pk) else []
    for p in pk[1:]:
        if abs((t[p] - t[run[-1]]) - SPACING) <= 0.7: run.append(p)
        else: break
    xb = vox(deep + np.outer(t, u), bm); inb = BM0[tuple(np.clip(xb, 0, np.array(BM0.shape) - 1).T)]
    s.update(t=t, prof=ps, run=run, n=len(run), exit_t=t[inb].max() if inb.any() else t.max(),
             contacts=deep + np.outer(t[run], u), deep_region=region(deep), entry_region=region(ent))
    shafts.append(s)
shafts.sort(key=lambda s: -s["entry"][1])                       # front to back by entry point
with open(f"{out}/ct_shafts.tsv", "w") as f:
    f.write("ct_shaft\tcontacts\tentry_R\tentry_A\tentry_S\tdeep_R\tdeep_A\tdeep_S\tdeep_region\n")
    for i, s in enumerate(shafts):
        f.write(f"{i}\t{s['n']}\t" + "\t".join(f"{x:.1f}" for x in list(s["entry"]) + list(s["deep"])) + f"\t{s['deep_region']}\n")
print(f"\nCT shafts found: {len(shafts)} (front to back by entry point; scanner RAS mm)")
for i, s in enumerate(shafts):
    print(f"  #{i:2d}: {s['n']:2d} contacts | entry A={s['entry'][1]:6.1f} S={s['entry'][2]:6.1f} | deep end: {s['deep_region']}")

fig, axes = plt.subplots(len(shafts), 1, figsize=(13, 1.5 * len(shafts)), sharex=True, squeeze=False)
for ax, (i, s) in zip(axes[:, 0], enumerate(shafts)):
    ax.plot(s["t"], s["prof"], lw=1, color="k"); ax.plot(s["t"][s["run"]], s["prof"][s["run"]], "o", color="tab:red", ms=3)
    ax.axvline(s["exit_t"], color="tab:blue", lw=0.8, ls="--"); ax.set_ylabel(f"#{i}", rotation=0, labelpad=15)
    ax.text(0.995, 0.8, f"{s['n']} contacts | deep end: {s['deep_region']}", transform=ax.transAxes, ha="right", fontsize=8)
axes[-1, 0].set_xlabel("mm from deep tip (red = counted contacts; blue dashed = leaves the brain mask)")
plt.tight_layout(); plt.savefig(f"{out}/ct_shaft_profiles.png", dpi=90)

# 4. YAEL shafts vs CT shafts
if elec:
    rows = list(csv.DictReader(open(elec)))
    by = {}
    for r in rows: by.setdefault(r["LabelPrefix"], []).append(r)
    allct = np.vstack([s["contacts"] for s in shafts]); owner = np.concatenate([[i] * s["n"] for i, s in enumerate(shafts)])
    print(f"\nYAEL vs CT ({len(rows)} contacts, {len(by)} shafts):")
    res, used = [], {}
    for pre, g in by.items():
        g.sort(key=lambda r: int(r["ContactOrder"])); X = np.array([[float(r["T1R"]), float(r["T1A"]), float(r["T1S"])] for r in g])
        dist = np.linalg.norm(X[:, None] - allct[None], axis=2); i = int(np.bincount(owner[dist.argmin(1)]).argmax())
        C = shafts[i]["contacts"]; dd = np.linalg.norm(X[:, None] - C[None], axis=2).min(1)
        sp = np.linalg.norm(np.diff(X, axis=0), axis=1)
        deepest = np.linalg.norm(X[0] - shafts[i]["deep"]) < np.linalg.norm(X[-1] - shafts[i]["deep"])
        flags = []
        if len(g) != shafts[i]["n"]: flags.append(f"CT shows {shafts[i]['n']} contacts")
        if dd.max() > 1.5: flags.append(f"{g[int(dd.argmax())]['Label']} is {dd.max():.1f} mm from any CT contact")
        if sp.min() < SPACING - 0.8 or sp.max() > SPACING + 0.8: flags.append(f"spacing {sp.min():.1f}-{sp.max():.1f} mm")
        if not deepest: flags.append("contact 1 is not the deepest")
        used.setdefault(i, []).append(pre)
        res.append(dict(shaft=pre, n=len(g), ct_shaft=i, ct_contacts=shafts[i]["n"], median_mm=round(float(np.median(dd)), 2),
                        max_mm=round(float(dd.max()), 2), spacing=f"{sp.min():.2f}-{sp.max():.2f}", contact1_deepest=deepest,
                        deep_region=shafts[i]["deep_region"], flags="; ".join(flags) or "ok"))
        print(f"  {pre:3s} {len(g):2d} contacts -> CT #{i:2d} ({shafts[i]['n']:2d}) | median {np.median(dd):.2f} mm, max {dd.max():.2f} mm | {res[-1]['flags']}")
    for i, pres in used.items():
        if len(pres) > 1: print(f"  !! CT shaft #{i} claimed by more than one YAEL shaft: {', '.join(pres)}")
    free = [i for i in range(len(shafts)) if i not in used]
    if free: print(f"  CT shafts with no YAEL shaft: {', '.join('#%d (%d contacts)' % (i, shafts[i]['n']) for i in free)}")
    with open(f"{out}/yael_vs_ct.tsv", "w") as f:
        w = csv.DictWriter(f, fieldnames=list(res[0]), delimiter="\t"); w.writeheader(); w.writerows(res)
print(f"\nwrote {out}/ct_shafts.tsv, ct_shaft_profiles.png" + (", yael_vs_ct.tsv" if elec else ""))
