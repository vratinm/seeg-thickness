#!/bin/bash
# Signal QC figures (line noise, reference comparison, bipolar spectral profile). Arguments: PROJECT SUBJECT BLOCK EXAMPLE_CHANNEL
#   sbatch /projects/p32942/rave/jobs/qc_figures.sbatch YAEL NM28 rec01 36
# Needs the reference schemes from reference.sbatch. Output: rave_data/data_dir/<PROJECT>/<SUBJECT>/figures/
#SBATCH -A p32942
#SBATCH -p short
#SBATCH -t 04:00:00
#SBATCH --mem=32G
#SBATCH -c 2
#SBATCH -J rave_qc
#SBATCH -o /projects/p32942/rave/logs/qc_%j.log
set -euo pipefail
source /projects/p32942/rave/env.sh
echo "job ${SLURM_JOB_ID} on $(hostname): $*"
Rscript /projects/p32942/rave/jobs/rave_qc_figures.R "$@"
