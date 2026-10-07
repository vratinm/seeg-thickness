#!/usr/bin/env python3
"""
per_subject_coverage.py: which electrode contacts sit in or near cortex where a
FreeSurfer cortical thickness value can be read, and in which regions.

For every contact this script:
  1. looks up the FreeSurfer volume label (aparc+aseg.mgz) at the contact,
  2. classifies the tissue (cortex / white matter / subcortical / outside),
  3. finds the nearest point on the cortical surface (midthickness) and reads
     the Desikan-Killiany label and the thickness there,
  4. decides whether the contact is "thickness-eligible".

Outputs (written only to --outdir):
  {subject}_contacts.csv           one row per contact
  {subject}_coverage_summary.csv   one row per region x hemisphere

Example:
  python per_subject_coverage.py --subject NM27 \
      --subjects-dir ~/rave_data/raw_dir/NM27/rave-imaging \
      --subject-folder fs \
      --electrodes inputs/NM27_contacts_scannerRAS_UNVERIFIED.csv \
      --coord-space scanner --outdir outputs

Background, for readers new to FreeSurfer
-----------------------------------------
* FreeSurfer uses two coordinate systems for the same brain, both in mm:
    - scanner RAS: the MRI scanner's world coordinates (what most NIfTI tools,
      CT co-registration and localization tools such as YAEL's T1/"scanner"
      columns use);
    - tkRAS (also "surface RAS" / "tkrRAS"): FreeSurfer's internal coordinates,
      centred on the conformed 256^3 volume. All surface files (lh.pial etc.)
      are stored in tkRAS.
  They differ by a translation (for conformed volumes). Using the wrong one
  silently shifts every contact, so the space must be stated with --coord-space.
* aparc+aseg.mgz is a volume: every 1 mm voxel holds an integer label (e.g.
  17 = Left-Hippocampus, 1030 = ctx-lh-superiortemporal).
* Thickness lives on the cortical surface, one value per vertex
  (surf/lh.thickness), measured by FreeSurfer as the distance between the
  white surface (gray/white boundary) and the pial surface (outer edge).
* Vertex i of lh.white and vertex i of lh.pial correspond, so their average is
  the "midthickness" surface, halfway through the cortex. We measure each
  contact's distance to cortex against midthickness.
"""

import argparse
import os
import re
import sys

import nibabel as nib
import numpy as np
import pandas as pd
from scipy.spatial import cKDTree

# ---------------------------------------------------------------------------
# Tissue classes. EDIT HERE to change how volume labels are grouped.
# Codes are FreeSurfer aparc+aseg labels (see FreeSurferColorLUT.txt).
# Anything not listed and not in a cortex range is classed "other".
# ---------------------------------------------------------------------------
TISSUE_CLASSES = {
    # Cortical gray matter: aparc cortex labels 1000-2999 (ctx-lh-*, ctx-rh-*),
    # plus generic Left/Right-Cerebral-Cortex (3, 42) where no parcel was assigned.
    "cortex": {"ranges": [(1000, 2999)], "codes": [3, 42]},
    # Cerebral white matter, hypointensities, and wmparc unsegmented WM.
    "white_matter": {"codes": [2, 41, 77, 5001, 5002]},
    # Subcortical gray matter. Hippocampus (17, 53) and amygdala (18, 54) have
    # no surface thickness; they are recorded but never thickness-eligible.
    "subcortical": {"codes": [
        17, 53,          # hippocampus
        18, 54,          # amygdala
        10, 49,          # thalamus
        11, 50,          # caudate
        12, 51,          # putamen
        13, 52,          # pallidum
        26, 58,          # accumbens
        28, 60,          # ventral diencephalon
        16,              # brainstem
        7, 8, 46, 47,    # cerebellum white matter / cortex
        31, 63,          # choroid plexus
        85,              # optic chiasm
    ]},
    # Outside the brain parenchyma: unlabeled (0), ventricles, CSF, vessels.
    "outside_csf": {"codes": [0, 4, 5, 14, 15, 24, 30, 43, 44, 62, 72]},
}
# Subcortical structures that are explicitly excluded from thickness.
NO_THICKNESS_CODES = {17, 53, 18, 54}
# Desikan-Killiany surface labels that are not real cortex (medial wall).
MEDIAL_WALL_LABELS = {"unknown", "corpuscallosum"}


def tissue_class(code):
    """Return the tissue class name for one aparc+aseg integer label."""
    for name, spec in TISSUE_CLASSES.items():
        if code in spec.get("codes", []):
            return name
        for lo, hi in spec.get("ranges", []):
            if lo <= code <= hi:
                return name
    return "other"


def read_lut(path):
    """Read FreeSurferColorLUT.txt into {code: name}."""
    lut = {}
    with open(path) as fh:
        for line in fh:
            parts = line.split()
            if len(parts) >= 2 and parts[0].isdigit():
                lut[int(parts[0])] = parts[1]
    return lut


