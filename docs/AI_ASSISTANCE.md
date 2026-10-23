# AI assistance

Much of this code was written with AI coding assistants (Claude Code; an earlier working folder was named "Codex"),
directed and reviewed by the student. Specifically:

- Thickness pipeline, coverage scripts, figure scripts, YAEL batch scripts and the CT metal-row detection were
  AI-written and run at the student's request.
- NM27 contact placement in YAEL was done by the assistant driving YAEL's interface (Register from Crosshair,
  Interpolate with auto-refine); it has not yet been visually verified by a person.
- Validation (synthetic contacts, YAEL vs FieldTrip agreement, local vs Quest reproducibility) was also run by the
  assistant; results are recorded as sanity checks.
- The per-subject pipeline in `pipeline/` and `docs/SUBJECT_PIPELINE_MANUAL.md` (EDF channel planning, CT check,
  Quest preprocessing/reference/QC jobs, deliverables) were AI-written and run at the student's request. NM28 and NM29
  contacts were placed in YAEL by the student and checked against the CT with `ct_shaft_check.py` and the per-shaft
  validation frames; the grey/white rule was calibrated against NM28's clinical grey-white chart (83% agreement).

Before results are reported, placements should be checked by eye in YAEL and key code reviewed by a person. Follow
the lab's and university's policy on disclosing AI-assisted analysis.
