---
name: seeg-pipeline-trainer
description: Run or teach the Hsieh lab SEEG imaging pipeline for one subject, from finding the scans on the lab share through FreeSurfer recon-all on Quest, surface checks, CT-to-T1 registration and YAEL electrode localization. Use this whenever someone wants to process, recon, localize, register or quality-check an SEEG/iEEG subject (NM or LC IDs such as NM31 or LC17), asks which subjects have MRI/CT/recons, needs to run recon-all or check FreeSurfer surfaces, wants to find an implant plan or EDF channel list, or is training a new lab member on localization, even if they don't name the pipeline.
---

# SEEG pipeline trainer: scans → recon-all → localized contacts

This skill walks one subject through the lab's imaging pipeline, one **checkpoint** at a time. Each checkpoint
ends with evidence (a command's output or an image) that a person looks at before moving on. The checks are where
errors get caught: a wrong T1, a misregistered CT or a bad pial surface spreads quietly into every contact
coordinate and thickness value after it.

It works in two modes. Ask which one at the start unless the user has said:

- **Do mode**: you run the steps and show the evidence at each checkpoint. For someone who knows the pipeline.
- **Teach mode**: the trainee does the judgment steps (picking scans, reading images, checking surfaces, placing
  contacts) and you explain what each step does and why, run the mechanical parts, and ask the questions in
  `references/teaching_guide.md`. Use it whenever the user says they are learning, training someone or new to
  this. Go at the trainee's pace and don't do their visual checks for them.

## Before starting

The scripts live in the **seeg-thickness** repo: `pipeline/tools/` (run on the Mac) and `pipeline/jobs/` (Slurm
jobs on Quest; mirrored at `/projects/p32942/rave/{tools,jobs}`). Find the repo (`git rev-parse --show-toplevel`
from inside it, or ask) and use its copies; the step-by-step manual is `docs/SUBJECT_PIPELINE_MANUAL.md`.
Define the YAEL Python once per shell; it has nibabel, scipy and matplotlib:

```bash
PY() { "$HOME/Library/r-rpymat/miniconda/envs/rpymat-conda-env/bin/python" -I "$@"; }
T=<repo>/pipeline/tools
```

Check the one-time setup (manual, "Before you start"): Quest account in allocation p32942, lab share mounted,
FreeSurfer 8.2 at `/Applications/freesurfer/8.2.0` with `~/license.txt`, R with RAVE/YAEL, and the `ssh quest`
ControlMaster entry.

**Things only the human can do, so ask rather than work around them:**
- **Logging in to Quest** (NetID password + Duo). When `ssh quest` says `Permission denied`, the shared login
  expired (it lasts up to 8 h and often less): ask the user to run `ssh quest` in Terminal, then retry. Never
  handle their password.
- **Mounting the share**: `open 'smb://fsmresfiles.fsm.northwestern.edu/fsmresfiles'` brings up Finder; off
  campus they need GlobalProtect VPN first.
- **Deciding** whether a recon or a localization is good enough. You show the evidence and say what you see.

**Data rules.** Scans, EDFs, recons, contact tables and patient-identifying slides stay in `~/rave_data/` and on
Quest, never in the repo or the skill. Don't repeat patient names or dates seen in slides or headers. Don't
modify anything on the lab share, and write on Quest only in the user's own folders (never under another
person's NetID folder, e.g. `/projects/p32942/jpk003/`).

## Checkpoint 1: find the subject's data

```bash
python3 $T/find_subject_data.py <SUBJ>
```

It searches every layout the lab has used (`DATA/NMH`, `LJDATA/NMH`, `LJDATA/LCH`; see
`references/data_layout.md`) and lists the MRI and CT folders, finished FreeSurfer recons (with version), earlier
FieldTrip localizations, electrode notes, implant slides and EDFs.

Decide the route from the output:

| What exists | Route |
|---|---|
| Finished recon in `<SUBJ>_RECON` (NM27+) | Checkpoint 2 for the CT only, then Checkpoint 5 |
| Finished recon elsewhere (older `3D_Images/freesurfer_pre-op*`, `Recon/freesurfer/freesurfer`) | Convert the T1 (Checkpoint 2), confirm it's the same scan with `recon_matches_t1.sh <recon> <T1>`, then Checkpoint 4 |
| No recon, MRI + CT present | Checkpoints 2 → 6 in order |
| No MRI or no CT | Stop: the subject can't be processed yet. Tell the user what's missing |

Also check FreeSurfer versions. The lab standard is 7.3.2 (NM27–31). Older recons used 6.0 or 7.2. Mixing
versions is fine for localization but not for comparing thickness across subjects, so say so if the user's
project uses thickness.

## Checkpoint 2: pick and convert the T1 and CT

```bash
PY $T/dicom_series.py "<share>/.../Scans/MR"     # or IMAGING/<SUBJ> T1..., Scans/CT, IMAGING/<SUBJ> post-implant CT bone
```

It lists every series and suggests one T1 and one CT. **Check the suggestion against the rules**, because the
script only ranks by name. The T1 must be the plain pre-contrast 3D T1 (MPRAGE/SPGR, ≤ 1.2 mm), not `POST`/gad and
not an `_MPR_Sag/_Cor` reformat. The CT must be thin-slice (≤ 1 mm), preferably a bone kernel, taken after the
implant, and not a scout, reformat or dose report. Flat folders of thousands of images are slow over the share
because every file is read; folders with one subfolder per series are fast.

Copy only the chosen series and convert it locally:

```bash
R=~/rave_data/raw_dir/<SUBJ>; mkdir -p $R/dicom_src/T1 $R/dicom_src/CT $R/source_NIfTI
rsync -a "<series folder>/" $R/dicom_src/T1/        # same for the CT series
X=~/Library/r-rpymat/miniconda/envs/rpymat-conda-env/bin/dcm2niix
$X -z y -b y -f <SUBJ>_T1w_dcm2niix -o $R/source_NIfTI $R/dicom_src/T1
$X -z y -b y -f <SUBJ>_CT -o $R/source_NIfTI $R/dicom_src/CT
PY $T/ct_t1_preview.py $R/source_NIfTI/<SUBJ>_T1w_dcm2niix.nii.gz $R/source_NIfTI/<SUBJ>_CT.nii.gz $R/scan_preview.png
```

The T1 is named `_dcm2niix` on purpose: later, `prepare_yael_from_nmh.sh` writes `<SUBJ>_T1w.nii.gz` from the
recon's own input, so the image YAEL uses always matches the surfaces exactly.

**Evidence:** `scan_preview.png`. The T1 is a sharp whole-brain T1 with dark vessels (bright vessels everywhere
mean contrast). The CT projections show shafts and wires, and the script reports "electrodes present". Show the
image and say what you see.

## Checkpoint 3: recon-all on Quest (5–8 h unattended)

```bash
FSD=/projects/p32942/<netid>_fs_subjects           # the user's own FreeSurfer folder on Quest
ssh quest "mkdir -p $FSD/T1_FILES $FSD/fs732_run"
rsync -a $R/source_NIfTI/<SUBJ>_T1w_dcm2niix.nii.gz quest:$FSD/T1_FILES/t1_<SUBJ>.nii.gz
ssh quest "cd /projects/p32942/rave && SUBJECTS_DIR=$FSD/fs732_run sbatch -J recon_<SUBJ> --export=ALL jobs/recon_all.sbatch <SUBJ> $FSD/T1_FILES/t1_<SUBJ>.nii.gz"
```

Compare md5 checksums on both sides after the upload. `recon_all.sbatch` uses FreeSurfer 7.3.2 with 4 cores and
16 GB, refuses to overwrite an existing subject, and checks `fsaverage` before starting, because a wrong
`fsaverage` only fails at the last step, hours in. Confirm the job reaches the `MotionCor` and `Talairach` lines
in its log (`/projects/p32942/rave/logs/recon_<SUBJ>_<job>.log`) before leaving it.

**Progress check:**
`ssh quest "squeue -j <job>; tail -2 $FSD/fs732_run/<SUBJ>/scripts/recon-all-status.log"`. The steps run in
roughly this order: CA Reg → Fix Topology → White/Pial Surf → Sphere/Surf Reg → Cortical Parc → BA_exvivo.
**Done** when the log's last line is `finished without error`. On failure, read the end of
`scripts/recon-all.log` and see `references/troubleshooting.md`. A failure in the last steps can usually be
finished with `recon-all -s <SUBJ> -<step>` instead of a rerun.

## Checkpoint 4: check the surfaces

```bash
mkdir -p $R/rave-imaging/fs && rsync -a --exclude tmp/ --exclude trash/ quest:$FSD/fs732_run/<SUBJ>/ $R/rave-imaging/fs/
PY $T/surface_qc.py $R/rave-imaging/fs $R/qc_surfaces.png
PY $T/surface_qc.py $R/rave-imaging/fs $R/qc_surfaces_temporal.png --temporal
grep -m1 'orig.nofix lheno' $R/rave-imaging/fs/scripts/recon-all.log      # topology defects before fixing
```

**Evidence:** yellow (white surface) on the grey/white boundary and red (pial) on the outer grey-matter edge, in
every slice, never in skull, dura or eyes. Temporal lobes, the temporal pole and the occipital base fail most
often. For context, the Euler numbers (`lheno`/`rheno`) for NM27/28/30 were -14 to -56; NM29 was about -400 and
still usable. Larger magnitudes mean more defects to look for, not automatic failure. Young children's scans
and lesions fail more often.

To look closer, open it in Freeview (give the user this command to run themselves in teach mode):

```bash
export FREESURFER_HOME=/Applications/freesurfer/8.2.0 FS_LICENSE=$HOME/license.txt; source $FREESURFER_HOME/SetUpFreeSurfer.sh; F=$R/rave-imaging/fs; freeview -v $F/mri/T1.mgz $F/mri/aparc+aseg.mgz:colormap=lut:opacity=0.25:visible=0 -f $F/surf/lh.white:edgecolor=yellow $F/surf/rh.white:edgecolor=yellow $F/surf/lh.pial:edgecolor=red $F/surf/rh.pial:edgecolor=red -viewport coronal &
```

(bash/zsh syntax; in tcsh type `zsh` first.) Fixing surfaces by hand (control points, white-matter or brainmask
edits) is beyond this skill: report the problem and where it is.

## Checkpoint 5: register the CT to the T1 (and the T1 to MNI)

NMH-layout subjects with `<SUBJ>_RECON` on the share:

```bash
$T/prepare_yael_from_nmh.sh <SUBJ> --mni
```

Any other subject (recon from Checkpoint 3 or a reused older recon, CT converted in Checkpoint 2):

```bash
RECON_DIR=$R/rave-imaging/fs $T/prepare_yael_from_nmh.sh <SUBJ> --mni
```

CT-to-T1 takes about 1–4 min, and the MNI mapping about 60–70 min more. Run it in the background and carry on
once `PREP_LOG.txt` shows `CT registered to T1w`.

```bash
PY $T/ct_mri_overlay_qc.py $R/rave-imaging/coregistration $R/ct_on_t1_alignment.png
```

**Evidence:** the cyan CT bone outline sits on the skull in all 12 slices, skull base included, and the red metal
enters on the side the plan says. Any shift means the registration failed, so stop: every contact would inherit
the error.

## Checkpoint 6: shaft names, contact counts and channels

Sources, best first:
1. The implant plan: EPMC slides (`<SUBJ> EPMC*.pptx`, also in `DATA/NM27-35 ppts`), with shaft letters, targets
   and the grey-white chart. For LC subjects the implant diagram is usually the last slide of
   `Info/<SUBJ>_neuropsych.pptx`. Slides are often images, so extract and look at them.
2. The EDF header gives the exact shaft names, contact counts and channel numbers:

```bash
python3 $T/edf_channels.py <file.edf> --shafts "A,B,C"       # names from the plan; use A=12 to fix a count
python3 $T/edf_channels.py <file.edf> --shafts "pIns,SFG,M Face" --out $R/edf_channels.tsv   # LC-style names work
```

It only reads the header, so it's fine over the share. If the plan is missing, list the shaft names from the
header's labels first (any EDF reader, or run the tool with a guess and read the "Not used" line). Write
`$R/targets.tsv` (`shaft<TAB>clinical_target`). When an abbreviation's meaning is a guess, say so and ask the
clinical team. Plans often differ from the final implant (extra or dropped shafts), so trust the EDF and the CT
over the plan for counts.

## Checkpoint 7: localize, check, deliver

Follow the manual: **Step 3** (YAEL by hand; the trainee does this in teach mode), **Step 4** (`ct_shaft_check.py`
and `validation_frames.py`, fixing every flag), **Step 9** (`rebuild_deliverables.sh`). Signal processing
(manual Steps 5–8) needs the localization first and runs on Quest.

## How to report a checkpoint

Keep it short and concrete, and show the evidence image when there is one:

```
Checkpoint N, <name>: PASSED / NEEDS ATTENTION / BLOCKED
Did: <one line>
Evidence: <file> — <what you see in it>
Next: <next checkpoint, or the decision the user must make>
```

## Reference files

- `references/data_layout.md`: where subjects live on the share and on Quest, the folder layouts and what's
  writable. Read it when `find_subject_data.py` finds nothing or something unexpected.
- `references/troubleshooting.md`: every known failure, with its cause and fix. Read it on any error.
- `references/teaching_guide.md`: what to explain and ask at each checkpoint in teach mode.
