"""Check that each converted EDF channel's contact name equals the YAEL label for that Electrode number.
   python check_labels.py <channels.tsv> <electrodes.csv>     exit 0 = all match"""
import sys, csv
ch = {int(r["rave_channel"]): r["contact"] for r in csv.DictReader(open(sys.argv[1]), delimiter="\t")}
el = {int(r["Electrode"]): r["Label"] for r in csv.DictReader(open(sys.argv[2]))}
bad = [(e, ch.get(e), el.get(e)) for e in sorted(set(ch) | set(el)) if ch.get(e) != el.get(e)]
print(f"EDF channels converted: {len(ch)} | YAEL contacts: {len(el)} | mismatches: {len(bad)}")
for e, c, l in bad[:30]: print(f"  channel {e}: EDF '{c}' vs YAEL '{l}'")
sys.exit(1 if bad else 0)
