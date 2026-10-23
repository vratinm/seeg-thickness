#!/bin/bash
# Lab RAVE preprocessing job. Arguments: PROJECT SUBJECT STEPS [BLOCK CHANNELS SRATE]
#   sbatch /projects/p32942/rave/jobs/preprocess.sbatch YAEL NM27 import,notch,wavelet rec01 1-19,21-37,44-62,72-131,136-147 2000
#   sbatch /projects/p32942/rave/jobs/preprocess.sbatch YAEL NM27 wavelet
# (BLOCK, CHANNELS and SRATE are only used by the import step.)
#SBATCH -A p32942
#SBATCH -p normal
#SBATCH -t 12:00:00
#SBATCH --mem=128G
#SBATCH -c 8
#SBATCH -J rave_preprocess
#SBATCH -o /projects/p32942/rave/logs/preprocess_%j.log
set -euo pipefail
source /projects/p32942/rave/env.sh
echo "job ${SLURM_JOB_ID} on $(hostname): $*"
Rscript /projects/p32942/rave/jobs/rave_preprocess.R "$@"