def hemi_from_volume_name(name):
    """lh/rh from a volume label name such as ctx-lh-*, wm-rh-*, Left-*, Right-*."""
    n = name.lower()
    if n.startswith(("ctx-lh", "wm-lh", "left-", "ctx_lh")):
        return "lh"
    if n.startswith(("ctx-rh", "wm-rh", "right-", "ctx_rh")):
        return "rh"
    return ""


def electrode_from_contact(contact):
    """Electrode (shaft) name from a contact label: 'POL J10' -> 'J', 'EEG A1-Ref' -> 'A'."""
    m = re.match(r"^(?:POL |EEG )?([A-Za-z']+)\s*\d+", contact.strip())
    return m.group(1) if m else ""


def load_hemisphere(fs_dir, hemi):
    """Midthickness vertices (tkRAS mm), thickness and Desikan-Killiany names for one hemisphere."""
    white, _ = nib.freesurfer.read_geometry(os.path.join(fs_dir, "surf", f"{hemi}.white"))
    pial, _ = nib.freesurfer.read_geometry(os.path.join(fs_dir, "surf", f"{hemi}.pial"))
    assert white.shape == pial.shape, f"{hemi}.white and {hemi}.pial have different vertex counts"
    mid = (white + pial) / 2.0                                    # midthickness: halfway through cortex
    thick = nib.freesurfer.read_morph_data(os.path.join(fs_dir, "surf", f"{hemi}.thickness"))
    labels, _, names = nib.freesurfer.read_annot(os.path.join(fs_dir, "label", f"{hemi}.aparc.annot"))
    names = [n.decode() if isinstance(n, bytes) else n for n in names]
    vertex_label = np.array([names[i] if i >= 0 else "unknown" for i in labels])
    assert len(thick) == len(mid) == len(vertex_label), f"{hemi}: surface, thickness and annot sizes differ"
    return {"mid": mid, "tree": cKDTree(mid), "thickness": thick, "label": vertex_label}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--subject", required=True, help="subject ID used in output names, e.g. NM27")
    ap.add_argument("--subjects-dir", required=True, help="folder that contains the FreeSurfer subject folder")
    ap.add_argument("--subject-folder", default=None,
                    help="FreeSurfer folder name inside --subjects-dir if it is not the subject ID (e.g. 'fs' for RAVE)")
    ap.add_argument("--electrodes", required=True,
                    help="CSV with columns contact,x,y,z (optional: electrode, electrode_type)")
    ap.add_argument("--coord-space", required=True, choices=["tkr", "scanner"],
                    help="coordinate space of x,y,z: FreeSurfer tkRAS or scanner RAS (no default on purpose)")
    ap.add_argument("--outdir", required=True)
    ap.add_argument("--max-dist-mm", type=float, default=3.0,
                    help="max distance to midthickness for a non-cortex contact to be thickness-eligible")
    ap.add_argument("--lut", default=None, help="FreeSurferColorLUT.txt (default: $FREESURFER_HOME/FreeSurferColorLUT.txt)")
    a = ap.parse_args()

    fs_dir = os.path.join(os.path.expanduser(a.subjects_dir), a.subject_folder or a.subject)
    lut_path = a.lut or os.path.join(os.environ.get("FREESURFER_HOME", ""), "FreeSurferColorLUT.txt")
    assert os.path.isfile(lut_path), f"FreeSurferColorLUT.txt not found at {lut_path}; pass --lut"
    os.makedirs(a.outdir, exist_ok=True)

    # --- Volume and its two affines ------------------------------------------
    # get_vox2ras()     : voxel index -> scanner RAS
    # get_vox2ras_tkr() : voxel index -> tkRAS (surface space)
    aseg = nib.load(os.path.join(fs_dir, "mri", "aparc+aseg.mgz"))
    labels_vol = np.asarray(aseg.dataobj).astype(int)
    vox2scanner = aseg.header.get_vox2ras()
    vox2tkr = aseg.header.get_vox2ras_tkr()
    vox2ras = vox2tkr if a.coord_space == "tkr" else vox2scanner
    lut = read_lut(lut_path)

    # --- Contacts ------------------------------------------------------------
    E = pd.read_csv(a.electrodes)
    missing = {"contact", "x", "y", "z"} - set(E.columns)
    assert not missing, f"electrode file is missing columns: {missing}"
    xyz = E[["x", "y", "z"]].to_numpy(float)
    ones = np.ones((len(E), 1))

    # Volume lookup: coordinates -> voxel indices (nearest voxel) -> label
    ijk = np.rint((np.linalg.inv(vox2ras) @ np.c_[xyz, ones].T).T[:, :3]).astype(int)
    inside = np.all((ijk >= 0) & (ijk < labels_vol.shape), axis=1)
    codes = np.zeros(len(E), dtype=int)                           # outside the volume -> 0
    codes[inside] = labels_vol[ijk[inside, 0], ijk[inside, 1], ijk[inside, 2]]

    # Surfaces are in tkRAS: bring contacts there (scanner -> voxel -> tkRAS)
    xyz_tkr = xyz if a.coord_space == "tkr" else (vox2tkr @ np.linalg.inv(vox2scanner) @ np.c_[xyz, ones].T).T[:, :3]
    hemis = {h: load_hemisphere(fs_dir, h) for h in ("lh", "rh")}

    rows = []
    for k, r in E.iterrows():
        code = int(codes[k])
        vname = lut.get(code, f"label_{code}")
        tclass = tissue_class(code)
        # Nearest midthickness vertex: query both hemispheres, keep the closer
        best = None
        for h, H in hemis.items():
            d, idx = H["tree"].query(xyz_tkr[k])
            if best is None or d < best[0]:
                best = (d, h, int(idx))
        dist, vhemi, vidx = best
        slabel = str(hemis[vhemi]["label"][vidx])
        thick = float(hemis[vhemi]["thickness"][vidx])
        on_medial_wall = slabel in MEDIAL_WALL_LABELS or thick <= 0
        # Eligibility (the rule from the project spec), plus two guards:
        #   - hippocampus/amygdala are never eligible (no surface thickness);
        #   - a medial-wall vertex has no real thickness, so it cannot supply one.
        eligible = (tclass == "cortex" or dist <= a.max_dist_mm) and code not in NO_THICKNESS_CODES and not on_medial_wall
        hemi = hemi_from_volume_name(vname) or vhemi             # volume label first, else nearest surface
        rows.append({
            "subject": a.subject,
            "contact": r["contact"],
            "electrode": r["electrode"] if "electrode" in E.columns else electrode_from_contact(str(r["contact"])),
            "electrode_type": r["electrode_type"] if "electrode_type" in E.columns else "",
            "x": r["x"], "y": r["y"], "z": r["z"],
            "coord_space": a.coord_space,
            "hemisphere": hemi,
            "volume_label_code": code,
            "volume_label_name": vname,
            "tissue_class": tclass,
            "nearest_vertex_hemi": vhemi,
            "nearest_vertex_idx": vidx,
            "dist_to_cortex_mm": round(float(dist), 3),
            "surface_label": slabel,
            "thickness_mm": round(thick, 3) if not on_medial_wall else np.nan,
            "thickness_eligible": bool(eligible),
            "soz": "",            # filled in later by clinicians
            "spike_rate": "",     # filled in later
        })
    C = pd.DataFrame(rows)
    C.to_csv(os.path.join(a.outdir, f"{a.subject}_contacts.csv"), index=False)

    # --- Coverage summary: region x hemisphere --------------------------------
    # Region = surface label for eligible contacts, volume label otherwise.
    C["region"] = np.where(C.thickness_eligible, C.surface_label, C.volume_label_name)
    S = (C.groupby(["region", "hemisphere"])
          .agg(n_contacts_total=("contact", "size"), n_thickness_eligible=("thickness_eligible", "sum"))
          .reset_index().sort_values(["hemisphere", "n_thickness_eligible", "n_contacts_total"], ascending=[True, False, False]))
    S.insert(0, "subject", a.subject)
    S.to_csv(os.path.join(a.outdir, f"{a.subject}_coverage_summary.csv"), index=False)

    # --- Validation printout ---------------------------------------------------
    n = len(C)
    print(f"\n{a.subject}: {n} contacts, coordinate space = {a.coord_space}")
    print("\nContacts by tissue class:")
    print(C.tissue_class.value_counts().to_string())
    n_out = int((C.volume_label_code == 0).sum())
    print(f"\nOutside the brain (label 0): {n_out}/{n} = {100 * n_out / n:.0f}%")
    if n_out > 0.10 * n:
        print("STOP: more than 10% of contacts are outside the brain. The coordinate space is probably wrong.")
        sys.exit(2)
    print(f"Thickness-eligible: {int(C.thickness_eligible.sum())}/{n} (max distance {a.max_dist_mm} mm)")
    cols = ["contact", "tissue_class", "volume_label_name", "surface_label", "dist_to_cortex_mm", "thickness_mm", "thickness_eligible"]
    print("\n10 example contacts:")
    print(C.iloc[np.linspace(0, n - 1, min(10, n)).astype(int)][cols].to_string(index=False))
    far = C[C.dist_to_cortex_mm > 10]
    print(f"\nContacts more than 10 mm from cortex: {len(far)}")
    if len(far):
        print(far[cols].to_string(index=False))
    print("\nCoverage summary:")
    print(S.drop(columns="subject").to_string(index=False))


if __name__ == "__main__":
    main()
