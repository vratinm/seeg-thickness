#!/bin/bash
#SBATCH --account=p32942
#SBATCH --partition=normal
#SBATCH --time=06:00:00
#SBATCH --mem=16G
#SBATCH --cpus-per-task=4
#SBATCH --job-name=yael_batch
#SBATCH --output=/projects/p32942/eov6630_fs_subjects/yael_logs/yael_%x_%j.log
# Runs YAEL preprocessing for one subject on Quest, so it keeps going with your laptop closed.
# Needs the one-time RAVE install (install_rave_quest.sh). Placement in the YAEL app is still done by hand afterwards.
# Submit from the folder that holds run_yael_batch.R. Usage: sbatch yael_batch.sbatch <subject> <T1w.nii.gz> <CT.nii.gz> <freesurfer_subject_dir>
# Example:
#   sbatch yael_batch.sbatch NM27 /projects/p32942/rut3063/RECON-ALL/T1_FILES/t1_NM27.nii.gz \
#     /projects/p32942/eov6630_fs_subjects/NM27_derived/NM27_CT.nii.gz /projects/p32942/eov6630_fs_subjects/NM27
set -euo pipefail
test $# -eq 4 || { echo "usage: sbatch yael_batch.sbatch <subject> <T1w> <CT> <fs_subject_dir>"; exit 1; }
module load "${R_MODULE:-R/4.4.0}"        # check the name with: module avail R
export TMPDIR=$HOME/thk_tmp; mkdir -p "$TMPDIR"
export OMP_NUM_THREADS=$SLURM_CPUS_PER_TASK ITK_GLOBAL_DEFAULT_NUMBER_OF_THREADS=$SLURM_CPUS_PER_TASK
Rscript "$SLURM_SUBMIT_DIR/run_yael_batch.R" "$1" "$2" "$3" "$4"
