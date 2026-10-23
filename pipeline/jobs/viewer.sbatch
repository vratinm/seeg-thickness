#!/bin/bash
# Start RAVE (default) or YAEL on a Quest compute node for viewing in Chrome on your own computer.
#   sbatch /projects/p32942/rave/jobs/viewer.sbatch          # full RAVE
#   sbatch /projects/p32942/rave/jobs/viewer.sbatch yael     # YAEL only
# Then read the log for the tunnel command:  cat /projects/p32942/rave/logs/viewer_<jobid>.log
# The app listens on 127.0.0.1 of the compute node only; nobody else on the cluster can reach it.
# Stop it with:  scancel <jobid>
#SBATCH -A p32942
#SBATCH -p short
#SBATCH -t 04:00:00
#SBATCH --mem=24G
#SBATCH -c 4
#SBATCH -J rave_viewer
#SBATCH -o /projects/p32942/rave/logs/viewer_%j.log
set -euo pipefail
source /projects/p32942/rave/env.sh
APP="${1:-rave}"
NODE=$(hostname -s)
PORT=$(( 20000 + RANDOM % 9000 ))
cat <<MSG
==== RAVE viewer (${APP}) on ${NODE}, job ${SLURM_JOB_ID}
On your Mac, run this in Terminal (leave it open; you may be asked for your password/Duo):
  ssh -t -L ${PORT}:127.0.0.1:${PORT} quest "ssh -N -L ${PORT}:127.0.0.1:${PORT} ${NODE}"
Then open Chrome at:  http://127.0.0.1:${PORT}
When finished:  scancel ${SLURM_JOB_ID}
====
MSG
if [ "$APP" = "yael" ]; then
  Rscript -e "rave::start_yael(host = '127.0.0.1', port = ${PORT}, launch.browser = FALSE)"
else
  Rscript -e "rave::start_rave2(host = '127.0.0.1', port = ${PORT}, launch.browser = FALSE)"
fi
