#!/bin/bash
#SBATCH --account=p32942
#SBATCH --partition=short
#SBATCH --time=01:30:00
#SBATCH --mem=24G
#SBATCH --cpus-per-task=2
#SBATCH --job-name=NM27_s56_session
#SBATCH --output=/projects/p32942/eov6630_fs_subjects/NM27_derived/scripts/placement_workflow/NM27_s56_session_%j.log
# Steps 5-6 (MNI normalization + labels) for one placement session, UNVERIFIED.
# Usage: sbatch run_nm27_step5_step6_session.sbatch <session_dir>
SESSION_DIR="$1"
test -d "$SESSION_DIR" || { echo "Session folder not found: $SESSION_DIR"; exit 1; }
export TMPDIR=$HOME/thk_tmp; mkdir -p "$TMPDIR"
module load matlab/r2020b
cd /projects/p32942/eov6630_fs_subjects/NM27_derived/scripts/placement_workflow
matlab -batch "run_nm27_step5_step6_session('$SESSION_DIR')"
