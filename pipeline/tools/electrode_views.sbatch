#!/bin/bash
# Sagittal / axial / coronal images of a subject's localized contacts. Arguments: SUBJECT [PROJECT]
#   sbatch /projects/p32942/rave/tools/electrode_views.sbatch NM29
# Output: rave_data/data_dir/<PROJECT>/<SUBJECT>/figures/<SUBJECT>_electrodes_{3views,sagittal,axial,coronal}.png
#SBATCH -A p32942
#SBATCH -p short
#SBATCH -t 01:30:00
#SBATCH --mem=16G
#SBATCH -c 2
#SBATCH -J electrode_views
#SBATCH -o /projects/p32942/rave/logs/electrode_views_%j.log
set -euo pipefail
SUBJ="$1"; PROJECT="${2:-YAEL}"; umask 002
module load matlab/r2024a
matlab -nodisplay -nosplash -batch "addpath('/projects/p32942/rave/tools'); electrode_views('$SUBJ','/projects/p32942/rave/rave_data/data_dir/$PROJECT/$SUBJ/figures','/projects/p32942/fieldtrip')"
