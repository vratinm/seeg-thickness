# NM27: start again at electrode placement

This version prepares a new MRI/CT alignment, opens the real FieldTrip contact-placement GUI, and saves resumable native-coordinate placements. It reuses the completed FreeSurfer reconstruction. It does not require EEG signal analysis.

**Current status:** the earlier NM27 contact positions are test placements, not verified electrode locations. They are not loaded into this workflow. The existing anatomical figures demonstrate rendering, not localization accuracy.

**Software validation:** MATLAB syntax inspection, synthetic checkpoint round trips, rejection of mismatched anatomy/session/labels, duplicate-position detection, partial-placement resumption in the installed FieldTrip GUI, CT/MRI overlay API, and source-path preflight passed on Quest. These tests validate software behavior, not patient registration or contact accuracy.

## Run in Quest GNOME MATLAB

Paste this into MATLAB's Command Window, with the Quest graphical desktop open:

```matlab
run('/projects/p32942/eov6630_fs_subjects/NM27_derived/scripts/placement_workflow/start_nm27_localization.m');
```

The MATLAB files in this folder are the local source copy. The runnable Quest copy uses the existing `nm27_config.m` one directory above it. New subject data remain on Quest in:

```text
/projects/p32942/eov6630_fs_subjects/NM27_derived/placement_sessions/NM27_<timestamp>_<id>/
```

## What the workflow does

1. **MRI orientation.** Opens the existing FreeSurfer `T1.mgz`. Mark `a` = anterior commissure, `p` = posterior commissure, `z` = superior midsagittal point, and `r` = known right-hemisphere point; press `q`. Verify laterality from source-image orientation information. Inspect and accept the resulting ACPC MRI, or repeat.
2. **CT orientation.** Opens the original converted post-implant CT. Mark `n` = nasion, `l`/`r` = left/right preauricular points, and `z` = superior midline point; press `q`. Converts this initial head coordinate frame into approximate ACPC coordinates.
3. **CT–MRI registration.** Performs SPM rigid registration. Inspect the interactive CT overlay through all three planes. Accept or redo landmarks. A completed computation alone does not establish correct alignment.
4. **Contact-label review.** Choose the saved channel list, a text file with one exact label per line, or an EDF header. Confirm implanted contacts and numbering against the implant/lead sheet. The saved candidate list is only a proposal. The EDF option displays and saves the original channel index with each selected label; duplicate unnamed channels must be excluded or explicitly resolved.
5. **Actual contact placement.** In FieldTrip, navigate to each CT contact center and click its exact label. Check all three planes and MRI context. A second click/double-click can remove an assignment; follow the GUI help (`h`). Magnet snapping is an aid, not verification. No assumed contact spacing or automatic shaft numbering is imposed.
6. **Save and resume.** Changed placements are checkpointed approximately every 15 seconds, and on normal exit with `q`. Use `q` for a deliberate exit. Abrupt termination can lose work since the last successful checkpoint. Avoid the built-in scatter window on this FieldTrip installation because a cleanup error was previously observed.
7. **Review and finalize.** Confirm every contact, shaft, and label before exporting reviewed placements. Missing labels and essentially coincident positions prevent finalization. This check does not detect every localization error.

The workflow prints the session path. It offers New/Resume on later launches. You can also use:

```matlab
% Replace the placeholder with the exact printed session folder.
session_dir = '/projects/p32942/eov6630_fs_subjects/NM27_derived/placement_sessions/NM27_<timestamp>_<id>';
nm27_localization('resume', session_dir);
nm27_localization('status', session_dir);
nm27_localization('review', session_dir);
nm27_localization('export_test', session_dir); % unverified sanity-check export
nm27_localization('finalize', session_dir);
```

`status` reports placed/missing/overlapping contacts and writes a draft TSV plus unplaced-label text file in the session. `review` displays registration; it does not certify individual contacts. Resuming a finalized session archives its previous reviewed electrode exports before editing.

