"""Check an EDF+/EDF+D file for gaps between data records (reads only the header and the annotation signal).
   python edf_record_gaps.py <file.edf>     exit 0 = contiguous, 1 = gaps found"""
import sys, re, struct
f = open(sys.argv[1], "rb"); h = f.read(256)
nrec, dur, ns = int(h[236:244]), float(h[244:252]), int(h[252:256])
sh = f.read(ns * 256)
field = lambda off, w: [sh[ns * off + i * w: ns * off + (i + 1) * w].decode("latin-1").strip() for i in range(ns)]
labels, nsamp = field(0, 16), [int(x) for x in field(216, 8)]
print(f"{h[192:236].decode('latin-1').strip() or 'EDF'} | {ns} signals | {nrec} records x {dur} s = {nrec * dur / 60:.2f} min")
ann = [i for i, l in enumerate(labels) if l == "EDF Annotations"]
if not ann: print("no annotation signal: plain EDF, records are contiguous by definition"); sys.exit(0)
a = ann[0]; recbytes = 2 * sum(nsamp); off = 2 * sum(nsamp[:a]); hdrbytes = 256 + ns * 256
onsets = []
for r in range(nrec):
    f.seek(hdrbytes + r * recbytes + off); tal = f.read(2 * nsamp[a])
    onsets.append(float(re.match(rb"([+-]\d+(?:\.\d+)?)\x14\x14", tal).group(1)))
gaps = [(i, onsets[i] - onsets[i - 1] - dur) for i in range(1, nrec) if abs(onsets[i] - onsets[i - 1] - dur) > 1e-3]
print(f"first onset {onsets[0]} s, last {onsets[-1]} s; gaps between records: {len(gaps)}")
for i, g in gaps[:20]: print(f"  before record {i}: {g:+.3f} s")
sys.exit(1 if gaps else 0)
