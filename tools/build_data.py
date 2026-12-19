"""Builds VaultHunter/data from crafting_data.json + Info.md (creature tables)."""
import json, re, shutil, sys, os
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = os.path.join(root, "crafting_data.json")
out = os.path.join(root, "VaultHunter", "data")
shutil.copy(src, os.path.join(out, "crafting_data.json"))
d = json.load(open(src, encoding="utf-8"))
vault_names = {v["name"] for v in d["vaults"]}
lines = open(os.path.join(root, "Info.md"), encoding="utf-8").read().splitlines()
creatures = {}
start = None
for i, l in enumerate(lines):
    if l.startswith("Creatures and their weaknesses"):
        start = i
        break
for l in lines[start:]:
    if l.startswith("Rare creatures"):
        break
    parts = l.split("\t")
    if len(parts) == 4 and parts[0] in vault_names:
        def sp(s):
            s = s.strip()
            return [] if s in ("-", "") else [x.strip() for x in s.split(",")]
        creatures.setdefault(parts[0], []).append({"name": parts[1], "weak": sp(parts[2]), "resist": sp(parts[3])})
json.dump(creatures, open(os.path.join(out, "creatures.json"), "w", encoding="utf-8"), indent=1, ensure_ascii=False)
print(len(creatures), sum(len(v) for v in creatures.values()))
