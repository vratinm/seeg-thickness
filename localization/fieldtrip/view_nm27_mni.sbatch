#!/bin/bash
#SBATCH --account=p32942
#SBATCH --partition=short
#SBATCH --time=01:00:00
#SBATCH --mem=16G
#SBATCH --cpus-per-task=2
#SBATCH --job-name=NM27_view_mni
#SBATCH --output=/projects/p32942/eov6630_fs_subjects/NM27_derived/scripts/placement_workflow/NM27_view_mni_%j.log
# Render MNI template figures for a STEP5_6_UNVERIFIED_* folder.
# Usage: sbatch view_nm27_mni.sbatch <step56_dir>
STEP56_DIR="$1"
test -f "$STEP56_DIR/NM27_elec_mni_UNVERIFIED.mat" || { echo "No MNI contacts in: $STEP56_DIR"; exit 1; }
module load matlab/r2020b
cd /projects/p32942/eov6630_fs_subjects/NM27_derived/scripts/placement_workflow
matlab -batch "view_nm27_mni('$STEP56_DIR')"
