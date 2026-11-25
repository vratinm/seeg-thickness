"""Compare automatic contact placement with existing hand placements.

    python validate_autoplace.py <ctlines_dir> <out_dir> NM27 NM28 ...

For each subject: every hand-placed shaft (YAEL electrodes.csv) is matched to the CT line that runs closest to its
contacts. The contacts are then placed automatically on that line with the hand-placed contact count, and each
automatic contact is compared with the hand-placed contact of the same number. This tests the placement itself;
naming shafts (which CT line is which letter) is a separate step and is not tested here.
Writes contacts.csv (one row per contact), shafts.csv (one row per shaft) and prints a summary.
"""
import csv, os, sys, time
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import autoplace_contacts as ap

lines_dir, out_dir, subjects = sys.argv[1], sys.argv[2], sys.argv[3:]
os.makedirs(out_dir, exist_ok=True)
RAW = os.path.expanduser("~/rave_data/raw_dir"); YAEL = os.path.expanduser("~/rave_data/data_dir/YAEL")
crow, srow = [], []
for S in subjects:
    t_start = time.time()
    ct = ap.CTVolume(f"{RAW}/{S}/rave-imaging")
    lines = ap.read_lines(f"{lines_dir}/{S}/ct_shafts.tsv")
    man = {}
    for r in csv.DictReader(open(f"{YAEL}/{S}/rave/meta/electrodes.csv")):
        x = np.array([float(r[k]) for k in ("T1R", "T1A", "T1S")])
        if np.allclose(x, 0):
            continue
        man.setdefault(r["LabelPrefix"], []).append((int(r["ContactOrder"]), x))
    for shaft, g in man.items():
        g.sort(key=lambda a: a[0]); M = np.array([x for _, x in g]); n = len(M)
        best = None
        for cid, (deep, entry) in lines.items():
            u = (entry - deep) / np.linalg.norm(entry - deep)
            d = np.linalg.norm((M - deep) - np.outer((M - deep) @ u, u), axis=1)
            if best is None or np.median(d) < best[0]:
                best = (float(np.median(d)), cid)
        row = dict(subject=S, shaft=shaft, n=n, ct_line=best[1], line_offset_mm=round(best[0], 2))
        if best[0] > 2.5:
            row.update(status="no CT line found for this shaft"); srow.append(row); continue
        deep, entry = lines[best[1]]
        # contact 1 should be at the CT line's deep end; if the hand placement numbers from the surface, note it
        flipped = np.linalg.norm(M[0] - deep) > np.linalg.norm(M[-1] - deep)
        X, info = ap.place_shaft(ct, deep, entry, n, letter=shaft)
        err = np.linalg.norm(X - M, axis=1)
        shift = {k: float(np.median(np.linalg.norm(X[max(0, k):n + min(0, k)] - M[max(0, -k):n - max(0, k)], axis=1)))
                 for k in (-1, 1)}
        row.update(status="placed", hand_numbered_from_surface=flipped, median_err_mm=round(float(np.median(err)), 2),
                   p90_err_mm=round(float(np.percentile(err, 90)), 2), max_err_mm=round(float(err.max()), 2),
                   off_by_one=bool(min(shift.values()) < 0.5 * np.median(err) and np.median(err) > 1.5), **info)
        srow.append(row)
        for k in range(n):
            crow.append(dict(subject=S, shaft=shaft, contact=g[k][0], err_mm=round(float(err[k]), 3), method=info["method"],
                             auto_R=X[k, 0], auto_A=X[k, 1], auto_S=X[k, 2], hand_R=M[k, 0], hand_A=M[k, 1], hand_S=M[k, 2]))
    e = np.array([c["err_mm"] for c in crow if c["subject"] == S])
    print(f"{S}: {sum(1 for r in srow if r['subject']==S and r['status']=='placed')}/{len(man)} shafts placed | "
          f"contacts {len(e)} | median {np.median(e):.2f} mm, 90% {np.percentile(e,90):.2f} mm, max {e.max():.2f} mm | {time.time()-t_start:.0f} s", flush=True)
for name, rows in (("contacts.csv", crow), ("shafts.csv", srow)):
    keys = list(dict.fromkeys(k for r in rows for k in r))
    with open(f"{out_dir}/{name}", "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=keys); w.writeheader(); w.writerows(rows)
e = np.array([c["err_mm"] for c in crow])
print(f"ALL: {len(e)} contacts | median {np.median(e):.2f} mm | 90% {np.percentile(e,90):.2f} mm | within 1 mm {np.mean(e<1)*100:.0f}% | within 2 mm {np.mean(e<2)*100:.0f}%")
