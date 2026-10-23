# Lab RAVE on Quest

Shared RAVE/YAEL install and data for allocation p32942. Signal data stays on Quest; your own computer is only a viewer.

| Path | What |
|---|---|
| `env.sh` | Loads R 4.5.1 and the libraries RAVE needs. `source` it before any RAVE command. |
| `R-4.5/` | Shared R library: rave 1.99.0, ravecore, threeBrain, YAEL. |
| `rave_data/raw_dir/<SUBJ>/` | Raw inputs: `rave-imaging/` (FreeSurfer, CT co-registration, YAEL), `rec01/` (per-channel `.h5` signals), `source_EDF/` (link to the original EDF). |
| `rave_data/data_dir/<PROJECT>/<SUBJ>/` | RAVE subject: `rave/meta/electrodes.csv` (localization), `rave/preprocess/` (imported + notch), `rave/data/` (wavelet power/phase). |
| `jobs/` | Slurm scripts below. |
| `logs/` | One log per job (`preprocess_<jobid>.log`, `viewer_<jobid>.log`, ...). |

## First time (each person)

```bash
source /projects/p32942/rave/env.sh
Rscript /projects/p32942/rave/jobs/setup_user.R
```

## Add a subject (e.g. NM28)

1. **Signals.** Copy the EDF to `rave_data/raw_dir/<SUBJ>/source_EDF/`, then write the depth channels as one file per channel, `rec01/<SUBJ>_chNNN.h5` (dataset `/raw`, µV), where NNN is the **EDF channel number**:
   ```bash
   sbatch /projects/p32942/rave/jobs/convert_edf.sbatch <SUBJ> <path/to/SUBJ.edf> <channels>
   # NM28: sbatch /projects/p32942/rave/jobs/convert_edf.sbatch NM28 /projects/p32942/rave/rave_data/raw_dir/NM28/source_EDF/NM28.edf 1-19,21-37,44-69,72-130,136-180
   ```
   The job stops if the EDF has gaps between records (`edf_record_gaps.py`) or, when the YAEL localization is already on Quest, if any EDF channel name differs from the YAEL label for that channel number (`check_labels.py`). It uses FieldTrip (`convert_edf_to_rave.m`; output is sample-identical to the NM27 converter). Do not use RAVE's direct EDF import on large files: it loads every channel at once.
2. **Localization.** In YAEL, number electrodes by EDF channel from the start (read the EDF's channel list before entering the plan). Click *Refresh file list* before loading, stage after each shaft, and never reload after changing the plan without saving. If a shaft's channels are out of order in the EDF, type its channels in contact order (NM27's O was `1-10,23-24,11-13`); YAEL re-sorts them on reload, so check labels after saving.
3. **Preprocess** (import -> notch 60/120/180 Hz -> wavelet 2-200 Hz, 100 frequencies, 100 Hz):
   ```bash
   sbatch /projects/p32942/rave/jobs/preprocess.sbatch <PROJECT> <SUBJ> import,notch,wavelet rec01 <channels> <srate>
   # NM27: sbatch /projects/p32942/rave/jobs/preprocess.sbatch YAEL NM27 import,notch,wavelet rec01 1-19,21-37,44-62,72-131,136-147 2000
   ```
   The log reports whether every imported channel has a localized contact. Memory grows with recording length: NM27 (127 ch, 40 min) used 64 GB with 8 cores; for longer recordings pass e.g. `-c 10 --mem=180G` to `sbatch`. To chain after conversion: `sbatch --dependency=afterok:<convert jobid> ...`.

## View RAVE or YAEL from your computer

```bash
sbatch /projects/p32942/rave/jobs/viewer.sbatch        # or: viewer.sbatch yael
cat /projects/p32942/rave/logs/viewer_<jobid>.log      # shows the tunnel command
```
Run the printed `ssh -t -L ... quest "ssh -N -L ... <node>"` command on your computer, then open the printed `http://127.0.0.1:<port>` in Chrome. `scancel <jobid>` when done (4 h limit).

## Notes for NM27

- 127 depth contacts, EDF channels 1-19, 21-37, 44-62, 72-131, 136-147; 2000 Hz; 40.1 min; EDF+D without gaps.
- Channels 72-147 (shafts B, C, D, S, T, L) share strong 60/180 Hz line noise (separate reference group, `REF 1`/`REF 2` in the EDF). Notch leaves residuals; bipolar or within-group common-average referencing removes them.
- Localization history and fixes: `rave_data/data_dir/YAEL/NM27/rave/meta/` (dated backups, including the O-label fix of 2026-10-20).
