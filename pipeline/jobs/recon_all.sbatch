#!/bin/bash -l
#SBATCH -A p32942
#SBATCH -p normal
#SBATCH -c 4
#SBATCH --mem=16G
#SBATCH -t 16:00:00
#SBATCH -J recon_all
#SBATCH -o /projects/p32942/rave/logs/%x_%j.log
# FreeSurfer recon-all on Quest, matching the lab's NM27-NM31 recons (FreeSurfer 7.3.2, -openmp 4; NM30 took 7.6 h).
#
#   sbatch -J recon_LC16 jobs/recon_all.sbatch LC16 /projects/p32942/eov6630_fs_subjects/T1_FILES/t1_LC16.nii.gz
#
# Output: $SUBJECTS_DIR/<SUBJ>/ (default /projects/p32942/eov6630_fs_subjects/fs732_run, whose fsaverage is 7.3.2's).
# Refuses to overwrite an existing subject.
# Done when <SUBJ>/scripts/recon-all-status.log ends "finished without error".
set -euo pipefail
SUBJ="${1:?usage: recon_all.sbatch <SUBJ> <T1.nii.gz>}"
T1="${2:?usage: recon_all.sbatch <SUBJ> <T1.nii.gz>}"
export SUBJECTS_DIR="${SUBJECTS_DIR:-/projects/p32942/eov6630_fs_subjects/fs732_run}"

set +eu   # the module and SetUpFreeSurfer.sh read unset variables and run commands that return nonzero
module purge
module load freesurfer/7.3.2
export FS_LICENSE="${FS_LICENSE:-/projects/p32942/license.txt}"
source "$FREESURFER_HOME/SetUpFreeSurfer.sh" >/dev/null
set -eu
command -v recon-all >/dev/null || { echo "recon-all not on PATH after loading freesurfer/7.3.2"; exit 1; }

[ -f "$T1" ] || { echo "T1 not found: $T1"; exit 1; }
# recon-all's last step (BA_exvivo labels) needs this version's fsaverage in SUBJECTS_DIR; check now, not after 4 h
mkdir -p "$SUBJECTS_DIR"
[ -e "$SUBJECTS_DIR/fsaverage" ] || [ -L "$SUBJECTS_DIR/fsaverage" ] || ln -s "$FREESURFER_HOME/subjects/fsaverage" "$SUBJECTS_DIR/fsaverage"
[ -f "$SUBJECTS_DIR/fsaverage/label/lh.BA1_exvivo.label" ] || { echo "$SUBJECTS_DIR/fsaverage is missing or from another FreeSurfer version; use a SUBJECTS_DIR whose fsaverage links to $FREESURFER_HOME/subjects/fsaverage"; exit 1; }
[ -e "$SUBJECTS_DIR/$SUBJ" ] && { echo "$SUBJECTS_DIR/$SUBJ already exists; remove it or set SUBJECTS_DIR"; exit 1; }
echo "recon-all $SUBJ | T1 $T1 (md5 $(md5sum "$T1" | cut -d' ' -f1)) | $(cat "$FREESURFER_HOME/build-stamp.txt") | $(hostname) | $(date)"

recon-all -i "$T1" -s "$SUBJ" -all -openmp "${SLURM_CPUS_PER_TASK:-4}"

tail -1 "$SUBJECTS_DIR/$SUBJ/scripts/recon-all-status.log"
chmod -R g+rwX "$SUBJECTS_DIR/$SUBJ"
