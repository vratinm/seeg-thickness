# Troubleshooting

Each row was hit on a real subject. Find the symptom, then check the cause before applying the fix.

## Access

| Symptom | Cause | Fix |
|---|---|---|
| `Permission denied (publickey,...,password,...)` from `ssh quest` | the shared Quest login expired (ControlPersist up to 8 h, often sooner) | ask the user to run `ssh quest` in Terminal (password + Duo), then retry. Never enter credentials yourself |
| `/Volumes/fsmresfiles/...: No such file or directory` mid-session | the share disconnected (VPN drop, sleep) | `open 'smb://fsmresfiles.fsm.northwestern.edu/fsmresfiles'`; it may come back as `/Volumes/fsmresfiles-1` |
| `mkdir: cannot create directory` on Quest | not your folder | use `/projects/p32942/<netid>_fs_subjects/` or `/projects/p32942/rave/` |
| `FreeSurfer license not found` | no `~/license.txt` on the Mac | get the free license from the FreeSurfer site, or set `FS_LICENSE` |

## Choosing scans

| Symptom | Cause | Fix |
|---|---|---|
| `dicom_series.py` suggests nothing for T1 | descriptions don't say MPRAGE/T1, or only post-contrast exists | read the list yourself. A post-contrast T1 works badly for recon-all; ask the lab whether a pre-contrast one exists |
| T1 preview shows bright vessels everywhere | contrast-enhanced T1 | pick the series without POST/gad; if none exists, note it on every output |
| CT preview has no metal | pre-implant CT (planning scan) | find the post-implant CT (later date, "post" in the folder name) |
| `dicom_series.py` very slow | flat folder of thousands of images over the share | let it run, or copy the folder locally first |
| JSON errors from dcm2niix sidecars | dcm2niix writes invalid JSON for some CT kernels (`Hr44s\3`) | `dicom_series.py` reads the fields as text; with other tools, don't `json.load` sidecars blindly |

## recon-all

| Symptom | Cause | Fix |
|---|---|---|
| job fails within seconds; log only shows "Users must execute this command after loading the module" | `set -e` + `SetUpFreeSurfer.sh` (it returns nonzero internally) | `recon_all.sbatch` wraps the source in `set +eu ... set -eu`; keep that if you edit it |
| fails at `BA_exvivo Labels` after 4–5 h: `Label BA1_exvivo does not exist in SUBJECTS_DIR fsaverage` | `$SUBJECTS_DIR/fsaverage` missing, broken (e.g. a link to `/usr/local/freesurfer`) or from another version | don't rerun everything: make a folder with links to the subject and to `$FREESURFER_HOME/subjects/fsaverage`, set `SUBJECTS_DIR` to it, run `recon-all -s <SUBJ> -balabels` (about 10 min). The current job script checks this up front |
| `<SUBJ> already exists` | the job refuses to overwrite | rename or remove the old folder only after checking with the user what it is |
| `recon-all` not found after `module load` | the module only sets `FREESURFER_HOME` | `source $FREESURFER_HOME/SetUpFreeSurfer.sh` |
| status log ends `exited with ERRORS` | read the last 40 lines of `scripts/recon-all.log` | late steps (parcellation, labels, stats) can be redone alone with `recon-all -s <SUBJ> -<step>`; early failures (Talairach, skull strip) need a look at the T1 |
| slow (> 10 h) | busy node or big image | normal range is 4–8 h with 4 cores |

## Surfaces and registration

| Symptom | Cause | Fix |
|---|---|---|
| pial (red) in skull or dura | skull strip left tissue | report the location; fixing needs brainmask edits (beyond this skill) |
| white (yellow) misses temporal pole or a gyrus | intensity drop / topology defect | report; control points or white-matter edits needed |
| very negative Euler number (hundreds) | many topology defects before fixing | look harder, but it isn't automatically bad (NM29 ≈ -400 was usable) |
| CT outline shifted against the skull in some slices | CT→T1 registration failed | rerun `prepare_yael_from_nmh.sh <SUBJ> --force` (check `CT_DIR`); if it fails again, check the CT is a full-head series |
| `recon_matches_t1.sh` correlation < 0.9 | different scan, or wrong file | compare the T1 and the recon's `rawavg.mgz` side by side; never reuse a recon you can't match |

## Channels and plans

| Symptom | Cause | Fix |
|---|---|---|
| `edf_channels.py` says `no X1 channel` | name differs from the EDF label (case, spaces) | use the label exactly as in the EDF; quote names with spaces: `--shafts "M Face,AntT"` |
| plan has fewer targets than the EDF has shafts | the final implant differed from the plan | trust EDF + CT for names and counts; match targets by position and ask the clinical team |
| long runs of `C164`... `C256` in "Not used" | empty amplifier inputs | ignore |

For localization (YAEL), CT-check flags and signal processing, see the manual's own troubleshooting table
(`docs/SUBJECT_PIPELINE_MANUAL.md`).
