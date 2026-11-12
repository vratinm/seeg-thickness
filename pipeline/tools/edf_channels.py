"""Read an EDF header (no signal data) and print what the pipeline needs:
the YAEL electrode-plan "Channels" string per shaft, the depth-channel list for conversion,
and the common-average groups (one per amplifier block, split at the REF channels).

    python3 edf_channels.py <file.edf> --shafts A=12,B=12,C=10 [--out channels.tsv]

--shafts: every implanted shaft with its number of contacts, from the clinical implant plan (grey-white chart).
Contacts numbered above that count (e.g. "A63" on a 12-contact shaft) are unused amplifier inputs and are
ignored. Without a count (--shafts A,B,C) the count is inferred as the run of contact numbers 1, 2, 3, ...
present in the EDF; inferred counts are marked and must be confirmed against the CT (ct_shaft_check.py).
Labels may look like "POL A3", "EEG A1-Ref", "A3", "pIns12" or "M Face4" (quote names with spaces: --shafts "A=12,M Face=8").
"""
import argparse, re, sys

ap = argparse.ArgumentParser()
ap.add_argument("edf"); ap.add_argument("--shafts", required=True); ap.add_argument("--out")
a = ap.parse_args()
counts, inferred = {}, set()
for item in a.shafts.split(","):
    if "=" in item: name, n = item.split("="); counts[name.strip()] = int(n)
    else: counts[item.strip()] = None; inferred.add(item.strip())

with open(a.edf, "rb") as f:
    h = f.read(256); ns = int(h[252:256]); sh = f.read(ns * 256)
labels = [sh[i * 16:(i + 1) * 16].decode("latin-1").strip() for i in range(ns)]
nsamp = [int(sh[ns * 216 + i * 8: ns * 216 + (i + 1) * 8]) for i in range(ns)]
nrec, dur = int(h[236:244]), float(h[244:252])
core = [re.sub(r"-Ref$", "", re.sub(r"^(POL|EEG)\s+", "", l)) for l in labels]
# shaft name + contact number: "A3", "pIns12", "SSface1", "M Face4" (letters, may contain spaces/apostrophes)
LABEL = r"([A-Za-z][A-Za-z' ]*?)\s*(\d+)"

def ranges(nums):
    """[1,2,3,23,24] -> '1-3,23-24' (keeps the given order)"""
    out, start, prev = [], None, None
    for n in nums:
        if start is None: start = prev = n
        elif n == prev + 1: prev = n
        else: out.append(f"{start}-{prev}" if prev > start else f"{start}"); start = prev = n
    if start is not None: out.append(f"{start}-{prev}" if prev > start else f"{start}")
    return ",".join(out)

for s_ in inferred:     # count = contiguous run 1..n of this shaft's contact numbers in the EDF
    present = {int(m.group(2)) for c in core for m in [re.fullmatch(LABEL, c)] if m and m.group(1) == s_}
    n = 0
    while n + 1 in present: n += 1
    counts[s_] = n
contact, dups = {}, []  # (shaft, k) -> EDF channel (1-based); duplicated labels
for i, c in enumerate(core, start=1):
    m = re.fullmatch(LABEL, c)
    if m and m.group(1) in counts and 1 <= int(m.group(2)) <= counts[m.group(1)]:
        key = (m.group(1), int(m.group(2)))
        if key in contact: dups.append(f"{c} is at channels {contact[key]} and {i} (the first is used; check which is real)"); continue
        contact[key] = i
refs = [i for i, c in enumerate(core, start=1) if re.fullmatch(r"REF\s*\d*", c)]
fs = {nsamp[i - 1] / dur for i in contact.values()}

print(f"{a.edf}: {ns} signals, {nrec * dur / 60:.2f} min, depth sample rate(s): {sorted(fs)} Hz")
print(f"REF channels at: {refs}\n")
problems = list(dups)
print("YAEL electrode plan (type the Channels exactly as shown, in this order):")
print(f"{'Shaft':6s} {'Contacts':>8s}  Channels")
plan_order = sorted(counts, key=lambda s: min([contact[(s, k)] for k in range(1, counts[s] + 1) if (s, k) in contact] or [10**6]))
total = 0
for s in plan_order:
    chans = [contact.get((s, k)) for k in range(1, counts[s] + 1)]
    if counts[s] == 0: problems.append(f"{s}: no {s}1 channel in the EDF"); continue
    missing = [f"{s}{k}" for k, c in zip(range(1, counts[s] + 1), chans) if c is None]
    if missing: problems.append(f"{s}: no EDF channel for {', '.join(missing)}"); continue
    flag = "" if chans == sorted(chans) else "   <- out of EDF order: YAEL re-sorts these on reload, check labels after saving"
    print(f"{s:6s} {len(chans):8d}  {ranges(chans)}{flag}{'   (count inferred from EDF labels)' if s in inferred else ''}")
    total += len(chans)
depth = sorted(contact.values())
print(f"{'total':6s} {total:8d}\n")
print(f"Depth channels for conversion/import ({len(depth)}):\n  {ranges(depth)}\n")
bounds = [0] + refs + [ns + 1]
groups = [[c for c in depth if lo < c < hi] for lo, hi in zip(bounds[:-1], bounds[1:])]
groups = [g for g in groups if g]
print("Common-average groups (amplifier blocks between REF channels):")
for g in groups:
    shafts = sorted({s for (s, k), c in contact.items() if c in g}, key=lambda s: min(contact[(s, 1)], 10**6))
    print(f"  {ranges(g):40s} shafts {', '.join(shafts)} ({len(g)} contacts)")
print(f'  for reference.sbatch: "{";".join(ranges(g) for g in groups)}"\n')
unused = [f"{i}:{c}" for i, c in enumerate(core, start=1) if i not in depth and re.fullmatch(LABEL, c) and not c.upper().startswith("REF")]
if unused: print("Not used as depth contacts (unused inputs, scalp EEG or other): " + " ".join(unused) + "\n")
if a.out:
    with open(a.out, "w") as f:
        f.write("edf_channel\tedf_label\tshaft\tcontact\n")
        for (s, k), c in sorted(contact.items(), key=lambda x: x[1]): f.write(f"{c}\t{labels[c - 1]}\t{s}\t{k}\n")
    print(f"wrote {a.out}")
if problems:
    print("PROBLEMS:\n  " + "\n  ".join(problems)); sys.exit(1)
