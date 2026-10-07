#!/bin/zsh
# Runs YAEL preprocessing on this Mac (edit the four paths below first).
# caffeinate -s keeps the Mac awake ONLY while it is plugged in and the lid is OPEN (or closed with an external
# display attached). Closing the lid on battery or without a display puts the Mac to sleep and pauses the job.
# To run with the lid closed, use Quest instead: yael_batch.sbatch.
SUBJ=NM27
T1=~/rave_data/raw_dir/NM27/source_NIfTI/NM27_T1w.nii.gz
CT=~/rave_data/raw_dir/NM27/source_NIfTI/NM27_CT.nii.gz
FS=~/rave_data/raw_dir/NM27/rave-imaging/fs
cd "$(dirname "$0")"
caffeinate -s Rscript run_yael_batch.R "$SUBJ" "$T1" "$CT" "$FS" 2>&1 | tee "yael_${SUBJ}_$(date +%Y%m%dT%H%M).log"
