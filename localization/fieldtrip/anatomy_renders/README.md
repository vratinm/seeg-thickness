# NM27 MRI + CT electrode-localization sanity check

The current project is an anatomical localization pipeline: pre-implant MRI + post-implant CT → registered anatomy → sEEG contact coordinates → native/MNI visualization and anatomical labels. No task, memory contrast, frequency band, or functional analysis is assumed. Future electrophysiological data will come from a separately supplied external source.

The current saved placement contains **9 labels at 8 unique positions**. O14 and O15 overlap. These figures display that partial snapshot unchanged; successful rendering does not validate electrode localization.

## New figures rendered directly with FieldTrip

The cortex figures use full-resolution surfaces, a white background, beige cortex, black contact markers, and MATLAB Gouraud lighting. MRI figures use FieldTrip's orthogonal-slice display. The earlier Python previews remain available as supplementary QC; they are not the source of these new figures.

| Figure | What it shows | Source |
|---|---|---|
| [Opaque native/MNI cortex comparison](NM27_FieldTrip_opaque.png) | Tutorial-style surfaces; internal depth contacts are naturally hidden | `ft_plot_mesh` + `ft_plot_sens` |
| [Transparent native/MNI cortex comparison](NM27_FieldTrip_depth.png) | The same saved depth contacts visible through cortex | `ft_plot_mesh` + `ft_plot_sens` |
| [Native MRI and labeled contacts](NM27_native_electrode_render.png) | Three intersecting native MRI planes with the existing coordinates | `ft_plot_ortho` + `ft_plot_sens` |
| [Registered CT beside MRI](NM27_CT_MRI_FieldTrip.png) | Matched ACPC intersection point in the two volumes | `ft_plot_ortho` + `ft_plot_sens` |
| [MNI template and contacts](NM27_mni_electrode_render.png) | Opaque and transparent template-cortex views | `ft_plot_mesh` + `ft_plot_sens` |
| [Normalized subject MRI](NM27_MNI_MRI_FieldTrip.png) | NM27's own saved MRI in MNI space with matching exported coordinates | `ft_plot_ortho` + `ft_plot_sens` |

The MNI template cortex is reference anatomy. The normalized subject MRI is NM27's actual MRI transformed into MNI space. They are distinct outputs.

