#!/bin/bash
# Install/upgrade the lab RAVE library (/projects/p32942/rave/R-4.5) with base R installers.
#SBATCH -A p32942
#SBATCH -p normal
#SBATCH -t 06:00:00
#SBATCH --mem=24G
#SBATCH -c 8
#SBATCH -J rave_install
#SBATCH -o /projects/p32942/rave/logs/install_rave_%j.log
source /projects/p32942/rave/env.sh
module list 2>&1
Rscript -e "
lib <- Sys.getenv(\"R_LIBS_USER\")
options(repos = c(rave = \"https://rave-ieeg.r-universe.dev\", CRAN = \"https://cloud.r-project.org\"), timeout = 600)
install.packages(c(\"ravemanager\", \"rave\", \"raveio\"), lib = lib, Ncpus = 8, dependencies = c(\"Depends\", \"Imports\", \"LinkingTo\"))
ok <- sapply(c(\"rave\", \"raveio\", \"ravecore\", \"ravedash\", \"threeBrain\", \"ieegio\", \"ravetools\", \"ravepipeline\"), requireNamespace, quietly = TRUE)
print(ok)
if (!all(ok)) stop(\"Missing: \", paste(names(ok)[!ok], collapse = \", \"))
ravemanager::finalize_installation(upgrade = \"never\")
cat(\"rave\", as.character(packageVersion(\"rave\")), \"| threeBrain\", as.character(packageVersion(\"threeBrain\")), \"| ravecore\", as.character(packageVersion(\"ravecore\")), \"\n\")
cat(\"pipelines:\", paste(ravepipeline::pipeline_list(), collapse = \", \"), \"\n\")
"
