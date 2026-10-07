#!/usr/bin/env python3
"""In-depth captions for every figure and table in Bunyamin et al., Epilepsia 2026;67:775-790.

Numbers are typed from the paper's tables and Results text (p. 777-787). Writes
'~/Documents/Bunyamin 2026 figure captions.xlsx' with three sheets: Figures & tables, Glossary, Deck replots.
Run with any Python that has openpyxl.
"""
import os
from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill, Border, Side

OUT = os.path.expanduser("~/Documents/Bunyamin 2026 figure captions.xlsx")

COLS = [("Item", 16), ("Page", 7), ("What it shows (layout)", 46), ("How to read it", 46), ("Key numbers", 52),
        ("Takeaway", 34), ("Caveats / what to watch", 46), ("What it means for our project", 42),
        ("What to say when presenting", 40)]

ROWS = [
    ("Figure 1\nBoxplots: GMV at EZ vs non-EZ contacts", "777",
     "Left block ('GMV Differences at Patient and Contact Levels'): a 3 × 3 grid of boxplots. Rows = where the contact is "
     "(all contacts, mesial temporal contacts, neocortical contacts). Columns = patient group (whole cohort, MRI-positive, "
     "MRI-negative). Each panel compares EZ contacts (red) with non-EZ contacts (blue); every grey dot is one contact.\n"
     "Right block: MRI-positive patients only, EZ vs non-EZ contacts split into lesional contacts (inside the MRI lesion) "
     "and non-lesional contacts.",
     "y-axis = local GMV difference at the contact: the patient-vs-controls pseudo-t score read at the contact's bipolar "
     "midpoint. Positive = more gray-matter volume than controls, negative = less, 0 = same.\n"
     "Compare the red and blue boxes within one panel (line = median, box = interquartile range).\n"
     "Red asterisks above a panel = significant EZ vs non-EZ difference after FDR correction (** p < .01, *** p < .001). "
     "Tests: t-test for mesial temporal MRI-negative, Wilcoxon for the rest; exact values in their Table S4.",
     "Asterisks: all contacts, whole cohort (**) and MRI-positive (**); mesial temporal, whole cohort (**) and "
     "MRI-positive (***); neocortical, whole cohort (***) and MRI-positive (***). No MRI-negative panel is significant.\n"
     "Mesial panels: EZ box sits LOWER than non-EZ. Neocortical panels: EZ box sits HIGHER.\n"
     "Right block matches Table 3: inside the lesion OR 1.50 (1.19–1.89); outside the lesion OR 0.98 (n.s.).",
     "Where there is an MRI-visible lesion, EZ contacts differ in volume from non-EZ contacts: higher in neocortex, lower "
     "in mesial temporal structures. In MRI-negative patients there is no difference.",
     "The boxes overlap heavily: with thousands of contacts, small shifts become significant. Use the ORs and AUCs "
     "(Tables 2–3) for effect size.\n"
     "Values are smoothed (8 mm) t-scores relative to controls, not raw volume.\n"
     "The Methods text says 'Figure 1 demonstrates the methodology workflow', but the printed Figure 1 is these "
     "boxplots: likely an editorial mismatch.",
     "Our analogue: thickness at SOZ vs non-SOZ contacts, split mesial vs neocortex.\n"
     "The overlap is why we want a continuous outcome (spike rate) and within-patient models rather than pooled group "
     "boxplots.",
     "Each dot is a contact. Red are contacts the clinicians proposed to ablate, blue are the rest. With a visible "
     "lesion, ablated contacts have more volume in neocortex and less in hippocampus/amygdala. Without a lesion, no "
     "difference."),

    ("Figure 2\nExample patients A–D", "784",
     "Four rows, one patient each. Each row shows a T1 slice with the contacts, then the same slice with that patient's "
     "GMV t-map overlaid, in two planes (coronal + axial for A and C; coronal + sagittal for B and D).\n"
     "Colour bar: t-score −3 (blue, less volume than controls) to 5 (red, more volume).\n"
     "Red crosses/dots = EZ contacts; yellow = non-EZ contacts; circles mark the EZ.",
     "For each patient, look inside the circle: is the tissue under the red (EZ) contacts blue, red, or neither, "
     "compared with the surrounding brain?",
     "A: MRI-positive, right mesial temporal sclerosis. Right mesial temporal EZ contacts sit in blue (reduced GMV).\n"
     "B: MRI-positive, right parietal polymicrogyria. Right parietal (neocortical) EZ contacts sit in red (increased GMV).\n"
     "C: MRI-negative. Left mesial temporal EZ contacts, no clear GMV difference.\n"
     "D: MRI-negative. Right insular (neocortical) EZ contacts, no clear GMV difference.",
     "Single-patient illustration of the group result: with a lesion, the direction depends on region (atrophy in MTS, "
     "extra gray matter in malformations); without a lesion, nothing under the EZ.",
     "Hand-picked examples, not a representative sample.\n"
     "Whole-brain maps show red/blue patches far from any contact: single-patient VBM is noisy, and the 8 mm smoothing "
     "spreads values across neighbouring structures.\n"
     "Section 3.4 cites this figure for MRI-negative patients with histopathology: of 12 such patients, 8 had normal "
     "histology and 4 had FCD; none showed a GMV difference between EZ and non-EZ contacts.",
     "This is the kind of single-patient figure we can make with thickness (our 9-shaft NM27 figure).\n"
     "The smoothing visible here is the blurring our geodesic sampling avoids.",
     "Two lesional patients show the two directions: hippocampal sclerosis is blue (atrophy), polymicrogyria is red "
     "(extra gray matter). The two MRI-negative patients show nothing under the EZ."),

    ("Table 1\nPatient demographics", "780–781",
     "Clinical characteristics in four columns: whole cohort (50), MRI-positive (12), MRI-negative (38), and the 46 "
     "patients who had RF thermocoagulation (RF-THC).",
     "Counts with percentages, or median [IQR] / mean ± SD. Read across columns to compare MRI-positive vs MRI-negative.",
     "Female 26 (52%); median age at SEEG 33.0 [15.0] y; epilepsy duration median 18.0 [19.6] y.\n"
     "MRI-positive lesions: unilateral MTS 6, PVNH 4, polymicrogyria 1, hypothalamic hamartoma 1. No lesion: 38 (76%).\n"
     "Per patient: 14.0 ± 2.8 electrodes, 182.6 ± 38.3 contacts, 107.5 ± 23.1 in gray matter.\n"
     "RF-THC in 46 (92%), median 9.42% of contacts. Mesial temporal implantation in 36 (72%).\n"
     "EZ location: temporal 31 (62%), frontal 12 (24%), other 4 (8%), diffuse 3 (6%). RF-THC side: left 29 (58%).\n"
     "T1 voxel size 0.9 mm (68%) or 1.0 mm (32%).\n"
     "Seizure-free: 12/50 (24%) at 6 months after RF-THC; 8/18 (44%) at 12 months after resection/LITT; 20/50 (40%) "
     "after either.",
     "A mostly MRI-negative, temporal-dominant cohort with modest seizure-freedom rates. Only 12 patients carry the "
     "lesional signal that drives most results.",
     "MRI-positive group is small (12) and pathologically mixed; MTS is the only mesial lesion.\n"
     "Two T1 voxel sizes.\n"
     "The 51 controls (neurology-clinic patients with normal MRI) are described in the text, not in this table.",
     "Template for our own Table 1: MRI status, lesion type, SOZ location, electrodes and contacts per patient, "
     "gray-matter contacts, sleep EEG availability, outcome.\n"
     "Their 76% MRI-negative is why we should record MRI status for every patient.",
     "Fifty patients, three-quarters MRI-negative, most with a temporal EZ. Only 12 have a visible lesion, and that "
     "matters for every result that follows."),

    ("Table 2 (top)\nGMV vs EZ: lesion level", "782",
     "Rows: all contacts in the whole cohort, MRI-positive, MRI-negative. For each: number of patients and contacts, "
     "mixed-model p, odds ratio (OR) with 95% CI, then AUC, sensitivity, specificity.",
     "Binomial mixed-effects logistic regression: outcome = contact is EZ (yes/no), predictor = GMV difference at the "
     "contact, patient as random effect, adjusted for contact location.\n"
     "OR per one-unit increase in the GMV t-score: OR > 1 = more volume → higher odds of EZ; OR < 1 = less volume → "
     "higher odds. CI crossing 1 = no clear effect.\n"
     "p values are FDR-corrected; * = p < .05.\n"
     "AUC/sensitivity/specificity: how well the model separates EZ from non-EZ contacts (AUC 0.5 = chance, 1 = perfect).",
     "Whole cohort: 46 patients, 4,891 contacts, OR 1.21 (1.11–1.31), p < .001, AUC .77 (sens .54, spec .87).\n"
     "MRI-positive: 12, 1,196, OR 1.45 (1.28–1.64), p < .001, AUC .80 (sens .58, spec .91).\n"
     "MRI-negative: 34, 3,695, OR 1.04 (0.92–1.17), p = .621, AUC .75 (sens .53, spec .84).",
     "Higher GMV goes with EZ contacts overall, but the effect comes from MRI-positive patients.",
     "AUCs stay around .75 even where the OR is null (MRI-negative OR 1.04, AUC .75), so the AUC probably reflects the "
     "whole model, including patient effects, not GMV alone. The paper doesn't detail this; worth asking.\n"
     "Neocortical contacts are ~90% of all contacts and dominate the whole-cohort OR.",
     "Report MRI status for every patient and test it as a moderator.\n"
     "Report effect sizes with CIs, not just p values; be careful how AUC is computed.",
     "Overall, more volume means higher odds of being in the EZ, but only in patients with a visible lesion. In "
     "MRI-negative patients the odds ratio is basically 1."),

    ("Table 2 (middle)\nGMV vs EZ: by location", "782–783",
     "Same model split by location: mesial temporal contacts (hippocampus and amygdala) and neocortical contacts, each "
     "for the whole cohort, MRI-positive and MRI-negative.",
     "Same as above. Compare the direction of the OR between mesial (below 1) and neocortex (above 1).",
     "Mesial temporal: whole 32 patients / 346 contacts, OR 0.53 (0.33–0.84), p = .035, AUC .92; MRI-positive 11 / 109, "
     "OR 0.36 (0.18–0.71), p = .021, AUC .91; MRI-negative 21 / 237, OR 0.86 (0.45–1.64), p = .810, AUC .93.\n"
     "Neocortex: whole 46 / 4,545, OR 1.32 (1.21–1.44), p < .001, AUC .72; MRI-positive 12 / 1,087, OR 1.66 "
     "(1.45–1.90), p < .001, AUC .74; MRI-negative 34 / 3,458, OR 1.07 (0.94–1.21), p = .416, AUC .71.\n"
     "Non-lesional hippocampus p = .382 and amygdala p = .290 (Table S2).",
     "The direction flips: mesial EZ has LESS volume (atrophy), neocortical EZ has MORE (malformations). Again only in "
     "MRI-positive patients.",
     "Mesial analysis rests on 346 contacts, so CIs are wide.\n"
     "All mesial lesions are MTS, so 'mesial MRI-positive' is effectively 'MTS'.\n"
     "The authors attribute the neocortical increase to PVNH, polymicrogyria and hamartoma.",
     "Analyse mesial and neocortical contacts separately and expect opposite signs.\n"
     "Hippocampus and amygdala have no cortical thickness, so the mesial arm needs its own measure (subfield / nuclei "
     "volumes).",
     "Split by region, the effect goes in opposite directions: less volume at mesial EZ contacts, more at neocortical "
     "ones. Pooling them would partly cancel out."),

    ("Table 2 (bottom)\nGMV vs EZ: by seizure outcome", "782",
     "The same model in patients who did or did not become seizure-free: after RF-THC (6 months), or after RF-THC or "
     "resection/LITT (12 months).",
     "Seizure freedom works as a check that the EZ labels were right: if ablating or removing those contacts stopped the "
     "seizures, the label is more trustworthy.",
     "Seizure-free after RF-THC: whole 12 / 1,246, OR 1.17 (0.93–1.47), p = .301; MRI-negative 11 / 1,189, OR 1.10, "
     "p = .578.\n"
     "Not seizure-free after RF-THC: whole 34 / 3,645, OR 1.23 (1.12–1.35), p < .001; MRI-positive 11 / 1,139, OR 1.44 "
     "(1.27–1.63), p < .001; MRI-negative 23 / 2,506, OR 1.03, p = .783.\n"
     "Seizure-free after RF-THC or resection/LITT: whole 20 / 1,994, OR 0.99, p = .883; MRI-positive 3 / 217, OR 0.59, "
     "p = .093; MRI-negative 17 / 1,777, OR 0.98, p = .814.\n"
     "Not seizure-free after either: whole 26 / 2,897, OR 1.32 (1.20–1.44); MRI-positive 9 / 979, OR 1.49 (1.32–1.70); "
     "MRI-negative 17 / 1,918, OR 1.10, p = .208.",
     "In patients whose EZ was confirmed by seizure freedom, GMV did not track the EZ. The association lives in "
     "non-seizure-free, mostly MRI-positive patients.",
     "Seizure-free groups are small and almost all MRI-negative (only 1 MRI-positive patient was seizure-free after "
     "RF-THC), so this largely repeats the MRI-positive vs MRI-negative split. Lesion and outcome can't be separated.",
     "SOZ labels are clinical hypotheses. If outcome data exist, patients with good outcomes give a validated subset; "
     "check that it isn't confounded with MRI status.",
     "When seizure freedom confirms the EZ, volume doesn't predict it. The positive result comes from patients who "
     "weren't seizure-free, who are mostly the lesional ones."),

    ("Table 3\nLesional vs non-lesional contacts (MRI-positive)", "783",
     "MRI-positive patients only. Contacts split into lesional (inside the MRI lesion boundary) and non-lesional. "
     "Columns: EZ, top-10% spikes, top-10% fast ripples, top-10% HFO×spikes, each with OR (CI), p, AUC, sensitivity, "
     "specificity.",
     "Same mixed-effects logistic model, adjusted for contact location, FDR-corrected. Lesion boundaries were judged by "
     "one researcher with input from two epileptologists.",
     "Lesional contacts (169, 12 patients): EZ OR 1.50 (1.19–1.89), p = .005, AUC .84 (sens .73, spec .82); spikes OR "
     "0.98, fast ripples 1.07, HFO×spikes 0.95, all p = .924.\n"
     "Non-lesional contacts (1,027, 12 patients): EZ OR 0.98 (0.78–1.24), p = .924, AUC .83; spikes 0.91, fast ripples "
     "1.09, HFO×spikes 0.99, all p = .924.\n"
     "EZ contacts: 54.4% of lesional vs 10.5% of non-lesional contacts. Lesional contacts by pathology: PVNH 55.6%, "
     "polymicrogyria 24.9%, MTS 18.3%, hamartoma 1.2%.",
     "Inside a lesion, the contacts with the most volume are the most likely to be EZ. Outside the lesion, volume says "
     "nothing. No link with interictal biomarkers either way.",
     "80% of lesional contacts are PVNH or polymicrogyria, so the result may be specific to malformations.\n"
     "Small n (169 contacts).\n"
     "The identical p = .924 values come from the FDR adjustment, not identical raw results.",
     "Epileptogenicity varies within a lesion. For lesional patients, record whether each contact is inside the lesion.\n"
     "In TLE with MTS, the mesial measure will carry the lesional signal.",
     "Within a visible lesion, volume picks out the EZ well (AUC .84). Step outside the lesion and it doesn't."),

    ("Table 4\nGMV vs active irritative zone", "785",
     "Three outcomes side by side: contact is in the top 10% of that patient's contacts for (a) spike rate, (b) fast-ripple "
     "rate (250–500 Hz), (c) HFO (80–500 Hz) × spike cross-rate. Rows: all contacts, mesial temporal, neocortical, each "
     "for the whole cohort, MRI-positive and MRI-negative.",
     "Same mixed-effects logistic model, adjusted for contact location, FDR-corrected (* = p < .05).\n"
     "Rates come from automated detection (Delphos) in 20 min of NREM 3 sleep, at least 24 h after implantation and 2 h "
     "from seizures, in segments with visibly increased interictal activity; artifacts screened by hand.",
     "All contacts, whole cohort (50 patients, 5,359 contacts): spikes OR 0.99 (0.91–1.08), p = .895, AUC .61; fast "
     "ripples 0.98, p = .810, AUC .70; HFO×spikes 0.99, p = .938, AUC .63. MRI-positive and MRI-negative: all n.s.\n"
     "Mesial temporal, whole (36 / 389): spikes 0.84, p = .479; fast ripples 0.78, p = .141; HFO×spikes 0.83, p = .385.\n"
     "Mesial temporal, MRI-positive (11 / 109): spikes 0.49 (0.28–0.87), p = .055; fast ripples 0.62 (0.41–0.94), "
     "p = .081; HFO×spikes 0.51 (0.30–0.87), p = .053.\n"
     "Neocortex, MRI-positive (12 / 1,087): spikes 1.22 (1.05–1.42), p = .040*, AUC .63; fast ripples 1.27 (1.10–1.47), "
     "p = .008*, AUC .62; HFO×spikes 1.08, p = .599.\n"
     "Neocortex, whole and MRI-negative: all n.s.",
     "Volume barely tracks interictal activity: 2 of 27 tests are significant, both in MRI-positive neocortex, with poor "
     "discrimination (AUC about .62–.63).",
     "Top-10% turns a continuous rate into yes/no, and each patient's cutoff differs, so information is lost.\n"
     "Only 20 min of sleep per patient.\n"
     "In mesial MRI-positive contacts the CIs exclude 1 but the FDR-corrected p values don't reach .05: a trend toward "
     "less volume in high-spiking mesial contacts.\n"
     "The authors note the irritative zone extends into structurally normal tissue, which limits any structural measure.",
     "This is the table the project builds on. Test continuous spike rate against thickness, within patients, mesial and "
     "neocortex separately.\n"
     "Match their sleep-selection rules so results are comparable.",
     "Volume didn't track spiking: almost every odds ratio sits on 1. Our bet is that a cleaner structural measure "
     "(thickness along the surface) plus a continuous spike rate does better."),
]

