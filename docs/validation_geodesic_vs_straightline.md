# Backup slide: geodesic disc vs straight-line ball (removed from the 2026-10-07 deck)

**Title:** Geodesic disc vs straight-line ball: 0.00 vs 0.09 mm error
**Figure:** `fig_geodesic_vs_straightline.png` (this folder)
**Footer:** Synthetic contacts on NM27 surfaces (n = 206, ground truth known)

## Speaker notes (as in the deck)

Synthetic contacts at known positions beside a sulcus; the straight-line ball mixes in the opposite bank.

**Straight-line sampling** averages everything within 5 mm of the contact through space. Near a sulcus, that pulls in the
opposite wall, which is a different patch of cortex.

**Geodesic sampling** averages everything within 5 mm along the surface, so it stays on the contact's own side of the fold.

**Through the air (straight line),** the dots are only a few millimetres apart, almost touching.
**Along the paper (geodesic),** an ant would have to walk all the way down one wall, around the crease and back up the
other. That's far.

## Source of the numbers

- File: `thickness_local/reference_quest/synthetic_points_validation_v2.csv` (synthetic validation run on Quest,
  `thickness_pipeline_v2`, on NM27's own FreeSurfer surfaces): 2,000 surface vertices x 8 depths = 16,000 test points.
- Slide subset: 206 points beside a sulcus (`bank_adjacent = 1`) at mid-depth (`depth_frac = 0.5`).
- Error = |method value - `true_disc`|, where `true_disc` is the 5 mm geodesic-disc mean at the true vertex.
- Not from the Bunyamin paper.

## Caveats (why the slide was cut)

1. **The 0.00 is partly by construction.** "Truth" is defined as the geodesic disc at the true vertex, so at mid-depth the
   geodesic method is graded against its own definition. The 0.00 shows the pipeline finds the right patch of cortex; the
   straight-line error (median 0.09, 95th pct 0.32, max 0.72 mm) is the meaningful number.
2. **The advantage shrinks or reverses away from the gray matter** (same 2,000 bank-adjacent vertices, by depth):

| Depth (0 = white surface, 1 = pial) | Geodesic median error (mm) | Straight-line median error (mm) |
|---|---|---|
| -1.0 (one thickness into white matter) | 0.22 | 0.17 |
| -0.5 | 0.07 | 0.11 |
| 0 to 1 (in the cortex) | 0.00-0.01 | 0.07-0.13 |
| 1.5 (outside the pial surface) | 0.21 | 0.17 |

   Deep white-matter and far contacts can be matched to the wrong patch of cortex; this motivates the 2 mm white-matter and
   4 mm distance cutoffs.

**Fairer wording if reused:** "Along-surface sampling recovers the right patch of cortex for contacts in the gray matter,
while straight-line averaging mixes in the opposite bank (median 0.09, up to 0.7 mm). Contacts deep in white matter are
excluded because both methods degrade there."
