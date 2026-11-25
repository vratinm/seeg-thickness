"""Place sEEG contacts automatically along CT shaft lines.

    python autoplace_contacts.py <raw_dir>/<SUBJ>/rave-imaging <ct_shafts.tsv> <shaft_map.tsv> <out.csv> [<electrodes_unsaved.csv>]

ct_shafts.tsv   from ct_shaft_check.py (one straight line per shaft found in the CT: deep end and entry, scanner RAS)
shaft_map.tsv   columns shaft, contacts, ct_shaft: which CT line carries which shaft letter and how many contacts
                (contacts from the EDF channel list; letters from the implant deck or the NMH convention)
out.csv         one row per contact: shaft, contact (1 = deepest), scanner RAS (R, A, S), FreeSurfer tkrRAS (x, y, z),
                method, fit quality.
electrodes_unsaved.csv (optional): YAEL's plan for the subject. Its coordinates are filled in (backup kept beside
                it), so YAEL opens with every contact placed; then recompute FreeSurfer labels per group and save.

Per shaft:
 1. follow the metal: re-centre the CT line every 1 mm on the local metal centroid (handles slight bending)
 2. sample the CT along that path (maximum in a 1.2 mm tube) and find where the metal starts at the deep end
 3. fit the contact pattern to the brightness profile: evenly spaced (pitch 3.2 to 3.9 mm) or, for 10/12/15/16/18
    contacts, equal groups separated by a larger gap (e.g. 3 groups of 5); the better-scoring pattern wins
 4. if the profile has no contrast (CT saturated, contacts merged into one rod) place the contacts at the
    calibrated tip offset with 3.5 mm spacing and flag them as estimated
Positions are only as good as the CT line and the shaft letter assignment; always review validation frames.
"""
import csv, sys
import numpy as np, nibabel as nib
from scipy.ndimage import map_coordinates, gaussian_filter1d

# metal onset -> centre of contact 1 for saturated shafts: 0.96 mm plus blur along the CT slice direction
# (fitted on 76 hand-placed shafts, NM27-NM32: offset = 0.96 + 1.36 * |cos(shaft, slice axis)| * slice thickness)
TIP_OFFSET_BASE_MM, TIP_OFFSET_SLICE_GAIN = 0.96, 1.36
# shaft types the lab's hand placements show as grouped (contacts per group, groups, centre-to-centre gap in mm);
# used only when the CT is saturated and the groups cannot be seen
KNOWN_PATTERNS = {("Y", 15): (3, 5, 13.1)}
SAT_PITCH_MM = 3.5        # spacing used when contacts are not visible
MIN_CONTRAST = 0.10       # peak-trough contrast (fraction of metal range) below which a profile counts as saturated
GROUPINGS = {10: [(2, 5)], 12: [(2, 6), (3, 4)], 15: [(3, 5)], 16: [(2, 8)], 18: [(3, 6)]}


class CTVolume:
    def __init__(self, imaging_dir):
        ct = nib.load(f"{imaging_dir}/coregistration/CT_RAW.nii.gz")
        self.data = np.asanyarray(ct.dataobj).astype(np.float32)
        if np.nanpercentile(self.data, 1) >= 0:          # stored without the HU offset
            self.data -= 1024
        A = np.loadtxt(f"{imaging_dir}/coregistration/CT_IJK_to_MR_RAS.txt")
        self.ras2ijk = np.linalg.inv(A)
        sizes = np.linalg.norm(A[:3, :3], axis=0)
        k = int(np.argmax(sizes)) if sizes.max() - sizes.min() > 0.05 else 2
        self.slice_dir, self.slice_mm = A[:3, k] / sizes[k], float(sizes[k])
        t1 = nib.load(f"{imaging_dir}/fs/mri/T1.mgz")
        self.scanner2tkr = t1.header.get_vox2ras_tkr() @ np.linalg.inv(t1.affine)
        bm = nib.load(f"{imaging_dir}/fs/mri/brainmask.mgz")
        inside = np.asanyarray(bm.dataobj) > 0
        ijk = np.argwhere(inside[::3, ::3, ::3]) * 3
        ras = (bm.affine @ np.c_[ijk, np.ones(len(ijk))].T)[:3].T
        v = self.sample(ras)
        metal = v[v > 2000]
        self.top = float(np.percentile(metal, 99.5)) if len(metal) > 50 else float(self.data.max())
        self.base = 0.0

    def sample(self, ras, order=1):
        ijk = (self.ras2ijk @ np.c_[ras, np.ones(len(ras))].T)[:3]
        return map_coordinates(self.data, ijk, order=order, cval=-1000)

    def to_tkr(self, ras):
        return (self.scanner2tkr @ np.c_[ras, np.ones(len(ras))].T)[:3].T


def _perp(u):
    e1 = np.cross(u, [1.0, 0, 0])
    if np.linalg.norm(e1) < 0.2:
        e1 = np.cross(u, [0, 1.0, 0])
    e1 /= np.linalg.norm(e1)
    return e1, np.cross(u, e1)


