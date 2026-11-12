"""List the DICOM series in a scan folder and suggest which one is the pre-implant T1 and which the post-implant CT.

    PY dicom_series.py <folder> [--dcm2niix PATH]

<folder> is a subject's MR or CT folder, e.g. Scans/MR, Scans/MR/dicom, Scans/CT/IMAGES or
"IMAGING/<SUBJ> post-implant CT bone". Two layouts are handled:
  - one subfolder per series (SER00001, SER00002, ...): only the first 2 files of each series are read,
    so this is fast even over the lab share;
  - one flat folder of images (IMAGES/IM00001 ...): every header is read (fine for a few hundred files).
Uses dcm2niix (shipped with YAEL) to read the headers; no image is converted and nothing is written
outside a temporary folder.

Rules behind the suggestion (check them yourself; the script only ranks):
  T1:  MR, description says MPRAGE / T1 / SPGR / BRAVO; NOT post-contrast (POST, GAD, +C) and NOT a
       reformat (_MPR_Sag/_MPR_Cor, DERIVED); most slices, slice thickness <= 1.2 mm. recon-all wants the
       plain pre-contrast 3D T1 acquired before the implant.
  CT:  CT, thin slices (<= 1 mm), most slices, "bone" kernels preferred; NOT topogram/scout, NOT coronal or
       sagittal reformats, NOT dose report. The CT must be after the implant (electrodes visible): check
       with ct_t1_preview.py after converting.
"""
import argparse, glob, os, re, shutil, subprocess, sys, tempfile

ap = argparse.ArgumentParser()
ap.add_argument("folder")
ap.add_argument("--dcm2niix", default=os.path.expanduser("~/Library/r-rpymat/miniconda/envs/rpymat-conda-env/bin/dcm2niix"))
a = ap.parse_args()
if not os.path.exists(a.dcm2niix): a.dcm2niix = shutil.which("dcm2niix") or sys.exit("dcm2niix not found (pass --dcm2niix)")

root = a.folder
for sub in ("dicom", "IMAGES", "DICOM"):
    if os.path.isdir(os.path.join(root, sub)): root = os.path.join(root, sub); break
entries = sorted(e for e in os.listdir(root) if not e.startswith("."))
series_dirs = [e for e in entries if os.path.isdir(os.path.join(root, e))]
tmp = tempfile.mkdtemp()
rows = []

def field(text, key):
    """One field from a dcm2niix sidecar. Read as text: dcm2niix can write invalid JSON (e.g. CT kernel 'Hr44s\\3')."""
    m = re.search(r'"%s":\s*(\[[^\]]*\]|"(?:[^"\\]|\\.)*"|[^,\n]+)' % key, text)
    if not m: return ""
    v = m.group(1).strip()
    return [x.strip(' "') for x in v[1:-1].split(",")] if v.startswith("[") else v.strip('"')

def run(src, n_override=None, label=None):
    """Header sidecars for every series in src. With n_override (sampled files) only headers are read;
    without it (a flat folder) the images are converted into the temp folder to count slices per series."""
    out = os.path.join(tmp, "out"); shutil.rmtree(out, ignore_errors=True); os.makedirs(out)
    cmd = [a.dcm2niix, "-b", "o" if n_override else "y", "-z", "n", "-f", "%s_%d", "-o", out, src]
    p = subprocess.run(cmd, capture_output=True, text=True, errors="replace")
    counts = {}
    for line in p.stdout.splitlines():        # "Convert 192 DICOM as /tmp/out/14_AXIAL_MPRAGE_PRE (256x256x192x1)"
        m = re.match(r"Convert (\d+) DICOM as (.+?)(?: \(\d+x.*\))?$", line.strip())
        if m: counts[os.path.basename(m.group(2))] = int(m.group(1))
    for js in sorted(glob.glob(os.path.join(out, "*.json"))):
        t = open(js, errors="replace").read(); base = os.path.basename(js)[:-5]
        rows.append(dict(folder=label or "", n=n_override or counts.get(base, 0), num=field(t, "SeriesNumber"),
                         desc=field(t, "SeriesDescription") or field(t, "ProtocolName"), mod=field(t, "Modality"),
                         thick=field(t, "SliceThickness"), itype="/".join(field(t, "ImageType") or [])))

if series_dirs:
    for s in series_dirs:
        files = sorted(f for f in os.listdir(os.path.join(root, s)) if not f.startswith("."))
        if not files: continue
        sample = os.path.join(tmp, "sample"); shutil.rmtree(sample, ignore_errors=True); os.makedirs(sample)
        for f in files[:2]: shutil.copy(os.path.join(root, s, f), sample)
        run(sample, n_override=len(files), label=s)
else:
    run(root)
shutil.rmtree(tmp, ignore_errors=True)
if not rows: sys.exit(f"no DICOM series found in {root}")

def t1_score(r):
    d = r["desc"].upper()
    if r["mod"] != "MR" or not re.search(r"MPRAGE|MP-RAGE|T1|SPGR|BRAVO|TFL", d): return None
    if re.search(r"POST|GAD|\+C|C\+|CONTRAST", d) or re.search(r"_MPR|MPR_|REFORMAT", d) or "DERIVED" in r["itype"]: return None
    try: th = float(r["thick"])
    except (TypeError, ValueError): th = 1.0
    return None if th > 1.2 or r["n"] < 100 else r["n"]

def ct_score(r):
    d = r["desc"].upper()
    if r["mod"] != "CT" or re.search(r"TOPO|SCOUT|DOSE|PROTOCOL|CORONAL|SAGITTAL|\bCOR\b|\bSAG\b", d): return None
    try: th = float(r["thick"])
    except (TypeError, ValueError): th = 1.0
    if th > 1.0 or r["n"] < 100: return None
    return r["n"] + (10000 if "BONE" in d or re.search(r"H[R]?6\d|H[R]?70", d) else 0)

print(f"{'series':10s} {'n':>5s}  {'mod':3s} {'mm':>5s}  description")
for r in rows:
    print(f"{(r['folder'] or str(r['num'])):10s} {r['n']:5d}  {r['mod']:3s} {str(r['thick'])[:5]:>5s}  {r['desc']}")
for name, fn in (("T1 for recon-all", t1_score), ("CT for localization", ct_score)):
    c = [(fn(r), r) for r in rows]; c = [x for x in c if x[0] is not None]
    if c:
        best = max(c, key=lambda x: x[0])[1]
        print(f"\nSuggested {name}: {best['folder'] or best['num']}  '{best['desc']}' ({best['n']} images, {best['thick']} mm)")
    else:
        print(f"\nNo series qualifies as {name} here.")
print("\nConvert the chosen series with dcm2niix (see the skill/manual), then run ct_t1_preview.py to confirm.")