GLOSSARY = [
    ("GMV", "Gray-matter volume: the amount of gray matter in each voxel after segmentation and modulation (VBM)."),
    ("VBM", "Voxel-based morphometry: voxel-by-voxel comparison of gray-matter maps after normalizing brains to a template."),
    ("CAT12 / SPM12", "MATLAB toolboxes used for segmentation, normalization and statistics."),
    ("DARTEL", "Diffeomorphic registration used to warp each brain to MNI template space."),
    ("Modulation", "Scaling gray-matter maps by the warp's local expansion/contraction so they reflect volume, not just concentration."),
    ("8 mm FWHM smoothing", "Gaussian blur with full width at half maximum of 8 mm; each voxel becomes a weighted average of its neighbourhood."),
    ("SnPM / pseudo-t map", "Non-parametric permutation test of one patient vs 51 controls, giving a voxel-wise t-like score of volume difference."),
    ("Bipolar midpoint", "Halfway point between two adjacent contacts, used because recordings were bipolar."),
    ("EZ", "Epileptogenic zone. Here: contacts proposed for RF thermocoagulation by the multidisciplinary team."),
    ("RF-THC", "Radiofrequency thermocoagulation: ablation through the SEEG contacts."),
    ("Irritative zone", "Tissue generating interictal epileptiform activity. Here: top 10% of a patient's contacts for a biomarker."),
    ("Fast ripples (FR)", "High-frequency oscillations at 250–500 Hz."),
    ("HFO × spikes", "Cross-rate of high-frequency oscillations (80–500 Hz) co-occurring with spikes."),
    ("Delphos", "Automated detector for spikes and HFOs (AnyWave software)."),
    ("NREM 3", "Deepest non-REM sleep stage, where interictal activity is most frequent."),
    ("GLMM / mixed-effects logistic regression", "Logistic regression with a random effect per patient, so contacts from the same patient aren't treated as independent."),
    ("OR", "Odds ratio per one-unit increase in GMV t-score. >1: more volume, higher odds; <1: less volume, higher odds."),
    ("AUC", "Area under the ROC curve: 0.5 = chance, 1 = perfect separation."),
    ("FDR", "False discovery rate correction for multiple comparisons."),
    ("MRI-positive / negative", "Whether an epileptogenic lesion is visible on MRI."),
    ("MTS", "Mesial temporal sclerosis (hippocampal sclerosis): neuron loss and atrophy."),
    ("PVNH", "Periventricular nodular heterotopia: nodules of misplaced gray matter along the ventricles."),
    ("PMG", "Polymicrogyria: excessive small folds of abnormal cortex."),
    ("HH", "Hypothalamic hamartoma."),
    ("FCD", "Focal cortical dysplasia (types I–III)."),
    ("LITT", "Laser interstitial thermal therapy."),
]