For a practice run with provisional EDF labels, use `export_test` instead of `finalize`. This writes compatible contact MAT files in a unique `SANITY_CHECK_UNVERIFIED_*` subfolder, with unverified status in each electrode structure and provenance record. It leaves the original session and its review status unchanged. Every downstream figure/table must preserve that status and use the source session's matching anatomy; the existing Step 5/6 scripts do not switch inputs automatically. This command also works in batch MATLAB when an explicit session directory is supplied.

## Files and recovery

Each session contains the MRI in ACPC, initial CT, registered CT, reviewed label list, session state, and versioned placement checkpoints. Checkpoints are tied to that session's ID, labels, volume dimensions and transforms. Source path, file size and modification time are checked on resume; this is not a cryptographic source-content check.

`checkpoint_latest.mat` is the current draft. Earlier versions remain in `checkpoints/`, including before contact deletion. If the latest file is missing but history exists, the workflow stops rather than silently starting empty. To recover, preserve the damaged/latest file if present, then copy a chosen history checkpoint to `checkpoint_latest.mat` **within the same session**; never copy checkpoints between anatomy sessions.

Finalization saves `NM27_elec_acpc_f.mat` and `NM27_elec_acpc_fr.mat` inside the new session. For these depth electrodes, `_fr` is a compatibility name containing the same reviewed native positions; no cortical projection/brain-shift correction has been applied.

## Continue to figures and activation

For actual EDF measurements, `run_nm27_edf_rms_check.m` reads the first 60 seconds of the four selected channels, verifies EDF+D record timing and exact label/index mapping, and cross-checks physical calibration against FieldTrip for the first second. It computes `sqrt(mean((x-mean(x)).^2))` in microvolts for each channel. No additional filtering, rereferencing, artifact rejection, or baseline comparison is applied. It saves per-channel signal envelopes and 2-second RMS traces for inspection. `view_nm27_edf_rms_check.m` overlays these measured amplitudes using the saved MNI geometry, and `open_nm27_edf_rms_check.m` opens the three saved figures. Outputs live in `EDF_MEASURED_RMS_0_60s` alongside the simulated demo. These are real signal amplitudes at unverified locations, not validated anatomical activation or task effects; high RMS can include noise/artifacts. EDF waveforms and numerical datasets stay on Quest.

`run_nm27_mni_simulated_demo.m` fits a fresh SPM12 nonlinear normalization to the four-contact practice session, applies the same warp to its contacts, and writes the normalized MRI plus a simulated-value dataset in `MNI_SIMULATED_DEMO` within the unverified export. The script deliberately refuses to overwrite that directory. `view_nm27_mni_simulated_demo.m` renders clouds on template cortex and per-contact overlays on normalized subject MRI. `open_nm27_mni_simulated_demo.m` opens both saved figures without repeating computation. The four values (-0.8, -0.25, 0.35, 0.9) are arbitrary units, not EDF measurements or percent changes. The 6 mm display radius does not represent activation extent. These files do not validate the practice placement or channel mapping.

The fixed four-contact practice export from session `NM27_20260930T121609_d2f7a314` has two launchers: `view_nm27_sanity_check.m` (MRI/CT planes) and `view_nm27_sanity_cortex.m` (opaque/transparent native cortex). Both use the explicit unverified export and save visibly marked PNG/FIG outputs in its subfolder. The cortical launcher reproduces FieldTrip's default interactive voxel flip/permutation, verifies exact anatomy and the saved pre-landmark transform, and then computes the surface-to-session transform. Comparing the aligned anatomy directly with the unreordered raw T1 is invalid even when dimensions agree.

New MRI landmarks establish a new native coordinate frame. Recompute downstream MNI coordinates, atlas mapping, and figure inputs from the new session's MRI and electrodes. Existing Step 5/6 scripts still point to the earlier derived files; running them unchanged will not process the new placements. FreeSurfer surfaces can be reused after applying the matching surface-to-session transform. Recon-all does not need to be rerun.

See [ACTIVATION_INPUTS.md](ACTIVATION_INPUTS.md) for the three requested figure types and [NM27_EDF_SANITY_CHECK.md](NM27_EDF_SANITY_CHECK.md) for the supplied recording. No anatomical activation map has been generated from unverified positions.

