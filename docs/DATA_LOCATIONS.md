# Where the data lives (not in this repo)

| What | Location |
|---|---|
| FreeSurfer subjects | Quest: `/projects/p32942/eov6630_fs_subjects/<subject>` |
| Derived outputs (FieldTrip sessions, thickness, logs) | Quest: `/projects/p32942/eov6630_fs_subjects/<subject>_derived/` |
| Original thickness pipeline | Quest: `/projects/p32942/eov6630_fs_subjects/thickness_pipeline_v2/` |
| YAEL raw project (inputs, FreeSurfer copy, registration) | Mac: `~/rave_data/raw_dir/<subject>/` |
| YAEL contacts | Mac: `~/rave_data/data_dir/YAEL/<subject>/rave/meta/electrodes.csv` |
| Lab RAVE install, scripts and logs | Quest: `/projects/p32942/rave/` (`env.sh`, `tools/`, `jobs/`, `logs/`) |
| Per-channel signals, preprocessed RAVE data, references | Quest: `/projects/p32942/rave/rave_data/raw_dir/<subject>/`, `.../data_dir/YAEL/<subject>/` |
| Localization deliverables (MNI table, images, video) | Mac and Quest: `.../data_dir/YAEL/<subject>/deliverables/` |
| Working outputs and notes (NM27) | Mac: `~/Documents/Codex/2026-09-29/how/outputs/` |
| Presentations and docs | Dropbox: `Research/` |

Rules: never commit scans, EDF recordings, FreeSurfer folders, contact tables or figures with patient data. Scan
dates and other identifying details stay out of code comments and docs.
