# One-time setup for each lab member using the shared RAVE on Quest:
#   source /projects/p32942/rave/env.sh && Rscript /projects/p32942/rave/jobs/setup_user.R
# Points your RAVE at the lab data folders and installs RAVE's pipelines into your account.
root <- file.path(Sys.getenv("RAVE_ROOT", "/projects/p32942/rave"), "rave_data")
raveio::raveio_setopt("raw_data_dir", file.path(root, "raw_dir"))
raveio::raveio_setopt("data_dir", file.path(root, "data_dir"))
raveio::raveio_setopt("tensor_temp_path", file.path(root, "cache_dir"))
ravemanager::finalize_installation(upgrade = "always")
cat("RAVE", as.character(packageVersion("rave")), "ready.\n",
    "raw_dir :", raveio::raveio_getopt("raw_data_dir"), "\n",
    "data_dir:", raveio::raveio_getopt("data_dir"), "\n",
    "pipelines:", length(ravepipeline::pipeline_list()), "\n")
