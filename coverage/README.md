# Electrode coverage for the cortical thickness project

These scripts answer, for each patient, which electrode contacts sit in or near cortex where a FreeSurfer thickness value can be read, and in which regions. They are a prerequisite for the thickness vs spike-rate and SOZ analysis. `soz` and `spike_rate` are left empty for clinicians to fill in.

- `per_subject_coverage.py`: one subject. Writes `{subject}_contacts.csv` and `{subject}_coverage_summary.csv`.
- `pool_coverage.py`: many subjects. Builds a patients × regions table and selects patients by ROI coverage.

Both scripts only read their inputs and write to the output folder you give them.

## Requirements

Python 3 with `numpy`, `pandas`, `scipy` and `nibabel`. On this Mac, RAVE's Python already has them all:

```bash
PY=/Users/vratinmankidy/Library/r-rpymat/miniconda/envs/rpymat-conda-env/bin/python
```

You also need `FreeSurferColorLUT.txt`, from `$FREESURFER_HOME` or passed with `--lut`.

## Inputs

1. **The FreeSurfer subject folder.** The script reads:
   - `mri/aparc+aseg.mgz`
   - `surf/{lh,rh}.{white,pial,thickness}`
   - `label/{lh,rh}.aparc.annot`

   These must be real files. Some Quest subject folders contain links into other people's folders, and those need copying with `rsync -L`.
2. **An electrode CSV** with columns `contact,x,y,z`, optionally plus `electrode` and `electrode_type`. If `electrode` is missing, it's taken from the contact name (`POL J10` → `J`).
3. **`--coord-space`**, which says what `x,y,z` are. It is **required, with no default**, because a wrong space silently mislabels every contact:
   - `tkr`: FreeSurfer surface coordinates (tkrRAS). YAEL's electrode table gives these as `Coord_x/y/z`.
   - `scanner`: scanner RAS of the T1. YAEL's `T1R/T1A/T1S` columns, and FieldTrip contacts converted with the session's `transformorig/transform`.

   MNI coordinates are **not** accepted: thickness has to be read in the patient's own space.

## Usage

```bash
# One subject (NM27, FieldTrip contacts in scanner RAS)
FREESURFER_HOME=/Applications/freesurfer/8.2.0 $PY per_subject_coverage.py \
  --subject NM27 \
  --subjects-dir ~/rave_data/raw_dir/NM27/rave-imaging --subject-folder fs \
  --electrodes inputs/NM27_contacts_scannerRAS_UNVERIFIED.csv \
  --coord-space scanner --outdir outputs

# Pool all subjects: left temporal neocortex, at least 2 eligible contacts in each ROI
$PY pool_coverage.py --summary-dir outputs \
  --rois superiortemporal middletemporal inferiortemporal \
  --min-eligible 2 --hemi lh --clinical-csv clinical.csv --out outputs/pooled
```

## How each contact is processed

1. **Volume label.** Coordinates are converted to the nearest voxel of `aparc+aseg.mgz`, using `get_vox2ras_tkr()` for tkRAS or `get_vox2ras()` for scanner RAS. The integer label is then named from the colour lookup table.
2. **Tissue class.** The label is grouped using the table below.
3. **Nearest cortex.**
   - The midthickness surface is the average of the white and pial vertex positions, halfway through the cortex.
   - The script finds the nearest midthickness vertex in either hemisphere (scipy `cKDTree`).
   - It records that vertex's hemisphere, index, distance, Desikan-Killiany label and FreeSurfer thickness.
4. **Thickness eligibility.** A contact is eligible if it's in cortex, **or** within `--max-dist-mm` (default 3 mm) of midthickness. There are three exceptions:
   - Hippocampus and amygdala contacts are never eligible. They're subcortical volumes with no surface thickness. They're still recorded, as `subcortical`.
   - A nearest vertex on the medial wall (`unknown` or `corpuscallosum`, thickness 0) can't supply a thickness, so the contact is not eligible and `thickness_mm` is empty. This guard was added to the original spec.
5. **Hemisphere.** Taken from the volume label (`ctx-lh-*`, `Left-*`, …), or from the nearest surface vertex if the label has none.
6. **Coverage summary.** One row per region × hemisphere. The region is the surface label for eligible contacts and the volume label otherwise.

## Tissue-class mapping

Edit `TISSUE_CLASSES` at the top of `per_subject_coverage.py` to change it.

| Class | aparc+aseg codes |
|---|---|
| `cortex` | 1000–2999 (`ctx-lh-*`, `ctx-rh-*`); 3, 42 (Left/Right-Cerebral-Cortex) |
| `white_matter` | 2, 41 (cerebral WM); 77 (WM hypointensities); 5001, 5002 (unsegmented WM) |
| `subcortical` | 17/53 hippocampus\*, 18/54 amygdala\*; 10/49 thalamus; 11/50 caudate; 12/51 putamen; 13/52 pallidum; 26/58 accumbens; 28/60 ventral DC; 16 brainstem; 7, 8, 46, 47 cerebellum; 31/63 choroid plexus; 85 optic chiasm |
| `outside_csf` | 0 (unlabelled / outside the brain); 4, 5, 43, 44 (lateral ventricles); 14, 15 (3rd and 4th ventricles); 24 (CSF); 30, 62 (vessels); 72 (5th ventricle) |
| `other` | anything not listed |

\* Never thickness-eligible (`NO_THICKNESS_CODES`).

## Validation printed for every subject

- Contact counts by tissue class.
- **The run stops if more than 10% of contacts are outside the brain (label 0)**, because that usually means the wrong coordinate space.
- 10 example contacts with labels, distances and thickness, to spot-check against the localization tool's own labels.
- Contacts more than 10 mm from cortex.
- The coverage summary table.

## Which contacts are primary

**YAEL is the primary localization**: `inputs/NM27_contacts_YAEL_tkrRAS_UNVERIFIED.csv`, run with `--coord-space tkr` into `outputs_yael/`. The FieldTrip contacts (`inputs/NM27_contacts_scannerRAS_UNVERIFIED.csv` into `outputs/`) are a sanity check only, used to measure agreement.

## NM27 status

The input is 46 contacts (shafts J, A, S, L) from the FieldTrip placement on 2026-09-30. See `inputs/NM27_contacts_scannerRAS_UNVERIFIED.README.txt` for provenance. Shaft names and numbering are unverified until the implant sheet arrives.
