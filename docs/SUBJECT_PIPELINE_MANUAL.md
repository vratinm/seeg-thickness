# SEEG subject pipeline manual (YAEL + RAVE on Quest)

This manual takes one new subject (for example NM29) from the NMH folder on the lab share to localized contacts and preprocessed, referenced, quality-checked signals on Quest. It needs no Claude: every step is a command or a click listed here.

The scripts are in this repo under `pipeline/`. `pipeline/tools/` mirrors `/projects/p32942/rave/tools` on Quest and `pipeline/jobs/` mirrors `/projects/p32942/rave/jobs`; the Quest copies are the ones the commands below use. After changing a script here, copy it to Quest (`rsync -a pipeline/tools/ quest:/projects/p32942/rave/tools/`, same for `jobs/`).

## At a glance

**Once the FreeSurfer recon is done, localization takes about 1.5 h of hands-on work and 2.5–3 h from start to deliverables.** The signal steps add about 5 h, all unattended, so they fit overnight. Times are NM28's (14 shafts, 166 contacts, 66 min EDF).

| Step | Where | Hands-on | Elapsed | Output |
| --- | --- | --- | --- | --- |
| 1. Gather inputs, read EDF channels | Mac | 10 min | 10 min | YAEL plan, channel lists |
| 2. Prepare imaging | Mac | 2 min | 35 min, + 70 min MNI mapping (runs during Step 3) | T1, CT registered to T1, MNI mapping |
| 3. Localize in YAEL | Mac | 45–60 min | 45–60 min | `electrodes.csv` |
| 4. CT check and per-shaft pictures | Mac | 5 min | 5 min (+15 min fixes if flagged) | check table, validation frames |
| 5. Copy to Quest | Mac → Quest | 2 min | 10 min imaging; 1–2 h for the EDF over VPN | subject on Quest |
| 6. Convert EDF, preprocess | Quest | 2 min | about 2 h | notch-filtered voltage, wavelet power/phase |
| 7. Reference schemes | Quest | 1 min | 25 min | bipolar, common average |
| 8. Signal QC figures | Quest | 10 min reading | 20 min | line-noise and spectral QC |
| 9. Localization deliverables | Mac + Quest | 5 min | 15 min | MNI electrode table (.mat/.npy/.csv), 3-view images, validation video |

The localization path is Steps 1–4, then the imaging part of Step 5, then Step 9. The signal path (rest of Step 5, then 6–8) needs Step 3's `electrodes.csv` but can run in parallel with Step 9.

## Before you start (once per person)

You need a Mac for the imaging and YAEL steps and a Quest account for everything with signals.

