#!/bin/bash
# EDF -> RAVE per-channel .h5 files. Arguments: SUBJECT EDF_FILE CHANNELS [BLOCK]
#   sbatch /projects/p32942/rave/jobs/convert_edf.sbatch NM28 /path/NM28.edf 1-19,21-37,44-69,72-130,136-180
# Writes $RAVE_ROOT/rave_data/raw_dir/<SUBJECT>/<BLOCK>/<SUBJECT>_chNNN.h5 (+ channels.tsv, checksums.md5)
# and links the EDF as raw_dir/<SUBJECT>/source_EDF/. Stops if the EDF has gaps between records.
#SBATCH -A p32942
#SBATCH -p short
#SBATCH -t 02:00:00
#SBATCH --mem=64G
#SBATCH -c 4
#SBATCH -J rave_convert
#SBATCH -o /projects/p32942/rave/logs/convert_%j.log
set -euo pipefail
SUBJ="$1"; EDF="$2"; CH="$3"; BLOCK="${4:-rec01}"
RAVE_ROOT=/projects/p32942/rave
FT=${FIELDTRIP:-/projects/p32942/fieldtrip}
OUT="$RAVE_ROOT/rave_data/raw_dir/$SUBJ/$BLOCK"
umask 002
echo "job ${SLURM_JOB_ID} on $(hostname): $SUBJ $EDF channels $CH -> $OUT"
python3 "$RAVE_ROOT/jobs/edf_record_gaps.py" "$EDF"
mkdir -p "$RAVE_ROOT/rave_data/raw_dir/$SUBJ/source_EDF"
[ "$(dirname "$(readlink -f "$EDF")")" = "$(readlink -f "$RAVE_ROOT/rave_data/raw_dir/$SUBJ/source_EDF")" ] || ln -sfn "$EDF" "$RAVE_ROOT/rave_data/raw_dir/$SUBJ/source_EDF/$(basename "$EDF")"
# "1-19,21-37" -> "[1:19 21:37]" for MATLAB
SEL="[$(echo "$CH" | sed 's/-/:/g; s/,/ /g')]"
module load matlab/r2024a
matlab -nodisplay -nosplash -batch "addpath('$RAVE_ROOT/jobs'); convert_edf_to_rave('$EDF','$SUBJ',$SEL,'$OUT','$FT')"
(cd "$OUT" && md5sum ${SUBJ}_ch*.h5 > checksums.md5)
LOC="$RAVE_ROOT/rave_data/data_dir/${PROJECT:-YAEL}/$SUBJ/rave/meta/electrodes.csv"
[ -f "$LOC" ] && python3 "$RAVE_ROOT/jobs/check_labels.py" "$OUT/channels.tsv" "$LOC"
echo "files: $(ls "$OUT"/${SUBJ}_ch*.h5 | wc -l) | size: $(du -sh "$OUT" | cut -f1)"
