# Where the data lives

## Lab share

Mounted on the Mac as `/Volumes/fsmresfiles/NeurologicalSurgery/Hsieh_Lab` (after a reconnect it can be
`/Volumes/fsmresfiles-1/...`; the tools look for both). Connect with Finder → Go → Connect to Server →
`smb://fsmresfiles.fsm.northwestern.edu/fsmresfiles` (GlobalProtect VPN off campus). Treat it as read-only.

| Folder | Who | Layout |
|---|---|---|
| `DATA/NMH/NM27`–`NM36` | newer NM subjects | `<SUBJ>_RECON/` (finished recon, FreeSurfer 7.3.2), `IMAGING/<SUBJ> T1 ...` and `IMAGING/<SUBJ> post-implant CT bone/` (or `<SUBJ> T1 MRI/`, `<SUBJ> post-implant CT bone/` at top level), `<SUBJ>.edf`, `<SUBJ> EPMC*.pptx`, `YAEL_localization/` |
| `DATA/NMH/NM25`, `NM26` | transition | `Scans/{MR,CT}/` (DICOMDIR + flat `IMAGES/`), `Recon/<SUBJ>/3D_Images/freesurfer_pre-op/freesurfer` (FS 7.2) and `..._6.0.0/freesurfer` (FS 6.0), `Recon/Recon_<date>/FT_Pipeline/` (FieldTrip localization), `Recon/<SUBJ>/Notes/<SUBJ>_Elec_Notes.xlsx` |
| `LJDATA/NMH/NM01`–`NM25` | older NM subjects | `Scans/MR/*.nii` (T1 already NIfTI; often **no CT**), `Recon/freesurfer/freesurfer` (finished recon), `Recon/Recon_<date>/FT_Pipeline/Electrodes/` (`*_elec_mni_frv.mat`, `native.txt`, `MNI.txt`) |
| `LJDATA/LCH/LC02`–`LC16` | Lurie Children's subjects | `Scans/{MR,CT}/dicom/SER000NN/` (one folder per series), `Recon/...` as above, `Info/<SUBJ>_neuropsych.pptx` (implant diagram is usually the last slide), EDFs under `Tasks/` |
| `DATA/NM27-35 ppts/` | | EPMC implant slides by subject |
| `FILE/recon_progress_tracker.xlsx` | | lab tracker: MRI/CT on share, recon run, localization, EDF offload, per subject and person |

Notes:
- Recon copies on the share lose their symlinks: `surf/lh.pial` is missing but `surf/lh.pial.T1` is the same file.
  The tools fall back to it.
- `Elec_Notes.xlsx` sheets hold one row per contact: name, coordinates (MNI) and atlas labels. They are a finished
  localization, not an implant plan.
- An old recon may have been run on a rotated (AC-PC) or resampled copy of the T1, so its `mri/rawavg.mgz` won't
  match the DICOM voxel for voxel. Use `recon_matches_t1.sh` (rigid alignment + correlation) to confirm it's the
  same scan.

## Quest

| Path | What | Writable by you? |
|---|---|---|
| `/projects/p32942/rave/` | lab RAVE install: `env.sh`, `tools/`, `jobs/`, `logs/`, `rave_data/` | yes (group) |
| `/projects/p32942/rave/logs/` | Slurm logs for all jobs | yes |
| `/projects/p32942/<netid>_fs_subjects/` | your own FreeSurfer subjects (create it) | yours |
| `/projects/p32942/rut3063/RECON-ALL/` | where NM27–31 recons were run (emptied after moving to the share) | no, someone else's |
| `/projects/p32942/LOGS/`, other NetID folders | other people's | no; never write there, and never touch `jpk003/` |
| `/projects/p32942/license.txt` | FreeSurfer license | read |

FreeSurfer on Quest: `module load freesurfer/7.3.2`, then `source $FREESURFER_HOME/SetUpFreeSurfer.sh`. The
module loads but `recon-all` isn't on PATH until that `source`. Its subjects folder needs `fsaverage` from the
same version: `ln -s $FREESURFER_HOME/subjects/fsaverage $SUBJECTS_DIR/fsaverage` (the job script does this).

## Mac (per subject)

| Path | What |
|---|---|
| `~/rave_data/raw_dir/<SUBJ>/dicom_src/` | local copies of the chosen DICOM series |
| `~/rave_data/raw_dir/<SUBJ>/source_NIfTI/` | `<SUBJ>_T1w.nii.gz` (= recon's rawavg), `<SUBJ>_CT.nii.gz`, `_dcm2niix` originals |
| `~/rave_data/raw_dir/<SUBJ>/rave-imaging/fs/` | the recon YAEL uses |
| `~/rave_data/raw_dir/<SUBJ>/rave-imaging/coregistration/` | CT registered to T1 |
| `~/rave_data/raw_dir/<SUBJ>/PREP_LOG.txt` | sources, checksums, versions, timings of preparation |
| `~/rave_data/data_dir/YAEL/<SUBJ>/rave/meta/electrodes.csv` | the localization |
| `~/rave_data/data_dir/YAEL/<SUBJ>/deliverables/` | MNI table (.mat/.npy/.csv), 3-view images, validation video |
