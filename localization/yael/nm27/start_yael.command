#!/bin/zsh
# Starts the YAEL app (RAVE) in your browser. Leave this window open while you work;
# stop the app with the shutdown button inside YAEL, then close this window.
echo "Starting YAEL $(date) ... it opens in your browser at http://127.0.0.1:17283"
caffeinate -i Rscript -e 'rave::start_yael(host = "127.0.0.1", port = 17283, launch.browser = TRUE)'
