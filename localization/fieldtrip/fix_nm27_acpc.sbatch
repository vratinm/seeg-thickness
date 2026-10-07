#!/bin/bash
#SBATCH --account=p32942
#SBATCH --partition=short
#SBATCH --time=01:00:00
#SBATCH --mem=24G
#SBATCH --cpus-per-task=2
#SBATCH --job-name=NM27_fix_acpc
#SBATCH --output=/projects/p32942/eov6630_fs_subjects/NM27_derived/scripts/placement_workflow/NM27_fix_acpc_%j.log
# Move contacts from SRC session into DST session's (corrected AC-PC) frame, then
# rerun steps 5-6 (MNI + labels) and the MNI figures there. All outputs UNVERIFIED.
# Usage: sbatch fix_nm27_acpc.sbatch <src_session_dir> <dst_session_dir>
SRC="$1"; DST="$2"
test -d "$SRC" && test -d "$DST" || { echo "Session folder missing"; exit 1; }
export TMPDIR=$HOME/thk_tmp; mkdir -p "$TMPDIR"
module load matlab/r2020b
cd /projects/p32942/eov6630_fs_subjects/NM27_derived/scripts/placement_workflow
matlab -batch "tsv = transfer_nm27_contacts('$SRC','$DST'); d = run_nm27_step5_step6_session('$DST', tsv); view_nm27_mni(d);"
