#!/bin/bash
# Prepare a subject for YAEL localization directly from its NMH folder on the lab share.
#
#   prepare_yael_from_nmh.sh <SUBJ> [--mni] [--force]
#   prepare_yael_from_nmh.sh <SUBJ> --mni-only     (already localized: add the MNI mapping, touch nothing else)
#     e.g.  prepare_yael_from_nmh.sh NM29 --mni
#   Subjects not in the NMH layout (LJDATA/LCH, recon on Quest or elsewhere): point at the recon and CT yourself
#     RECON_DIR=~/rave_data/raw_dir/LC16/rave-imaging/fs CT_DIR=<CT DICOM series folder> prepare_yael_from_nmh.sh LC16 --mni
#   or put an already converted CT at ~/rave_data/raw_dir/<SUBJ>/source_NIfTI/<SUBJ>_CT.nii.gz first (it is kept).
#
# Settings you can override in the environment (defaults are for the lab Mac setup):
#   FREESURFER_HOME (/Applications/freesurfer/8.2.0)   FS_LICENSE (~/license.txt)
#   DCM2NIIX (YAEL's conda dcm2niix)   NMH_ROOT (lab share NMH folder)   CT_DIR (CT DICOM folder)
#   RECON_DIR (finished recon to use instead of NMH/<SUBJ>/<SUBJ>_RECON)
#
# Expects (lab share, mounted in Finder):
#   NMH/<SUBJ>/<SUBJ>_RECON/                         finished FreeSurfer recon-all
#   NMH/<SUBJ>/IMAGING/<SUBJ> post-implant CT bone/  CT DICOM (DICOMDIR + IMAGES/)
# Produces (YAEL / RAVE raw folder):
#   ~/rave_data/raw_dir/<SUBJ>/rave-imaging/fs/          copy of the recon
#   ~/rave_data/raw_dir/<SUBJ>/source_NIfTI/<SUBJ>_T1w.nii.gz   = recon's mri/rawavg.mgz (the exact T1 given to recon-all)
#   ~/rave_data/raw_dir/<SUBJ>/source_NIfTI/<SUBJ>_CT.nii.gz    = dcm2niix of the CT DICOM
#   CT registered to T1 by YAEL (ANTs), as in run_yael_preprocess_NM27.R; with --mni also T1 -> MNI152
#   ~/rave_data/raw_dir/<SUBJ>/PREP_LOG.txt               sources, checksums, versions, timings
# Nothing on the lab share is modified. Existing outputs are kept unless --force.
set -euo pipefail
SUBJ="${1:?usage: prepare_yael_from_nmh.sh <SUBJ> [--mni] [--mni-only] [--force]}"; shift
MNI=0; FORCE=0; MNI_ONLY=0
for a in "$@"; do case "$a" in --mni) MNI=1;; --mni-only) MNI=1; MNI_ONLY=1;; --force) FORCE=1;; *) echo "unknown option $a"; exit 2;; esac; done

# the share can mount as /Volumes/fsmresfiles-1 after a reconnect, so find it
SHARE_NMH=$(ls -d /Volumes/fsmresfiles*/NeurologicalSurgery/Hsieh_Lab/DATA/NMH 2>/dev/null | head -1 || true)   # not mounted is fine when RECON_DIR and the CT are local
NMH="${NMH_ROOT:-${SHARE_NMH:-/Volumes/fsmresfiles/NeurologicalSurgery/Hsieh_Lab/DATA/NMH}}/$SUBJ"
RAW="$HOME/rave_data/raw_dir/$SUBJ"
export FREESURFER_HOME="${FREESURFER_HOME:-/Applications/freesurfer/8.2.0}"
export FS_LICENSE="${FS_LICENSE:-$HOME/license.txt}"     # FreeSurfer tools refuse to run without a license file
[ -f "$FS_LICENSE" ] || { echo "FreeSurfer license not found at $FS_LICENSE (set FS_LICENSE=/path/to/license.txt)"; exit 1; }
DCM2NIIX="${DCM2NIIX:-$HOME/Library/r-rpymat/miniconda/envs/rpymat-conda-env/bin/dcm2niix}"
RECON="${RECON_DIR:-$NMH/${SUBJ}_RECON}"
CTDCM="${CT_DIR:-$NMH/IMAGING/$SUBJ post-implant CT bone}"
LOG="$RAW/PREP_LOG.txt"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG"; }
md5of() { md5 -q "$1"; }

if [ $MNI_ONLY -eq 1 ]; then
  mkdir -p "$RAW"; log "==== prepare_yael_from_nmh.sh $SUBJ --mni-only on $(hostname)"
  Rscript -e "
y <- ravecore::as_yael_process('$SUBJ'); t0 <- Sys.time()
y\$map_to_template(template_name = 'mni_icbm152_nlin_asym_09b', use_antspynet = FALSE, verbose = TRUE)
message('YAEL_STEP T1w mapped to MNI152 in ', round(difftime(Sys.time(), t0, units = 'mins'), 1), ' min')" >> "$LOG" 2>&1
  log "   $(grep -E 'YAEL_STEP' "$LOG" | tail -1)"; exit 0
