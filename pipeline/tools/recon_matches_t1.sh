#!/bin/bash
# Was an existing FreeSurfer recon made from this T1? Use before reusing a recon you did not run yourself.
#
#   recon_matches_t1.sh <recon dir> <T1.nii.gz>
#
# Old recons were often run on a resampled or AC-PC-rotated copy of the T1, so their mri/rawavg.mgz has a
# different grid and a voxel-by-voxel comparison says nothing. This rigidly aligns the T1 to rawavg.mgz
# (FreeSurfer mri_robust_register) and reports the intensity correlation inside the head:
#   >= 0.98  same scan (possibly rotated/resampled): the recon can be reused
#   < 0.9    different scan or failed alignment: look at both before reusing
set -euo pipefail
RECON="${1:?usage: recon_matches_t1.sh <recon dir> <T1.nii.gz>}"; T1="${2:?usage: recon_matches_t1.sh <recon dir> <T1.nii.gz>}"
export FREESURFER_HOME="${FREESURFER_HOME:-/Applications/freesurfer/8.2.0}" FS_LICENSE="${FS_LICENSE:-$HOME/license.txt}"
set +eu; source "$FREESURFER_HOME/SetUpFreeSurfer.sh" >/dev/null 2>&1; set -eu
PY="${PY:-$HOME/Library/r-rpymat/miniconda/envs/rpymat-conda-env/bin/python}"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
cp "$RECON/mri/rawavg.mgz" "$W/raw.mgz"
mri_robust_register --mov "$T1" --dst "$W/raw.mgz" --lta "$W/t1_to_raw.lta" --mapmov "$W/t1_in_raw.mgz" --satit --iscale > "$W/reg.log" 2>&1
"$PY" -I - "$W" <<'EOF'
import sys, numpy as np, nibabel as nib
w = sys.argv[1]
a = nib.load(f"{w}/t1_in_raw.mgz").get_fdata(); b = nib.load(f"{w}/raw.mgz").get_fdata(); m = b > np.percentile(b, 60)
r = np.corrcoef(a[m], b[m])[0, 1]
lta = [l for l in open(f"{w}/t1_to_raw.lta").read().split("\n") if l.strip()]
i = next(k for k, l in enumerate(lta) if l.startswith("1 4 4")); R = np.array([[float(x) for x in lta[i + 1 + j].split()] for j in range(3)])
ang = np.degrees(np.arccos(np.clip((np.trace(R[:, :3]) - 1) / 2, -1, 1))); sh = np.linalg.norm(R[:, 3])
verdict = "SAME SCAN: recon can be reused" if r >= 0.98 else ("UNCLEAR: look at both images" if r >= 0.9 else "DIFFERENT SCAN or failed alignment")
print(f"correlation after rigid alignment {r:.3f} | rotation {ang:.1f} deg, shift {sh:.1f} mm -> {verdict}")
EOF