The [FieldTrip tutorial](https://www.fieldtriptoolbox.org/tutorial/intracranial/human_ecog/) also demonstrates cortical-grid projection, surface-based normalization, and functional plots. Grid-specific operations do not belong in this pure sEEG pipeline. Functional plots require a future external recording dataset and an independently specified analysis; no Steps 7–8 were added.

## Run in Quest GNOME MATLAB

To open all six saved FieldTrip figures immediately:

```matlab
run('/projects/p32942/eov6630_fs_subjects/NM27_derived/mni_export_20260930T042214Z/view_nm27_localization_figures.m');
```

To regenerate the individual MRI/CT/template figures:

New scripts were added beside Steps 1–6; those existing steps were not changed by this visualization extension.

```matlab
run('/projects/p32942/eov6630_fs_subjects/NM27_derived/scripts/step4b_native_render.m');
run('/projects/p32942/eov6630_fs_subjects/NM27_derived/scripts/step4c_ct_mri_render.m');
run('/projects/p32942/eov6630_fs_subjects/NM27_derived/scripts/step5b_mni_render.m');
run('/projects/p32942/eov6630_fs_subjects/NM27_derived/scripts/step5c_saved_mni_mri_render.m');
```

Each displays a rotatable figure and saves a PNG plus an editable MATLAB `.fig`. The CT/MRI overview uses independent grayscale windows and common ACPC bounds; these are display choices and do not change the stored volumes. Steps 4b, 4c, and 5b load current upstream results. **Step 5c explicitly loads the dated, matched MRI/electrode export below**, so a future new placement/normalization requires a new matching export before updating that script's export directory.

To open the saved opaque/transparent comparison figures without rerendering:

```matlab
run('/projects/p32942/eov6630_fs_subjects/NM27_derived/mni_export_20260930T042214Z/view_nm27_fieldtrip_style.m');
```

GNOME MATLAB is the verified rendering route. Batch MATLAB can render invisibly with an authorized working X display and software OpenGL. The initial `-nodisplay` attempt could not provide the OpenGL lighting/transparency needed for these cortex figures. All finished exports used GNOME's display; no existing MATLAB session was replaced.

## Files on Quest

New companion scripts:

```text
/projects/p32942/eov6630_fs_subjects/NM27_derived/scripts/
```

Current-input PNG/FIG pairs from Steps 4b, 4c, and 5b:

```text
/projects/p32942/eov6630_fs_subjects/NM27_derived/NM27_native_electrode_render.{png,fig}
/projects/p32942/eov6630_fs_subjects/NM27_derived/NM27_CT_MRI_FieldTrip.{png,fig}
/projects/p32942/eov6630_fs_subjects/NM27_derived/NM27_mni_electrode_render.{png,fig}
```

Dated export directory:

```text
/projects/p32942/eov6630_fs_subjects/NM27_derived/mni_export_20260930T042214Z/
```

It contains the `NM27_FieldTrip_opaque`, `NM27_FieldTrip_depth`, and `NM27_MNI_MRI_FieldTrip` PNG/FIG pairs, the comparison rendering script, viewer, and run logs. It also retains:

- `NM27_MRI_MNI.nii` / `.nii.gz` and `NM27_MRI_MNI.mat`: normalized subject MRI, 181 × 217 × 181 voxels, 1 mm resolution.
- `NM27_normalization.mat` and `intermediates/`: saved normalization parameters and referenced files; keep them together.
- `NM27_elec_MNI_export.mat`: coordinates matched to that saved normalized MRI.
- `NM27_native_surfaces_ACPC.mat`: saved native surface transform and reduced meshes used by earlier previews. The new cortical figures read the original full-resolution pial surfaces.

Exact full-resolution template files used by Step 5b:

```text
/projects/p32942/fieldtrip/template/anatomy/surface_pial_left.mat
/projects/p32942/fieldtrip/template/anatomy/surface_pial_right.mat
```

Each contains a `mesh` structure with `pos` and `tri`. NM27's native pial surfaces are `NM27/surf/lh.pial` and `rh.pial` under `/projects/p32942/eov6630_fs_subjects/`. Their surface-RAS coordinates are converted into the saved MRI's ACPC frame using the previously verified header/alignment transform.

## Pipeline placement

| Existing stage | Added visualization |
|---|---|
| MRI/CT preparation and fusion | Step 4c: view the existing registered volumes |
| Step 4: contact placement | Step 4b: labeled native MRI; native cortex comparison |
| Step 5: MNI normalization | Step 5b: template cortex; Step 5c: saved normalized subject MRI |
| Step 6: atlas labeling | Existing anatomical label table remains unchanged |

No contact projection, brain-shift correction, shaft inference, or registration rerun is part of the new rendering scripts.

## Verification and remaining QC

All six saved MATLAB figures reopened successfully. SHA-256 comparison confirmed that all 15 protected upstream result and pipeline files remained unchanged during this visualization extension.

The saved normalized-MRI export was previously checked by NIfTI readback for geometry and intensity. Its electrode coordinates agree with the original Step 5 output within 0.00005 mm. This establishes numerical consistency, not anatomical accuracy.

The earlier native CT snapshots show that stored crosshairs do not consistently coincide with visible electrode artifacts. Existing placement and/or transformation history still needs review. The new displays preserve these inputs and the O14/O15 duplicate. MRI planes can hide contacts, and nearby labels can overlap in a static 3D view; rotate the saved figure and use the per-contact CT/MRI panels for closer review.

Only approved PNG previews are copied from the new Quest exports into this local output folder. MRI, mesh, transform, coordinate, and MATLAB figure datasets from these exports stay on Quest. Local `.m` files are copies of the rendering/viewing code authored for this task.

## Supplementary per-contact previews

These earlier previews were rendered with Python from the same saved geometry:

- [Native MRI/CT example](NM27_native_MRI_CT_example.png)
- [All native axial MRI/CT contact views](NM27_native_MRI_CT_all_contacts.png)
- [Normalized subject MRI slices](NM27_MNI_subject_MRI.png)
- [All normalized-MRI contact views](NM27_MNI_all_contact_views.png)