DECK = [
    ("fig_bunyamin_odds_ratios.png", "Tables 2 and 4",
     "Headline ORs: EZ for whole cohort, MRI-positive/negative, mesial, neocortex; top-10% spikes for whole cohort, "
     "mesial, MRI-positive neocortex. Filled = significant."),
    ("fig_bunyamin_ez_by_location.png", "Tables 2 and 3",
     "Forest plot of every EZ odds ratio by location (all / mesial / neocortex) × MRI status, plus inside vs outside the "
     "lesion. AUC column on the right. Filled = FDR p < .05."),
    ("fig_bunyamin_irritative.png", "Table 4",
     "Three small panels (spikes, fast ripples, HFO×spikes), nine groups each. Only MRI-positive neocortex spikes and fast "
     "ripples are filled (significant)."),
    ("fig_bunyamin_vs_this_project.png", "Methods §2.1–2.4",
     "Design comparison: what is measured, how it's read at a contact, contact positions, spiking measure, mesial vs "
     "neocortex, reference; with NM27 status."),
]

wb = Workbook()
ARIAL, BOLD = Font(name="Arial", size=10), Font(name="Arial", size=10, bold=True)
HEAD_FILL = PatternFill("solid", fgColor="D9E1F2")
THIN = Border(*(Side(style="thin", color="BFBFBF"),) * 4)
WRAP = Alignment(wrap_text=True, vertical="top")


