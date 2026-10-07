#!/bin/bash
# One-time RAVE/YAEL install in your Quest home folder (run on a login node: it downloads packages).
# Takes 30-60 min. Afterwards `sbatch yael_batch.sbatch ...` works without your laptop.
set -euo pipefail
module load "${R_MODULE:-R/4.4.0}"        # check the name with: module avail R
mkdir -p /projects/p32942/eov6630_fs_subjects/yael_logs
Rscript -e 'options(timeout = 3600); lib <- Sys.getenv("R_LIBS_USER"); dir.create(lib, recursive = TRUE, showWarnings = FALSE); .libPaths(lib);
  install.packages("ravemanager", repos = "https://rave-ieeg.r-universe.dev");
  ravemanager::install(); ravemanager::finalize_installation()'
echo "RAVE_INSTALL_DONE"