fi
[ -n "${RECON_DIR:-}" ] || [ -d "$NMH" ] || { echo "Lab share not mounted or $NMH missing (connect smb://fsmresfiles.fsm.northwestern.edu/fsmresfiles)"; exit 1; }
mkdir -p "$RAW/source_NIfTI" "$RAW/rave-imaging"
log "==== prepare_yael_from_nmh.sh $SUBJ (mni=$MNI force=$FORCE) on $(hostname)"

# 1. FreeSurfer recon
grep -q "finished without error" "$RECON/scripts/recon-all-status.log" || { log "ERROR recon-all did not finish without error: $RECON"; exit 1; }
FS_INPUT=$( (cat "$RECON/scripts/recon-all.log" "$RECON/scripts/recon-all.cmd" 2>/dev/null | grep -m1 -oE "recon-all.* -i [^ ]+" || true) | sed -E 's/.* -i ([^ ]+).*/\1/')
FS_VER=$(head -1 "$RECON/scripts/build-stamp.txt" 2>/dev/null || echo "unknown")
if [ -d "$RAW/rave-imaging/fs/mri" ] && [ $FORCE -eq 0 ]; then
  log "1. recon: already present at rave-imaging/fs (kept)"
else
  rsync -a --exclude 'tmp/' --exclude 'trash/' "$RECON/" "$RAW/rave-imaging/fs/"
  log "1. recon: copied $RECON -> rave-imaging/fs"
fi
log "   recon-all input: $FS_INPUT | $FS_VER | T1.mgz md5 $(md5of "$RAW/rave-imaging/fs/mri/T1.mgz")"

# 2. T1 = the recon's rawavg.mgz (original space of the recon-all input)
T1="$RAW/source_NIfTI/${SUBJ}_T1w.nii.gz"
if [ -f "$T1" ] && [ $FORCE -eq 0 ]; then log "2. T1: $T1 exists (kept)"; else
  "$FREESURFER_HOME/bin/mri_convert" "$RAW/rave-imaging/fs/mri/rawavg.mgz" "$T1" >> "$LOG" 2>&1
  log "2. T1: mri_convert fs/mri/rawavg.mgz -> source_NIfTI/${SUBJ}_T1w.nii.gz"
fi
log "   T1 dims/voxel: $("$FREESURFER_HOME/bin/mri_info" --dim "$T1" | tr -s ' ') / $("$FREESURFER_HOME/bin/mri_info" --res "$T1" | tr -s ' ') | md5 $(md5of "$T1")"

# 3. CT DICOM -> NIfTI
CT="$RAW/source_NIfTI/${SUBJ}_CT.nii.gz"
if [ -f "$CT" ] && [ $FORCE -eq 0 ]; then log "3. CT: $CT exists (kept)"; else
  TMP=$(mktemp -d); mkdir -p "$TMP/dcm" "$TMP/out"
  rsync -a "$CTDCM/" "$TMP/dcm/"
  "$DCM2NIIX" -z y -b y -f "%s_%d" -o "$TMP/out" "$TMP/dcm" >> "$LOG" 2>&1
  BEST=$(ls -S "$TMP/out"/*.nii.gz | head -1)
  log "3. CT: dcm2niix produced: $(cd "$TMP/out" && ls *.nii.gz | tr '\n' ' ')-> using largest: $(basename "$BEST")"
  cp "$BEST" "$CT"; cp "${BEST%.nii.gz}.json" "$RAW/source_NIfTI/${SUBJ}_CT.json" 2>/dev/null || true
  rm -rf "$TMP"
fi
log "   CT dims/voxel: $("$FREESURFER_HOME/bin/mri_info" --dim "$CT" | tr -s ' ') / $("$FREESURFER_HOME/bin/mri_info" --res "$CT" | tr -s ' ') | md5 $(md5of "$CT")"

# 4. YAEL: set inputs, register CT -> T1 (ANTs), optionally T1 -> MNI152
log "4. YAEL registration starting (ANTs CT->T1$( [ $MNI -eq 1 ] && echo ', then T1->MNI152'))"
Rscript -e "
y <- ravecore::as_yael_process('$SUBJ'); message('work path: ', y\$work_path)
y\$set_input_image('$T1', type = 'T1w', overwrite = TRUE, on_error = 'error')
y\$set_input_image('$CT', type = 'CT', overwrite = TRUE, on_error = 'error')
t0 <- Sys.time(); y\$register_to_T1w(image_type = 'CT', verbose = TRUE)
message('YAEL_STEP CT registered to T1w in ', round(difftime(Sys.time(), t0, units = 'mins'), 1), ' min')
if ($MNI == 1) { t0 <- Sys.time(); y\$map_to_template(template_name = 'mni_icbm152_nlin_asym_09b', use_antspynet = FALSE, verbose = TRUE)
  message('YAEL_STEP T1w mapped to MNI152 in ', round(difftime(Sys.time(), t0, units = 'mins'), 1), ' min') }
message('YAEL_PREPROCESS_DONE')
" >> "$LOG" 2>&1
log "   $(grep -E 'YAEL_STEP|YAEL_PREPROCESS_DONE' "$LOG" | tail -3 | tr '\n' ' ')"
log "   coregistration files: $(ls "$RAW/rave-imaging/coregistration" | tr '\n' ' ')"
log "==== done. Next: check CT-MRI alignment, then Electrode Localization in YAEL."
