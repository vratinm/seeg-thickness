#!/bin/bash
# Rebuild a subject's localization deliverables after the YAEL localization changed (Mac; needs `ssh quest` logged in).
#   ~/seeg_tools/rebuild_deliverables.sh NM28 [--wait]     (--wait: start when electrodes.csv is next saved)
# CT check -> copy localization to Quest -> 3-view images (Quest job) -> MNI table (.npy/.csv/.mat)
# -> validation frames + video. Signals, references and QC need no rerun: they use channel numbers, not positions.
set -euo pipefail
SUBJ="$1"; WAIT="${2:-}"
PY="$HOME/Library/r-rpymat/miniconda/envs/rpymat-conda-env/bin/python -I"
MATLAB="${MATLAB:-$(ls -d /Applications/MATLAB_R20*.app 2>/dev/null | tail -1)/bin/matlab}"
META=~/rave_data/data_dir/YAEL/$SUBJ/rave/meta; RAW=~/rave_data/raw_dir/$SUBJ; OUT=~/rave_data/data_dir/YAEL/$SUBJ/deliverables
R=/projects/p32942/rave/rave_data; Q=$R/data_dir/YAEL/$SUBJ
if [ "$WAIT" = "--wait" ]; then
  t0=$(stat -f %m "$META/electrodes.csv"); echo "waiting for a new save of $META/electrodes.csv ..."
  while [ "$(stat -f %m "$META/electrodes.csv")" = "$t0" ]; do sleep 20; done; sleep 5
fi
echo "[$(date +%T)] localization saved $(stat -f %Sm "$META/electrodes.csv")"
cd /tmp
echo "[$(date +%T)] 1. CT check"
$PY ~/seeg_tools/ct_shaft_check.py "$RAW/rave-imaging" "$META/electrodes.csv" "$RAW/ct_check" | sed -n '/YAEL vs CT/,$p'
echo "[$(date +%T)] 2. copy localization to Quest, start 3-view images"
rsync -a --chmod=Dg+rwxs,Fg+rw "$META/" "quest:$Q/rave/meta/"
J=$(ssh quest "sbatch --parsable /projects/p32942/rave/tools/electrode_views.sbatch $SUBJ"); echo "   views job $J"
echo "[$(date +%T)] 3. MNI table"
TG=""; [ -f "$RAW/targets.tsv" ] && TG="$RAW/targets.tsv"
CH=""; [ -f "$RAW/clinical_grey_white.tsv" ] && CH="$RAW/clinical_grey_white.tsv"
Rscript ~/seeg_tools/electrode_table.R "$SUBJ" "$OUT" $TG 2>&1 | grep -E "contacts|apart"
$PY ~/seeg_tools/export_localization.py "$OUT/${SUBJ}_electrodes_MNI.csv" "$RAW/rave-imaging" "$OUT" $CH
"$MATLAB" -batch "addpath('$HOME/seeg_tools'); electrodes_to_mat('$OUT/${SUBJ}_electrodes.csv')" | tail -1
echo "[$(date +%T)] 4. validation frames + video"
rm -rf "$OUT/validation/frames"
$PY ~/seeg_tools/validation_frames.py "$RAW/rave-imaging" "$META/electrodes.csv" "$OUT/validation" "$RAW/ct_check/yael_vs_ct.tsv" $TG | tail -1
ssh quest "rm -rf $Q/figures/validation/frames; mkdir -p $Q/figures/validation"
rsync -a --chmod=Dg+rwxs,Fg+rw "$OUT/validation/frames" "quest:$Q/figures/validation/"
ssh quest "cd $Q/figures/validation && module load ffmpeg/6.0-gcc-10.4.0 && ffmpeg -y -loglevel error -framerate 1/3 -pattern_type glob -i 'frames/*.png' -vf 'scale=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p' -r 30 ${SUBJ}_validation.mp4"
rsync -a "quest:$Q/figures/validation/${SUBJ}_validation.mp4" "$OUT/validation/"
echo "[$(date +%T)] 5. waiting for the 3-view job $J"
while ssh quest "squeue -h -j $J" 2>/dev/null | grep -q .; do sleep 30; done
ssh quest "sacct -j $J -X -n -o State" | head -1
rsync -a "quest:$Q/figures/${SUBJ}_electrodes_*.png" "$OUT/"
rsync -a --chmod=Dg+rwxs,Fg+rw "$OUT/" "quest:$Q/deliverables/"
echo "[$(date +%T)] done: $OUT (also on Quest)"; ls "$OUT"
