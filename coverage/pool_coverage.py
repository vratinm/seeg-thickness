#!/usr/bin/env python3
"""
pool_coverage.py: pool per-subject coverage summaries and find patients with
enough thickness-eligible contacts in the regions of interest.

Reads every *_coverage_summary.csv written by per_subject_coverage.py and writes:
  {out}_eligible_counts.csv   patients x regions table of thickness-eligible contact counts
  {out}_selected.csv          patients meeting the ROI / minimum-count criteria, with per-ROI counts
                              (joined to --clinical-csv if given)

Imaging only says where contacts are. Clinical inclusion criteria (diagnosis,
TLE vs other, age, ...) come ONLY from --clinical-csv; nothing here infers them.

Example:
  python pool_coverage.py --summary-dir outputs \
      --rois superiortemporal middletemporal inferiortemporal fusiform \
      --min-eligible 2 --hemi lh --out outputs/pooled
"""

import argparse
import glob
import os

import pandas as pd


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--summary-dir", required=True, help="folder with *_coverage_summary.csv files")
    ap.add_argument("--rois", nargs="+", required=True,
                    help="region names as they appear in the summaries (Desikan-Killiany names, e.g. superiortemporal)")
    ap.add_argument("--min-eligible", type=int, default=1,
                    help="minimum thickness-eligible contacts required in EACH ROI")
    ap.add_argument("--hemi", choices=["lh", "rh", "both"], default="both",
                    help="count lh only, rh only, or both hemispheres combined")
    ap.add_argument("--clinical-csv", default=None,
                    help="optional patient-level sheet (diagnosis, age, ...) with a 'subject' column")
    ap.add_argument("--out", required=True, help="output path prefix, e.g. outputs/pooled")
    a = ap.parse_args()

    files = sorted(glob.glob(os.path.join(a.summary_dir, "*_coverage_summary.csv")))
    assert files, f"no *_coverage_summary.csv files in {a.summary_dir}"
    S = pd.concat([pd.read_csv(f) for f in files], ignore_index=True)
    if a.hemi != "both":
        S = S[S.hemisphere == a.hemi]

    # Patients x regions table of eligible counts (hemispheres summed when --hemi both)
    table = S.pivot_table(index="subject", columns="region", values="n_thickness_eligible",
                          aggfunc="sum", fill_value=0)
    os.makedirs(os.path.dirname(a.out) or ".", exist_ok=True)
    table.to_csv(f"{a.out}_eligible_counts.csv")

    # Selection: every ROI must have at least --min-eligible contacts
    for roi in a.rois:
        if roi not in table.columns:
            print(f"note: no subject has contacts labelled '{roi}'; check spelling against the summaries")
            table[roi] = 0
    roi_counts = table[a.rois]
    selected = roi_counts[(roi_counts >= a.min_eligible).all(axis=1)].reset_index()

    if a.clinical_csv:
        clin = pd.read_csv(a.clinical_csv)
        assert "subject" in clin.columns, "--clinical-csv needs a 'subject' column"
        selected = selected.merge(clin, on="subject", how="left")

    selected.to_csv(f"{a.out}_selected.csv", index=False)
    print(f"{len(files)} subject summaries read; hemisphere filter: {a.hemi}")
    print(f"ROIs: {', '.join(a.rois)}; minimum eligible per ROI: {a.min_eligible}")
    print(f"{len(selected)} subject(s) meet the criteria:")
    print(selected.to_string(index=False) if len(selected) else "  (none)")


if __name__ == "__main__":
    main()