def follow_path(ct, deep, entry, length):
    """Re-centred path along the shaft, sampled every 0.1 mm from 8 mm beyond the deep end."""
    u = (entry - deep) / np.linalg.norm(entry - deep)
    e1, e2 = _perp(u)
    g = np.linspace(-2.5, 2.5, 11)
    disc = np.array([(a, b) for a in g for b in g if a * a + b * b <= 6.3])
    thr = 0.4 * ct.top
    tc = np.arange(-8.0, length, 1.0)
    cen = []
    for t in tc:
        x = deep + t * u + disc[:, :1] * e1 + disc[:, 1:] * e2
        w = np.clip(ct.sample(x) - thr, 0, None)
        cen.append((x * w[:, None]).sum(0) / w.sum() if w.sum() > 0 else deep + t * u)
    cen = np.array(cen)
    # keep the path straight where the metal is missing; smooth single-slice noise
    cen = np.array([gaussian_filter1d(cen[:, k], 1.5, mode="nearest") for k in range(3)]).T
    t = np.arange(tc[0], tc[-1], 0.1)
    P = np.array([np.interp(t, tc, cen[:, k]) for k in range(3)]).T
    prof = np.full(len(t), -1e9)
    for rad in (0.0, 0.6, 1.2):
        for th in (np.linspace(0, 2 * np.pi, 8, endpoint=False) if rad else [0.0]):
            prof = np.maximum(prof, ct.sample(P + rad * (np.cos(th) * e1 + np.sin(th) * e2)))
    return t, P, prof


def metal_onset(t, p):
    """Start of the metal run that contains (or begins just past) the CT line's deep end."""
    above = gaussian_filter1d(p, 2) > 0.5
    runs, start = [], None
    for i, a in enumerate(above):
        if a and start is None:
            start = i
        if (not a or i == len(above) - 1) and start is not None:
            runs.append((start, i)); start = None
    # a single contact is about 2 mm long and looks shorter once blurred, so accept runs from 0.8 mm
    runs = [(a, b) for a, b in runs if t[b] - t[a] >= 0.8]
    if not runs:
        return 0.0
    # the CT line's deep end (t = 0) comes from the deepest metal, so the tip is the run starting nearest to it;
    # metal from a neighbouring shaft a few mm beyond the tip is ignored this way
    near = [(abs(t[a]), a) for a, b in runs if -6.0 <= t[a] <= 6.0]
    if near:
        return float(t[min(near)[1]])
    later = [(a, b) for a, b in runs if t[a] > 0]
    return float(t[later[0][0]]) if later else float(t[runs[-1][0]])


def _offsets(n, pitch, groups=None, gap=None):
    if not groups:
        return pitch * np.arange(n)
    g, m = groups
    return np.array([gi * ((m - 1) * pitch + gap) + k * pitch for gi in range(g) for k in range(m)])


def fit_comb(t, p, n, onset):
    ps = gaussian_filter1d(p, 2)
    f = lambda x: np.interp(x, t, ps, left=0, right=0)
    best = None
    models = [None] + GROUPINGS.get(n, [])
    for groups in models:
        gaps = [None] if groups is None else np.arange(6.0, 16.01, 0.25)
        for gap in gaps:
            for pitch in np.arange(3.2, 3.91, 0.02):
                off = _offsets(n, pitch, groups, gap)
                mids = np.array([o + pitch / 2 for i, o in enumerate(off[:-1]) if off[i + 1] - o < pitch + 0.01])
                for t0 in np.arange(onset - 0.5, onset + 3.0, 0.05):
                    peaks = f(t0 + off).mean(); trough = f(t0 + mids).mean() if len(mids) else 0.0
                    score = peaks - trough
                    if groups is not None:                # gaps must actually be dark, not just unconstrained
                        gl = [t0 + off[i] + (off[i + 1] - off[i]) / 2 for i in range(n - 1) if off[i + 1] - off[i] > pitch + 0.01]
                        score -= 0.5 * max(0.0, f(np.array(gl)).mean() - trough)
                        score -= 0.02                     # small penalty for the extra freedom
                    if best is None or score > best[0]:
                        best = (score, t0, pitch, groups, gap, peaks - trough)
    return best


def refine_contacts(ct, X, u, along=True, max_move=1.2):
    """Move each contact to the brightness centre of its own blob (perpendicular only when along=False)."""
    g = np.arange(-1.75, 1.76, 0.25)
    grid = np.array([(a, b, c) for a in g for b in g for c in g if a * a + b * b + c * c <= 1.75 ** 2])
    Y = X.copy()
    for _ in range(2):
        for i in range(len(Y)):
            pts = Y[i] + grid; v = ct.sample(pts); w = np.clip(v - 0.6 * v.max(), 0, None)
            if w.sum() <= 0:
                continue
            d = (pts * w[:, None]).sum(0) / w.sum() - Y[i]
            if not along:
                d -= (d @ u) * u
            Y[i] = Y[i] + d
        mv = np.linalg.norm(Y - X, axis=1)
        Y[mv > max_move] = X[mv > max_move]               # never jump onto a neighbouring contact
    return Y


