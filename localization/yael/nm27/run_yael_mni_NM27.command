#!/bin/zsh
# Runs YAEL's MNI mapping for NM27 in this Terminal window. Safe to leave running; close the window when it prints YAEL_MNI_DONE.
cd ~/rave_data/raw_dir/NM27
echo "YAEL MNI mapping for NM27 started $(date). Log: ~/rave_data/raw_dir/NM27/yael_mni_NM27.log"
caffeinate -i Rscript run_yael_mni_NM27.R 2>&1 | tee yael_mni_NM27.log
echo "Finished $(date)."