def sheet(ws, headers, rows, title_note):
    ws["A1"] = title_note; ws["A1"].font = Font(name="Arial", size=11, bold=True)
    for j, (h, w) in enumerate(headers, start=1):
        c = ws.cell(row=3, column=j, value=h); c.font = BOLD; c.fill = HEAD_FILL; c.alignment = WRAP; c.border = THIN
        ws.column_dimensions[c.column_letter].width = w
    for i, row in enumerate(rows, start=4):
        for j, val in enumerate(row, start=1):
            c = ws.cell(row=i, column=j, value=val); c.font = BOLD if j == 1 else ARIAL; c.alignment = WRAP; c.border = THIN
    ws.freeze_panes = "B4"


ws = wb.active; ws.title = "Figures & tables"
sheet(ws, COLS, ROWS, "Bunyamin et al., Epilepsia 2026;67:775–790: in-depth captions for every figure and table. "
      "Numbers typed from the paper's tables and Results; OR = odds ratio per unit GMV t-score.")
sheet(wb.create_sheet("Glossary"), [("Term", 30), ("Meaning", 110)], GLOSSARY, "Terms used in the paper")
sheet(wb.create_sheet("Deck replots"), [("Deck figure", 34), ("Source in paper", 18), ("What it shows", 100)], DECK,
      "Re-plots of the paper's numbers used in the presentation (figures/ folder)")
wb.save(OUT)
print("wrote", OUT)