def place_shaft(ct, deep, entry, n, letter=None, pattern=None):
    length = max(np.linalg.norm(entry - deep), n * 4.0) + 20
    t, P, prof = follow_path(ct, deep, entry, length)
    # scale to this shaft's own brightness: contacts on some shafts are much dimmer than the CT's brightest metal
    local_top = float(np.percentile(prof[(t >= -2) & (t <= n * 3.6 + 5)], 98))
    top = min(ct.top, local_top) if local_top > 0.15 * ct.top else ct.top
    p = np.clip((prof - ct.base) / (top - ct.base), -0.5, 1.2)
    onset = metal_onset(t, p)
    score, t0, pitch, groups, gap, contrast = fit_comb(t, p, n, onset)
    u = (entry - deep) / np.linalg.norm(entry - deep)
    saturated = contrast < MIN_CONTRAST
    if saturated:
        off = TIP_OFFSET_BASE_MM + TIP_OFFSET_SLICE_GAIN * abs(float(u @ ct.slice_dir)) * ct.slice_mm
        pat = pattern or KNOWN_PATTERNS.get((letter, n))
        groups, gap = ((pat[0], pat[1]), pat[2]) if pat else (None, None)
        t0, pitch = onset + off, SAT_PITCH_MM
        method = "estimated: CT saturated, " + (f"{groups[0]} groups of {groups[1]} (lab pattern)" if groups else "even spacing") + " from the tip"
    else:
        method = "fitted to CT peaks" + (f", {groups[0]} groups of {groups[1]}, gap {gap:.2f} mm" if groups else "")
    tk = t0 + _offsets(n, pitch, groups, gap)
    X = np.array([np.interp(tk, t, P[:, k]) for k in range(3)]).T
    X = refine_contacts(ct, X, u, along=not saturated)
    return X, dict(method=method, onset_mm=round(onset, 2), tip_offset_mm=round(t0 - onset, 2), pitch_mm=round(pitch, 3),
                   groups="" if not groups else f"{groups[0]}x{groups[1]}", gap_mm="" if gap is None else round(gap, 2),
                   contrast=round(float(contrast), 3))


def read_lines(path):
    out = {}
    for r in csv.DictReader(open(path), delimiter="\t"):
        out[r["ct_shaft"]] = (np.array([float(r[k]) for k in ("deep_R", "deep_A", "deep_S")]),
                              np.array([float(r[k]) for k in ("entry_R", "entry_A", "entry_S")]))
    return out


def write_yael_plan(plan_csv, placed_csv):
    """Fill Coord/OrigCoord (tkrRAS) of a YAEL electrodes_unsaved.csv from out.csv. Keeps every other column."""
    rows = list(csv.DictReader(open(plan_csv)))
    pos = {(r["shaft"], int(r["contact"])): r for r in csv.DictReader(open(placed_csv))}
    for r in rows:
        q = pos[(r["LabelPrefix"], int(r["ContactOrder"]))]
        for a, b in (("x", "Coord_x"), ("y", "Coord_y"), ("z", "Coord_z")):
            r[b] = q[a]
            if "Orig" + b in r:
                r["Orig" + b] = q[a]
    with open(plan_csv, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0])); w.writeheader(); w.writerows(rows)   # R reads TRUE/FALSE unquoted


def main(imaging, lines_tsv, map_tsv, out_csv, yael_plan=None):
    ct = CTVolume(imaging); lines = read_lines(lines_tsv); out = []
    for r in csv.DictReader(open(map_tsv), delimiter="\t"):
        deep, entry = lines[r["ct_shaft"]]
        pat = r.get("pattern") or None
        pat = tuple(float(v) for v in pat.split(":")) if pat else None    # e.g. 3:5:13.1
        if pat: pat = (int(pat[0]), int(pat[1]), pat[2])
        X, info = place_shaft(ct, deep, entry, int(r["contacts"]), letter=r["shaft"], pattern=pat)
        tkr = ct.to_tkr(X)
        for k in range(len(X)):
            out.append(dict(shaft=r["shaft"], contact=k + 1, R=X[k, 0], A=X[k, 1], S=X[k, 2], x=tkr[k, 0], y=tkr[k, 1], z=tkr[k, 2], **info))
        print(r["shaft"], info)
    with open(out_csv, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(out[0])); w.writeheader(); w.writerows(out)
    if yael_plan:
        import shutil, time
        backup = yael_plan.replace(".csv", time.strftime("_before_autoplace_%Y%m%d_%H%M%S.csv"))
        shutil.copy2(yael_plan, backup)
        write_yael_plan(yael_plan, out_csv)
        print(f"filled {yael_plan} (backup {backup})")


if __name__ == "__main__":
    if len(sys.argv) < 5:
        sys.exit(__doc__)
    main(*sys.argv[1:6])
