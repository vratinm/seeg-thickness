# Teach mode: what to explain and ask at each checkpoint

The goal is a trainee who can run the next subject alone and spot a bad result. Explain the purpose before the
command, let them do the judgment parts, and ask the questions before giving the answers. Plain language: they
may have no coding background. Define a term the first time you use it (e.g. "T1: an MRI weighted so grey and
white matter have different brightness").

Pace: one checkpoint per sitting is fine. Check understanding with a question rather than "makes sense?".

## Checkpoint 1: finding data

**Explain:** every subject needs two scans. The **pre-implant T1 MRI** shows the brain's anatomy, so FreeSurfer
builds the brain surfaces from it. The **post-implant CT** shows the metal contacts but not much brain. The
pipeline puts the contacts from the CT onto the anatomy from the MRI. The EDF is the recording, and its channel
labels name the contacts.

**Trainee does:** run `find_subject_data.py` and say which route the subject takes.

**Ask:** "Why can't we localize from the MRI alone?" (no electrodes in it) · "This subject has a recon from
FreeSurfer 6.0; when does that matter?" (comparing thickness across subjects; not for localization)

## Checkpoint 2: picking scans

**Explain:** scanners save many versions of one exam (scouts, reformats, contrast/no contrast). recon-all needs
the plain 3D T1 at about 1 mm, because contrast makes vessels bright and confuses the grey-matter boundary.
Reformats (`_MPR_Sag`) are resampled copies.

**Trainee does:** read the `dicom_series.py` list and pick the T1 and CT *before* reading the suggestion, then
compare. Open `scan_preview.png` and say whether the CT has electrodes.

**Ask:** "Two MPRAGEs, one says POST. Which one, and why?" · "How can you tell from the image that a T1 had
contrast?"

## Checkpoint 3: recon-all

**Explain:** recon-all takes the T1 and produces (a) the **white surface** (boundary between white and grey
matter), (b) the **pial surface** (outer edge of grey matter), (c) **thickness** = distance between them at
each point, and (d) atlas labels (which region each point belongs to). It runs on Quest because it takes hours.
Slurm is the queue that hands jobs to computers.

**Trainee does:** submit the job, then check it themselves with `squeue` and the status log.

**Ask:** "If the pial surface is wrong in one place, what happens to the thickness there?" (wrong by the same
error) · "The job says PENDING (Priority): is something broken?" (no, it's waiting in the queue)

## Checkpoint 4: surface check (the most important judgment step)

**Explain:** what good looks like: yellow on the grey/white border, red on the outer grey edge, both following
every fold. Common failures: red in the skull or dura, yellow cutting off part of the temporal lobe, outlines
crossing. Children's and lesional brains fail more.

**Trainee does:** open Freeview themselves (give them the command) and scroll every coronal slice, front to
back. Only then show `qc_surfaces.png` and compare what each of you saw.

**Ask:** "Point to one place where you'd look twice." · "Which regions does our study care about most, and did
you check those carefully?" (for SEEG: wherever the shafts are)

## Checkpoint 5: CT to T1 registration

**Explain:** the CT and MRI were taken on different days with the head in different positions. Registration
finds the rotation and shift that lines them up (rigid: the skull doesn't change shape). The MNI step warps the
brain onto a standard template so subjects can be compared. That warp isn't rigid.

**Trainee does:** read `ct_on_t1_alignment.png`: is the cyan bone outline on the skull everywhere?

**Ask:** "If registration were 3 mm off, what would happen to every contact?" (all 3 mm off, possibly in the
wrong tissue) · "Why rigid for CT→T1 but nonlinear for T1→MNI?"

## Checkpoint 6: shafts and channels

**Explain:** each shaft (depth electrode) has 8–18 contacts. Its name comes from the implant plan, and its
contacts are numbered from the deepest (1) outward. The EDF channel number tells you which recording belongs to
which contact. Getting this mapping wrong mislabels every signal.

**Trainee does:** find the implant plan, run `edf_channels.py`, and match each shaft to a planned target.

**Ask:** "The plan shows 11 targets but the EDF has 14 shafts. What do you trust for names and counts?" (EDF +
CT; the plan is a pre-surgical intention)

## Checkpoint 7: localization in YAEL

**Explain:** YAEL shows the CT metal on the MRI. You mark each shaft's deepest and outermost contact, it fills in
the rest at the known spacing, then you check every contact sits on its bead. The CT check script compares your
contacts with the metal it detects.

**Trainee does:** place the contacts (manual Step 3), run the CT check, fix every flag and explain each fix.

**Ask:** "A shaft's spacing is 2.7–7.6 mm. What probably happened?" (a contact skipped or doubled) · "Contact
1 isn't the deepest. Why does that matter?"

## Wrap-up questions (ready to work alone?)

1. Where would you look for a new LC subject's implant diagram?
2. The recon failed after 5 hours at BA_exvivo. Do you rerun it all? (no: fix fsaverage, run `-balabels`)
3. Quest says Permission denied. What do you do? (log in again in Terminal)
4. Name two things that make a surface check fail.
