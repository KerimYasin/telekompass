"""Turkcell Paket_Adı kelime frekans analizi."""
import csv
import re
from collections import Counter
from pathlib import Path

CSV = Path(__file__).resolve().parents[1] / "tum_operatorler_tarifeler.csv" / "tum_operatorler_tarifeler.csv"

STOP = {
    "ve", "ile", "i", "in", "de", "da", "a", "e", "o", "u", "bir",
    "gb", "mb", "tb", "dk", "sms", "tl",
}

word_counter: Counter[str] = Counter()
bigram_counter: Counter[str] = Counter()
names: list[str] = []

with CSV.open(encoding="utf-8-sig", newline="") as f:
    reader = csv.DictReader(f)
    for row in reader:
        op = (row.get("Operatör") or "").strip()
        if op.lower() != "turkcell":
            continue
        name = (row.get("Paket_Adı") or "").strip()
        if not name:
            continue
        names.append(name)
        tokens = re.findall(r"[A-Za-zÇçĞğİıÖöŞşÜü0-9]+", name.lower())
        clean = [t for t in tokens if len(t) >= 2 and t not in STOP]
        word_counter.update(clean)
        for i in range(len(clean) - 1):
            bigram_counter[f"{clean[i]} {clean[i+1]}"] += 1

print(f"Turkcell tarife sayısı: {len(names)}\n")
print("=== EN SIK GEÇEN KELİMELER (Paket_Adı) ===")
for word, count in word_counter.most_common(40):
    pct = 100 * count / len(names)
    print(f"{count:4d}  ({pct:5.1f}%)  {word}")

print("\n=== EN SIK GEÇEN 2-KELİME GRUPLARI ===")
for bg, count in bigram_counter.most_common(20):
    print(f"{count:4d}  {bg}")