| What | How | Check it works |
| --- | --- | --- |
| Quest account in allocation **p32942** | Request through Northwestern IT; log in needs your NetID password + Duo | `ssh quest` then `groups` lists `p32942` |
| Lab share (NMH folders, EDFs) | Finder → Go → Connect to Server → `smb://fsmresfiles.fsm.northwestern.edu/fsmresfiles`, NetID login; off campus turn on GlobalProtect VPN first | `ls /Volumes/fsmresfiles/NeurologicalSurgery/Hsieh_Lab/DATA/NMH` |
| R + RAVE/YAEL on the Mac | Install with `ravemanager` (see the YAEL guide), then in R: `ravemanager::configure_python()` (creates YAEL's Python with dcm2niix, nibabel, scipy, ANTs) | `Rscript -e 'rave::start_yael()'` opens YAEL in the browser |
| FreeSurfer 8.2 on the Mac | Install to `/Applications/freesurfer/8.2.0`; put your free FreeSurfer license at `~/license.txt` | `ls ~/license.txt` |
| RAVE on Quest | Already installed for the lab. First time only: `source /projects/p32942/rave/env.sh && Rscript /projects/p32942/rave/jobs/setup_user.R` | job logs appear in `/projects/p32942/rave/logs` |

**Make `ssh quest` reuse one login.** Quest asks for password + Duo on every connection. Add this to `~/.ssh/config` on the Mac (replace `NETID`), then run `mkdir -p ~/.ssh/cm`. After one `ssh quest` login in Terminal, every later `ssh`, `scp` and `rsync` to `quest` in the next 8 hours reuses it.

```
Host quest
    HostName quest.northwestern.edu
    User NETID
    ControlMaster auto
    ControlPath ~/.ssh/cm/%r@%h:%p
    ControlPersist 8h
    ServerAliveInterval 60
```

**Get the scripts onto the Mac** (repeat whenever they change):

```bash
rsync -a quest:/projects/p32942/rave/tools/ ~/seeg_tools/
```

In the commands below, `PY` is YAEL's Python (it has nibabel, scipy and matplotlib). Define it once per Terminal window, or add the line to `~/.zshrc`:

```bash
alias PY="$HOME/Library/r-rpymat/miniconda/envs/rpymat-conda-env/bin/python -I"
```

## Step 0: Subjects without a finished recon, or not in the NMH layout

Older NM subjects (`LJDATA/NMH`), LC subjects (`LJDATA/LCH`) and NM25/NM26 are filed differently, and some have no
FreeSurfer recon yet. For those, follow the checkpoints in `skills/seeg-pipeline-trainer/SKILL.md`: find the data
(`find_subject_data.py`), pick and convert the T1 and CT (`dicom_series.py`, `ct_t1_preview.py`), run recon-all on
Quest (`jobs/recon_all.sbatch`), check the surfaces (`surface_qc.py`), or confirm an existing recon matches the T1
(`recon_matches_t1.sh`). Then continue here at Step 1, and run Step 2 as
`RECON_DIR=~/rave_data/raw_dir/<SUBJ>/rave-imaging/fs prepare_yael_from_nmh.sh <SUBJ> --mni`.

## Step 1: Gather the subject's inputs (Mac, 10 min)

Everything starts from the subject's NMH folder on the lab share, `.../Hsieh_Lab/DATA/NMH/NM29/`:

| Item | Where in the NMH folder | Used for |
| --- | --- | --- |
| Finished FreeSurfer recon | `NM29_RECON/` (its `scripts/recon-all-status.log` ends "finished without error") | brain surfaces, atlas labels, T1 |
| Post-implant CT (DICOM) | `IMAGING/NM29 post-implant CT bone/` | finding the contacts |
| Clinical EEG recording | `NM29.edf` | signals, channel numbers |
| Implant plan | EPMC slides (`NM29 EPMC*.pptx`) or the mapped PDF: shaft letters, entry, target, grey-white chart, OR photo of the bolts | shaft names, contact counts, targets |

1. **Count the contacts per shaft** from the grey-white chart (one row per shaft, one cell per contact; black cells are not contacts). If there is no chart (NM29), give only the shaft letters and the counts are read from the EDF labels; confirm them against the CT in Step 2.
2. **Read the EDF's channel list.** This reads only the file header, so it is fine over the lab share:

```bash
mkdir -p ~/rave_data/raw_dir/NM29
python3 ~/seeg_tools/edf_channels.py /Volumes/fsmresfiles/NeurologicalSurgery/Hsieh_Lab/DATA/NMH/NM29/NM29.edf --shafts A=12,B=15,C=12 --out ~/rave_data/raw_dir/NM29/edf_channels.tsv | tee ~/rave_data/raw_dir/NM29/edf_channels.txt
# without a grey-white chart: --shafts A,B,C,...  (counts inferred from the EDF labels)
```

It prints the **YAEL plan** (each shaft's EDF channel numbers in contact order, for Step 3), the **depth-channel list** (Step 6) and the **common-average groups**, one per amplifier block between the EDF's REF channels (Step 7). It lists PROBLEMS when a contact has no EDF channel or a label appears twice (NM29's N9/N10 were duplicated on channels 130–131: they turned out to be unconnected inputs, shown by their signals being uncorrelated with the real N contacts and 17× larger). A shaft flagged "out of EDF order" needs the extra check in Step 3.

3. **Write the targets file** (optional): two tab-separated columns, `shaft` and `clinical_target`, one row per shaft from the plan. Save it as `~/rave_data/raw_dir/NM29/targets.tsv`.

## Step 2: Prepare the imaging for YAEL (Mac, about 1 h 45 min unattended)

```bash
~/seeg_tools/prepare_yael_from_nmh.sh NM29 --mni
```

1. Copies the recon to `~/rave_data/raw_dir/NM29/rave-imaging/fs/`.
2. Makes the T1 from the recon's own input (`mri/rawavg.mgz`), so the T1 and the recon match exactly.
3. Converts the CT DICOM with dcm2niix and keeps the largest series (the thin bone series).
4. Registers the CT to the T1 with YAEL (ANTs rigid, about 1 min).
5. With `--mni`: maps the T1 to the MNI152 2009b template, nonlinear (ANTs affine + SyN, about 60–70 min on a laptop). The MNI coordinates in the deliverables come from this.

You do not have to wait for the MNI mapping: once `PREP_LOG.txt` shows `CT registered to T1w`, check the alignment and start Step 3. Everything is logged in `~/rave_data/raw_dir/NM29/PREP_LOG.txt`. Rerunning keeps finished outputs; `--force` redoes them; `CT_DIR=...` overrides the CT folder; `--mni-only` adds only the MNI mapping to an already localized subject.

**Check the CT–MRI alignment** before localizing:

```bash
PY ~/seeg_tools/ct_mri_overlay_qc.py ~/rave_data/raw_dir/NM29/rave-imaging/coregistration ~/rave_data/raw_dir/NM29/ct_on_t1_alignment.png
```

The cyan CT bone outline must sit on the skull in every slice. If it is shifted in any view, the registration failed: redo it before placing any contact.

**Optional: list the shafts the CT shows** (counts, entry points, deep ends), to match plan letters to trails:

```bash
PY ~/seeg_tools/ct_shaft_check.py ~/rave_data/raw_dir/NM29/rave-imaging ~/rave_data/raw_dir/NM29/ct_check
```

## Step 3: Localize the contacts in YAEL (Mac, about 1 h of clicking)

1. Start YAEL: `Rscript -e 'rave::start_yael()'` (use Chrome).
2. **Skip the MRI/CT preprocessing screen** (Step 2 did it; its Proceed button would rerun the recon). Go to **Electrode Localization**, project `YAEL`, subject `NM29`.
3. **Enter the electrode plan**, one row per shaft, type sEEG, with each shaft's Channels string copied exactly from `edf_channels.txt`. Check the total.
4. Click **Refresh file list**, then **Load subject**. Confirm the CT overlay sits on the T1.
5. **Place shaft by shaft**, contact 1 = deepest: in Edit Mode `CT/volume`, click the deepest and the outermost bead, Interpolate, check every contact in the side panels (Slice Mode `snap-to-electrode`), fix stragglers in `refine` mode. **Stage after each shaft**, **Save** at the end. Saving writes `~/rave_data/data_dir/YAEL/NM29/rave/meta/electrodes.csv` and keeps dated backups beside it.

**Faster: pre-place every contact from the CT, then review.** After the plan is entered and the subject loaded once (so `electrodes_unsaved.csv` exists), and with `ct_shafts.tsv` from Step 2, write `shaft_map.tsv` (tab-separated: `shaft`, `contacts`, `ct_shaft`; optional `pattern` such as `3:5:13.1` for 3 groups of 5 with a 13.1 mm gap) naming which CT line is which shaft, then:

```bash
PY ~/seeg_tools/autoplace_contacts.py ~/rave_data/raw_dir/NM29/rave-imaging ~/rave_data/raw_dir/NM29/ct_check/ct_shafts.tsv ~/rave_data/raw_dir/NM29/shaft_map.tsv ~/rave_data/raw_dir/NM29/autoplace.csv ~/rave_data/data_dir/YAEL/NM29/rave/meta/electrodes_unsaved.csv
```

Refresh and **Load subject** again: every contact appears placed. Per shaft, click the group, then **Re-compute FreeSurfer labels**; stage, check and save as below. Against hand placements of NM27 to NM32 (934 contacts) it was within 1 mm for 99% of contacts the CT shows (median 0.09 mm). Shafts where the CT is saturated (one solid rod, `method` = `estimated` in `autoplace.csv`) are placed from the tip with standard spacing and can be 1 to 3 mm off: check those first in the validation frames. Naming shafts is not automated. Test it again on any subject with `tools/validate_autoplace.py`.

**Useful YAEL settings** (Volume / Surface / Electrode settings panels): `Voxel Min` ≈ 2500 so each contact is a separate bead (≈ 20000 for extended-range CTs like NM27's); hide the brain surface (`Left Hemisphere` → `hidden` or `mesh clipping x 0.3`); `Slice Mode` → `snap-to-electrode` or `line-of-sight` for oblique shafts. In `refine` mode, double-click a contact to highlight it, then keys **1/2/3** move it +0.1 mm in x/y/z (Shift for −); the `- tkrRAS` readout shows its position; `Auto-Adjust Highlighted` pulls it to the nearest CT peak.

**Telling shafts apart.** Match each CT trail to the plan by entry point, target, contact count and the OR photo of the labelled bolts. Same-count shafts are easy to swap (NM28's C and D): decide by target position and the per-shaft planning screenshots in the EPMC slides.

**Rules that prevent lost work:**

- Never change the plan after placing contacts without saving first; a changed plan can silently drop contacts.
- Click **Refresh file list** before every **Load subject**.
- A shaft "out of EDF order" (NM27's O: `1-10,23-24,11-13`) must be typed in contact order; YAEL re-sorts it on reload, so check its labels after saving.
- Dated `electrodes_[date].csv` backups in the same folder hold every earlier save.

## Step 4: Check the localization against the CT (Mac, 5 min)

```bash
PY ~/seeg_tools/ct_shaft_check.py ~/rave_data/raw_dir/NM29/rave-imaging ~/rave_data/data_dir/YAEL/NM29/rave/meta/electrodes.csv ~/rave_data/raw_dir/NM29/ct_check
PY ~/seeg_tools/validation_frames.py ~/rave_data/raw_dir/NM29/rave-imaging ~/rave_data/data_dir/YAEL/NM29/rave/meta/electrodes.csv ~/rave_data/data_dir/YAEL/NM29/deliverables/validation ~/rave_data/raw_dir/NM29/ct_check/yael_vs_ct.tsv ~/rave_data/raw_dir/NM29/targets.tsv
```

Each YAEL shaft gets one line ending in `ok` or a flag; fix flags in YAEL and rerun:

| Flag | Meaning | Usual fix |
| --- | --- | --- |
| `CT shows N contacts` | different count than the CT trail | wrong count in the plan, or two shafts swapped |
| `X is 2.3 mm from any CT contact` | contact off its bead | move it onto the bead |
| `spacing 2.7-7.6 mm` | uneven spacing (should be ~3.5 mm) | a contact skipped or doubled (NM29: B10 skipped a bead, W14/W15 on one bead) |
| `contact 1 is not the deepest` | shaft numbered backwards | re-place from the deep end |
| `CT shaft #n claimed by more than one YAEL shaft` | two plan rows on one trail | one belongs on another trail |

Expected and fine: the outermost contact of a long shaft can sit in the bolt, so the CT counts one fewer and that contact is ~4 mm from any detected bead. **Limits:** the automatic check misses or splits shafts on extended-range or thick-slice CTs (NM27) and when contacts are fused into a solid rod (NM29's Z). Always confirm with the per-shaft pictures in `deliverables/validation/frames/`: every numbered ring must sit on a metal bead, in a straight evenly spaced row.

## Step 5: Copy the subject to Quest (Mac, 10 min + EDF copy)

Log in with `ssh quest` first; keep the Mac plugged in with the lid open.

```bash
R=/projects/p32942/rave/rave_data; NMH=/Volumes/fsmresfiles/NeurologicalSurgery/Hsieh_Lab/DATA/NMH
ssh quest "mkdir -p $R/raw_dir/NM29/source_EDF $R/data_dir/YAEL"
rsync -a --chmod=Dg+rwxs,Fg+rw --exclude tmp/ ~/rave_data/raw_dir/NM29/rave-imaging ~/rave_data/raw_dir/NM29/source_NIfTI quest:$R/raw_dir/NM29/
rsync -a --chmod=Dg+rwxs,Fg+rw ~/rave_data/data_dir/YAEL/NM29 quest:$R/data_dir/YAEL/
caffeinate -i rsync -a --partial --chmod=Fg+rw $NMH/NM29/NM29.edf quest:$R/raw_dir/NM29/source_EDF/
```

The EDF copy took 9 min on campus and nearly 2 h over VPN. If it stops, rerun the same line (`--partial` resumes). Compare byte counts on both sides when it finishes. After any later YAEL fix, copy the YAEL subject again (second `rsync`).

## Step 6: Convert the EDF and preprocess (Quest, about 2 h unattended)

```bash
cd /projects/p32942/rave
CH=1-19,21-37,44-70,72-129,136-189,200-211      # NM29's depth list from edf_channels.txt
J1=$(sbatch --parsable jobs/convert_edf.sbatch NM29 /projects/p32942/rave/rave_data/raw_dir/NM29/source_EDF/NM29.edf $CH)
sbatch --dependency=afterok:$J1 -c 10 --mem=180G -t 12:00:00 jobs/preprocess.sbatch YAEL NM29 import,notch,wavelet rec01 $CH 2000
```

**Memory:** about 0.0015 GB per channel-minute per core (NM27: 127 ch × 40 min × 8 cores used 64 GB; NM28: 166 ch × 66 min × 10 cores peaked at 156 GB); request that plus 15%. A job killed for memory can be rerun with only the failed step (e.g. `... preprocess.sbatch YAEL NM29 wavelet`).

Logs in `/projects/p32942/rave/logs/` must show: convert `gaps between records: 0`, `Wrote N files`, `mismatches: 0` (the job stops on EDF gaps or if an EDF channel name differs from the YAEL label for that channel number); preprocess `import done ... all have a localized contact: TRUE | all contacts imported: TRUE`, `notch done: N of N`, `wavelet done`. NM28 took 4 min + 1 h 53 min.

## Step 7: Reference schemes (Quest, about 25 min)

```bash
sbatch --dependency=afterok:<preprocess job> --mem=96G -t 04:00:00 jobs/reference.sbatch YAEL NM29 "1-19,21-37,44-70;72-129;136-189;200-211"
```

Writes `meta/reference_bipolar.csv` (each contact minus the next on its shaft) and `meta/reference_car_ampgroup.csv` (each contact minus its amplifier group's average) without changing stored signals. NM27's common average merged two blocks (its EDF has a third REF at 135); bipolar is unaffected.

## Step 8: Signal QC figures (Quest, about 20 min)

```bash
sbatch --dependency=afterok:<reference job> jobs/qc_figures.sbatch YAEL NM29 rec01 47     # 47 = example contact
```

| Figure | What to look for |
| --- | --- |
| `line_noise_map` | After notch every contact ≤ 1x at 60/180 Hz; contacts still > ~1.3x after referencing are noisy (NM28: W1, W14, U6). Raw-noise jumps between amplifier groups confirm the groups. |
| `reference_comparison_ch<N>` | Line-noise spikes gone after notch; referencing lowers shared low-frequency power. |
| `spectral_profile_bipolar` | Rows bright red at all frequencies are broadband outliers; if they match line-noise outliers, treat as noisy. |

## Step 9: Localization deliverables (Mac + Quest, about 10 min)

One command after Steps 4–5 (and after every later change to the localization):

```bash
~/seeg_tools/rebuild_deliverables.sh NM29          # add --wait to start automatically at your next YAEL Save
```

It runs the CT check, copies the localization to Quest, builds the electrode table, renders the three views on Quest and makes the validation video. Output in `~/rave_data/data_dir/YAEL/NM29/deliverables/` (also on Quest):

| File | Contents |
| --- | --- |
| `NM29_electrodes.mat` | MATLAB table `electrodes`, nElec × 5: name, mni_x, mni_y, mni_z, tissue (grey / white / outside); `load` or double-click |
| `NM29_electrodes.npy` / `.csv` | the same table for Python / spreadsheets |
| `NM29_electrodes_full.csv` | EDF channel, shaft, contact number, native and MNI coordinates, atlas regions, tissue distances, clinical target |
| `NM29_electrodes_3views.png` (+ one PNG per view) | sagittal (implanted hemisphere), axial (from above), coronal (from the front, left on the right) |
| `validation/NM29_validation.mp4` (+ `.gif`, `frames/`) | per-shaft CT and T1 cut along each shaft with the contacts drawn on |

- **MNI** = MNI152NLin2009bAsym through YAEL's nonlinear registration. Do not use the `MNI152_x/y/z` columns in `electrodes.csv`: they come from FreeSurfer's affine Talairach estimate and were 3.6–4.5 mm off for NM27/NM28 and 21 mm off for NM29 (tilted `talairach.xfm`).
- **Tissue:** grey if grey matter lies within 1 mm of the contact centre, outside if more than 1.2 mm from any grey or white matter, else white (subject's own FreeSurfer aparc+aseg). 83% agreement with NM28's clinical grey-white chart; the rest sit on the boundary.

Optional: `Rscript ~/seeg_tools/rave_3d_figure.R NM29 <out> <targets.tsv>` (interactive 3D page); `prepare_fieldtrip_verify.m` / `open_fieldtrip_verify.m` (FieldTrip cross-check on Quest).

## Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| `Permission denied` from `ssh quest` | shared login expired (8 h) | `ssh quest` again in Terminal |
| Copy to Quest stops | Mac slept (lid closed) or VPN dropped | lid open, `caffeinate -i`, rerun the `rsync` |
| `FreeSurfer license not found` | license file missing | `~/license.txt` or `FS_LICENSE=...` |
| YAEL contacts all at 0,0,0 after loading | plan changed after placing | restore the last dated backup, Refresh file list, load again |
| `lh.pial` missing on Quest | symlink lost on the lab share | scripts fall back to `lh.pial.T1` |
| Preprocess `OUT_OF_MEMORY` | wavelet memory | rerun only `wavelet` with more memory or fewer cores |
| RAVE EDF import on the Mac stalls | it loads every channel at once | always convert with `convert_edf.sbatch` on Quest |
| `.mat` "won't open" | MATLAB desktop still starting | wait, or check with `matlab -nodesktop`; the CSV holds the same data |

## Where everything lives

| Script | Runs on | Step |
| --- | --- | --- |
| `tools/find_subject_data.py`, `tools/dicom_series.py`, `tools/ct_t1_preview.py` | Mac | 0 |
| `jobs/recon_all.sbatch` | Quest | 0 |
| `tools/surface_qc.py`, `tools/recon_matches_t1.sh` | Mac | 0 |
| `tools/edf_channels.py` | Mac | 1 |
| `tools/prepare_yael_from_nmh.sh`, `tools/ct_mri_overlay_qc.py` | Mac | 2 |
| `tools/ct_shaft_check.py`, `tools/validation_frames.py` | Mac | 2, 4, 9 |
| `tools/autoplace_contacts.py`, `tools/validate_autoplace.py` | Mac | 3 (optional) |
| `jobs/convert_edf.sbatch` (+ `convert_edf_to_rave.m`, `edf_record_gaps.py`, `check_labels.py`) | Quest | 6 |
| `jobs/preprocess.sbatch` (+ `rave_preprocess.R`) | Quest | 6 |
| `jobs/reference.sbatch` (+ `rave_reference.R`) | Quest | 7 |
| `jobs/qc_figures.sbatch` (+ `rave_qc_figures.R`) | Quest | 8 |
| `tools/rebuild_deliverables.sh`, `tools/electrode_table.R`, `tools/export_localization.py`, `tools/electrodes_to_mat.m` | Mac | 9 |
| `tools/electrode_views.sbatch` (+ `electrode_views.m`) | Quest | 9 |
| `tools/rave_3d_figure.R`, `tools/prepare_fieldtrip_verify.m`, `tools/open_fieldtrip_verify.m` | Mac / Quest | 9 (optional) |
| `jobs/viewer.sbatch`, `jobs/setup_user.R` | Quest | any |

Data per subject: imaging in `rave_data/raw_dir/<SUBJ>/rave-imaging/` (Mac and Quest), EDF and per-channel signals in `raw_dir/<SUBJ>/source_EDF/` and `rec01/` (Quest), localization in `data_dir/YAEL/<SUBJ>/rave/meta/`, preprocessed signals in `data_dir/YAEL/<SUBJ>/rave/` (Quest), figures in `data_dir/YAEL/<SUBJ>/figures/`, deliverables in `data_dir/YAEL/<SUBJ>/deliverables/`. Patient data never goes in this repo.
