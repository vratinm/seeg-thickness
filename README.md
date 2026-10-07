# seeg-thickness

Cortical thickness at SEEG contacts, for relating structure to interictal spike rate and seizure-onset-zone status in
temporal lobe epilepsy (honors thesis, Hsieh lab). This repo holds **code and documentation only**. No patient data.

Status: pipeline built and tested on one practice patient (NM27). All NM27 results are sanity checks until shaft
names, contact numbering and channel mapping are confirmed from the implant and montage sheets.

## Pipeline

| Step | Folder | Tool | What it does |
|---|---|---|---|
| 1. Surfaces | (FreeSurfer, run on Quest) | FreeSurfer 7.3.2 `recon-all` | White and pial surfaces and the thickness map from the pre-implant T1 |
| 2. Registration + MNI | `localization/yael/` | YAEL / RAVE 1.99 (R, ANTs) | CT to T1 (rigid) and T1 to MNI152; runs unattended on the Mac or on Quest (`yael_batch.sbatch`) |
| 3. Contact localization | YAEL app (by hand) | YAEL | Mark shaft ends on CT metal, Interpolate with auto-refine, Save to subject (`electrodes.csv`) |
| 3b. Cross-checks | `localization/fieldtrip/`, `localization/ct_metal_detection/` | FieldTrip (MATLAB); Python | Independent FieldTrip localization (sanity check only); automated CT metal-row detection |
| 4. Thickness per contact | `thickness/` | MATLAB | Eligibility rules + 5 mm geodesic-disc thickness (also nearest vertex, Gaussian, parcel mean) |
| 5. Coverage tables | `coverage/` | Python (nibabel, pandas) | Per-subject and pooled contact coverage by region and tissue |
| Figures | `figures/` | Python, MATLAB | Presentation and results figures |
| 6. Spike rate | (not started) | | Needs the montage sheet and NREM recordings |

Step-by-step instructions for the YAEL pipeline are in the "YAEL pipeline (inclusive)" doc; data locations are in
`docs/DATA_LOCATIONS.md`.

## Key settings (`thickness/thk_config.m`)

- 5 mm geodesic disc on the midthickness surface; Dijkstra edge lengths divided by 1.06
- Eligible: within 4 mm of midthickness; white-matter contacts within 2 mm of the white surface;
  hippocampus/amygdala, subcortical, ventricle and medial-wall contacts excluded

## Known limitations

- Many scripts still contain absolute paths to the original Mac/Quest folders; moving them into `config/` is planned.
- NM27-specific scripts are kept as the worked example.
- See `docs/AI_ASSISTANCE.md` for how this code was written.
