"""Find everything the pipeline needs for one subject on the lab share, wherever it is filed.

    python3 find_subject_data.py <SUBJ> [--share /Volumes/fsmresfiles/NeurologicalSurgery/Hsieh_Lab]

Subjects are filed in different layouts depending on when they were collected:
  DATA/Data Drop <SUBJ>/      newest subjects: scans dropped here before filing ("<SUBJ> MRI T1 Ax", "<SUBJ> post-implant CT bone")
  DATA/NMH/<SUBJ>/            newer NM subjects: <SUBJ>_RECON/, IMAGING/ or "<SUBJ> T1 MRI"/"post-implant CT" folders,
                              or Scans/{MR,CT}/ + Recon/
  LJDATA/NMH/<SUBJ>/          older NM subjects: Scans/, Recon/freesurfer/freesurfer, Recon/Recon_<date>/FT_Pipeline
  LJDATA/LCH/<SUBJ>/          Lurie Children's (LC) subjects, same layout as LJDATA/NMH
Prints, for every copy found: T1 and CT sources, finished FreeSurfer recons (with version and status),
FieldTrip localizations, electrode notes, implant plans/slides and EDFs. Reads only folder listings and
small text files, so it is safe to run over the share. Nothing is modified.
"""
import argparse, glob, os, re, sys

ap = argparse.ArgumentParser()
ap.add_argument("subj"); ap.add_argument("--share")
a = ap.parse_args()
S = a.subj

shares = [a.share] if a.share else sorted(glob.glob("/Volumes/fsmresfiles*/NeurologicalSurgery/Hsieh_Lab"))
shares = [s for s in shares if s and os.path.isdir(s)]
if not shares:
    sys.exit("Lab share not mounted. Finder > Go > Connect to Server > smb://fsmresfiles.fsm.northwestern.edu/fsmresfiles "
             "(GlobalProtect VPN first if off campus).")
share = shares[0]
if len(shares) > 1: print(f"note: several share mount points {shares}; using {share}")

def g(*parts):
    return sorted(set(glob.glob(os.path.join(*parts))))

def first_line(p, last=False):
    try:
        with open(p, errors="replace") as f: lines = [l.strip() for l in f if l.strip()]
        return (lines[-1] if last else lines[0]) if lines else ""
    except OSError: return ""

def recon_info(d):
    status = first_line(os.path.join(d, "scripts", "recon-all-status.log"), last=True)
    ver = first_line(os.path.join(d, "scripts", "build-stamp.txt"))
    ver = re.sub(r"^freesurfer-", "", ver)[:60]
    surf = os.path.join(d, "surf")
    has = {k: any(os.path.exists(os.path.join(surf, f"{h}.{k}")) or os.path.exists(os.path.join(surf, f"{h}.{k}.T1")) for h in ("lh", "rh"))
           for k in ("white", "pial", "thickness")}
    ok = "finished without error" in status
    return f"{'FINISHED' if ok else 'NOT FINISHED'} | FreeSurfer {ver or '?'} | surfaces: " + ", ".join(k for k, v in has.items() if v)

roots = [r for r in (os.path.join(share, "DATA", "NMH", S), os.path.join(share, "DATA", f"Data Drop {S}"), os.path.join(share, "LJDATA", "NMH", S),
                     os.path.join(share, "LJDATA", "LCH", S), os.path.join(share, "LJDATA", S)) if os.path.isdir(r)]
if not roots: sys.exit(f"{S}: no folder under DATA/NMH, LJDATA/NMH, LJDATA/LCH or LJDATA in {share}")

for r in roots:
    print(f"\n=== {os.path.relpath(r, share)}")
    # imaging sources
    mr = g(r, "Scans", "MR") + g(r, "IMAGING", "*T1*") + g(r, "IMAGING", "*MR*") + g(r, f"{S} T1 MRI") + g(r, f"{S} MRI*")
    ct = g(r, "Scans", "CT") + g(r, "Scans", S, "CT") + g(r, "IMAGING", "*CT*") + g(r, f"{S} post-implant CT*")
    nii = g(r, "Scans", "MR", "*.nii*") + g(r, "Recon", "*", "3D_Images", "MR", "*.nii*")
    for lab, lst in (("MRI (DICOM folders)", mr), ("CT (DICOM folders)", ct), ("MRI NIfTI already made", nii)):
        print(f"  {lab}: " + ("; ".join(os.path.relpath(p, r) for p in lst) if lst else "none found"))
    # recons
    recons = (g(r, f"{S}_RECON") + g(r, "Recon", "freesurfer", "freesurfer") + g(r, "Recon", "freesurfer")
              + g(r, "Recon", "*", "3D_Images", "freesurfer_pre-op*", "freesurfer") + g(r, "Recon", "*", "freesurfer"))
    recons = [d for d in recons if os.path.isdir(os.path.join(d, "scripts"))]
    print("  FreeSurfer recons:" + ("" if recons else " none finished on the share (check Quest: /projects/p32942/*fs_subjects*)"))
    for d in recons: print(f"    {os.path.relpath(d, r)}: {recon_info(d)}")
    # localizations and notes
    ft = g(r, "Recon", "Recon_*", "FT_Pipeline", "Electrodes", "*elec*") + g(r, "Recon", "FT_Pipeline", "Electrodes", "*elec*")
    yael = g(r, "YAEL_localization", "*")
    print("  FieldTrip/YAEL localization: " + ("; ".join(os.path.relpath(p, r) for p in ft + yael) if ft + yael else "none"))
    notes = g(r, "*Elec_Notes*.xlsx") + g(r, "Recon", "*", "Notes", "*.xlsx")
    print("  Electrode notes (contact names + coordinates): " + ("; ".join(os.path.relpath(p, r) for p in notes) if notes else "none"))
    plans = g(r, "*EPMC*.pptx") + g(r, "Info", "*.pptx") + g(r, "Info", "*.pdf") + g(r, "*implant*") + g(r, "*Implant*")
    plans += g(share, "DATA", "NM27-35 ppts", f"{S} *.pptx")
    plans = [p for p in plans if not os.path.basename(p).startswith("~$")]
    print("  Implant plan / clinical slides: " + ("; ".join(os.path.relpath(p, share) for p in plans) if plans else "none")
          + ("  (in LC decks the implant diagram is usually the last slide)" if "/LCH/" in r and plans else ""))
    edfs = [p for p in g(r, "*.edf") + g(r, "*", "*.edf") + g(r, "*", "*", "*.edf") + g(r, "Recon", "*", "Datafiles", "*.edf")]
    edfs = sorted(set(edfs))[:8]
    print("  EDF recordings: " + ("; ".join(f"{os.path.relpath(p, r)} ({os.path.getsize(p) / 1e9:.1f} GB)" for p in edfs) if edfs else "none"))

print("\nNext: list the DICOM series with dicom_series.py to pick the pre-implant T1 and the post-implant CT.")
