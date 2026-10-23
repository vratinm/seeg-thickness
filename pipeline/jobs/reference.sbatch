#!/bin/bash
# Create reference schemes (bipolar + common average per amplifier group). Arguments: PROJECT SUBJECT CAR_GROUPS
#   sbatch /projects/p32942/rave/jobs/reference.sbatch YAEL NM27 "1-19,21-37,44-62;72-131,136-147"
#SBATCH -A p32942
#SBATCH -p short
#SBATCH -t 03:00:00
#SBATCH --mem=48G
#SBATCH -c 4
#SBATCH -J rave_reference
#SBATCH -o /projects/p32942/rave/logs/reference_%j.log
set -euo pipefail
source /projects/p32942/rave/env.sh
echo "job ${SLURM_JOB_ID} on $(hostname): $*"
Rscript /projects/p32942/rave/jobs/rave_reference.R "$@"