## Visualize placements

`view_nm27_localization.m` draws the contacts of one placement session in that session's own ACPC frame. It reads the newest contact table in the session: an exported `NM27_elec_acpc_f.mat` (finalized or `SANITY_CHECK_UNVERIFIED_*`) or `native_contacts_DRAFT.tsv`. Refresh the draft table first so it includes your latest clicks. The `status` call needs GNOME MATLAB. The viewer itself also runs headless with `matlab -batch` on a compute node.

```matlab
addpath('/projects/p32942/eov6630_fs_subjects/NM27_derived/scripts/placement_workflow');
session_dir = '/projects/p32942/eov6630_fs_subjects/NM27_derived/placement_sessions/NM27_<timestamp>_<id>';
nm27_localization('status', session_dir);   % rewrites native_contacts_DRAFT.tsv
out = view_nm27_localization(session_dir);
openfig(fullfile(out, 'NM27_contacts_3D.fig'));   % rotate in 3D
```

Optional arguments:
- `'thickness_csv'`: a `contact_thickness_UNVERIFIED.csv` from `thickness_pipeline_v2/run_thk_contacts.m`. Contacts are coloured by 5 mm geodesic-disc thickness, and excluded contacts are drawn as open circles.
- `'ct_threshold'`: default 3200 stored intensity, the working candidate-detection threshold.
- `'window_mm'`: default 25.
- `'per_page'`: default 6.
- `'visible','on'`.

Outputs go to a new `LOCALIZATION_VIEWS_<timestamp>/` folder inside the session:
- **3D figure:** pial surfaces with the contacts, plus PNGs from the left, right, top and front. Each shaft end is labelled with its contact name, so the numbering direction is visible.
- **Per-shaft slice pages:** for every contact, axial, coronal and sagittal slices through the contact, showing:
  - CT metal in orange
  - pial and white surface crossings in magenta and cyan
  - an open crosshair, so the metal under the contact stays visible
- **`contacts_shown.csv`:** the contacts that were drawn.

**How surfaces are placed.** FreeSurfer surfaces are converted from tkrRAS to scanner RAS using `mri_info`'s vox2ras matrices, then into the session frame. The session MRI grid is checked against `T1.mgz` first. Contacts from another session are refused. Nothing here verifies shaft names, numbering or positions.

## Optional independent CT contact candidates

The supplied Claude note requests a separate, from-scratch CT pass. The scripts `step4a_auto_contact_detection.m`, `nm27_detect_shafts.m`, and `run_nm27_candidate_sweep.m` implement an unreviewed threshold sweep over the existing Step 1 fused CT. They do not load the old test placements. They find bright connected components and group eligible centroids into straight rows with near-even spacing. Candidate rows get geometric IDs (`C01`, `C02`, …) and within-row order only; these do not establish clinical shaft/contact numbering.

From Quest MATLAB:

```matlab
addpath('/projects/p32942/eov6630_fs_subjects/NM27_derived/scripts/placement_workflow');
run_nm27_candidate_sweep;
```

The sweep uses stored CT thresholds 2800, 3200, 3600, 4000 and 4400. These are not declared HU. Review the saved component rejection table, row spacing/residual summaries, overall candidate figure, and orthogonal CT evidence for every row. Compare threshold results for repeatability; do not choose a threshold just because it yields a desired number of rows. If Image Processing Toolbox is unavailable, the detector stops instead of changing methods silently.

To preload selected candidate rows into the review GUI, call `review_nm27_candidates` with the `NM27_candidate_contacts.mat` path and selected geometric IDs. The tool starts from its own checkpointed draft and writes edited points to `edited_candidates_UNVERIFIED.mat`, never into the old localization exports. You still need to check completeness/count, registration, metal centers, shaft membership, labels, and numbering against the implant map before treating any placement as reviewed.

The anatomy sequence follows the MRI/CT alignment and placement sections of the [FieldTrip intracranial tutorial](https://www.fieldtriptoolbox.org/tutorial/intracranial/human_ecog/). Session management and checkpoint recovery are additions in this package.
