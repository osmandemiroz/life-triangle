#!/usr/bin/env python3
"""Validate SafeZone AR's App Store name / subtitle / keyword fields, per locale.

Run from the repo root:  python3 -I fastlane/aso/validate_keywords.py

Checks (vibe-aso phase 2, step 4 — "the automated review IS the review"):
  * hard limits: name 30, subtitle 30, keywords 100 characters. App Store
    Connect counts characters here, not UTF-8 bytes (verified on the
    developer's live tr / ja / ko listings), so bytes are reported only.
  * fill: warns when a field uses less than 90 % of its limit.
  * keyword-field hygiene: no space after commas, no empty entries, every
    entry at least 2 characters, no duplicate entries.
  * no waste: a keyword-field word that already appears in the same locale's
    name or subtitle (Apple combines words across the three fields).
  * storefront overlap: a word repeated across two localizations that the
    SAME storefront indexes (e.g. en-AU + en-GB in New Zealand).
  * banned terms: other apps' / agencies' names, "free", Apple product
    names in name or subtitle (guidelines 2.3.7 and 5.2.5).
Exit code 1 when any hard error is found.
"""
import pathlib
import re
import sys
import unicodedata

ROOT = pathlib.Path(__file__).resolve().parents[1] / "metadata"
LIMITS = {"name": 30, "subtitle": 30, "keywords": 100}

# Which localizations each storefront indexes (Apple, "App Store localizations",
# checked 2026-11-12), restricted to the storefronts this campaign targets.
STOREFRONTS = {
    "United States": ["en-US", "es-MX", "zh-Hant", "ko", "ar-SA", "fr-FR", "pt-BR"],
    "Japan": ["ja", "en-US"],
    "Türkiye": ["en-GB", "tr"],
    "Mexico / Chile / Peru / Ecuador / Colombia / Central America": ["es-MX", "en-GB"],
    "Italy": ["it", "en-GB"],
    "Greece": ["en-GB", "el"],
    "Indonesia": ["en-GB", "id"],
    "Taiwan / Hong Kong": ["zh-Hant", "en-GB"],
    "New Zealand / Australia": ["en-AU", "en-GB"],
    # Canada: no en-CA / fr-CA localization, so the primary en-US listing is served.
    "Canada": ["en-US"],
    "Romania": ["en-GB", "ro"],
    "Croatia": ["en-GB", "hr"],
    "Korea": ["ko", "en-GB"],
    "Thailand": ["en-GB", "th"],
    "Israel": ["en-GB", "he"],
    "Morocco / Algeria / Tunisia": ["en-GB", "ar-SA", "fr-FR"],
    "France / Belgium / Luxembourg / Senegal / Côte d'Ivoire": ["fr-FR", "en-GB"],
    "Switzerland": ["en-GB", "fr-FR", "it"],
    "Brazil": ["pt-BR", "en-GB"],
    "United Kingdom / Nepal / Philippines / India / Pakistan / Albania": ["en-GB"],
}
# Listings built for other storefronts that the US also happens to index. Their
# cognates with es-MX and en-US (terremoto, simulador, scan…) can't be avoided
# without hurting Brazil and France, so their overlap in the US is accepted.
SECONDARY = {"United States": {"fr-FR", "pt-BR"}}

BANNED_ANYWHERE = {
    "free", "afad", "fema", "usgs", "shakeout", "myshake", "kandilli", "bmkg",
    "geonet", "quakefeed", "nerv", "skyalert", "redcross",
}
BANNED_TITLE = {"iphone", "ipad", "apple", "app"}
# Words deliberately present in two localizations of one storefront. Apple does
# not reliably combine words ACROSS localizations, so a local phrase such as
# "kit de emergencia" or "scanner 3d" needs its token inside that same listing;
# en-AU keeps en-GB's name because it is the name New Zealand users see.
ALLOWED_SHARED = {"3d", "kit", "scanner", "scan", "simulator", "earthquake", "safety"}
# Connectors that may repeat harmlessly (they carry no search weight).
STOP = {"&", "and", "ve", "y", "e", "et", "di", "de", "la", "le", "el", "a", "i",
        "da", "dan", "ve", "και", "и", "-", ":", "·", "|", "+", "for", "for", "the",
        "on", "of", "per", "para", "pentru", "za", "na", "ile", "untuk", "con", "s", "u"}


def words(text):
    text = unicodedata.normalize("NFC", text).lower()
    return [w for w in re.split(r"[\s,:&·|/+\-–—]+", text) if w and w not in STOP]


def is_spaceless_script(text):
    return any(unicodedata.name(c, "").startswith(("CJK", "HIRAGANA", "KATAKANA", "THAI", "HANGUL"))
               for c in text)


LONG_LIMITS = {"description": 4000, "promotional_text": 170}
# Strings that must survive translation byte-identical (vibe-aso "verbatim atoms").
ATOMS = ["SafeZone AR", "SafeZone Pro", "iPhone", "iPad", "LiDAR", "Siri", "VoiceOver",
         "PDF", "3D", "20", "12"]
# "Free" and prices in the description of an app with a paid unlock are a
# rejection class; the source avoids them on purpose.
FREE_WORDS = re.compile(
    r"\bfree\b|ücretsiz|bedava|\bgratis\b|grátis|gratuit|gratuito|無料|免費|免费|무료|ฟรี|חינם|مجان|"
    r"besplatn|δωρεάν|\$|€|£|¥|₺|\bUSD\b|\bTRY\b", re.I)


def check_long_fields(locales, errors, warnings):
    src = (ROOT / "en-US" / "description.txt")
    if not src.exists():
        return
    source = unicodedata.normalize("NFC", src.read_text(encoding="utf-8"))
    atoms = [a for a in ATOMS if a in source]
    bullets = sum(1 for line in source.splitlines() if line.startswith("•"))
    for loc in locales:
        for field, limit in LONG_LIMITS.items():
            p = ROOT / loc / f"{field}.txt"
            if not p.exists():
                errors.append(f"{loc}: missing {field}.txt")
                continue
            text = unicodedata.normalize("NFC", p.read_text(encoding="utf-8")).strip()
            n = len(text)
            if n > limit:
                errors.append(f"{loc}: {field} is {n} chars (limit {limit})")
            if FREE_WORDS.search(text):
                errors.append(f"{loc}: {field} contains a 'free' word or a price: "
                              f"{FREE_WORDS.search(text).group(0)!r}")
            if field == "description":
                missing = [a for a in atoms if a not in text]
                if missing:
                    errors.append(f"{loc}: description lost verbatim atoms {missing}")
                b = sum(1 for line in text.splitlines() if line.startswith("•"))
                if b != bullets:
                    warnings.append(f"{loc}: description has {b} bullets, source has {bullets}")
                if loc != "en-US" and not loc.startswith("en-") and text[:200] == source[:200]:
                    errors.append(f"{loc}: description is still the English source")


def load():
    data = {}
    for d in sorted(p for p in ROOT.iterdir() if p.is_dir()):
        fields = {}
        for f in LIMITS:
            p = d / f"{f}.txt"
            if p.exists():
                fields[f] = p.read_text(encoding="utf-8").strip()
        if fields:
            data[d.name] = fields
    return data


def main():
    data = load()
    errors, warnings = [], []
    print(f"{'locale':8} {'name':>8} {'subtitle':>9} {'keywords':>9} {'kw bytes':>9}")
    for loc, f in data.items():
        row = []
        for field, limit in LIMITS.items():
            val = f.get(field)
            if val is None:
                errors.append(f"{loc}: missing {field}.txt")
                row.append("  —")
                continue
            n = len(unicodedata.normalize("NFC", val))
            row.append(f"{n}/{limit}")
            if n > limit:
                errors.append(f"{loc}: {field} is {n} chars (limit {limit})")
            elif n < 0.9 * limit:
                warnings.append(f"{loc}: {field} uses only {n}/{limit}")
        kb = len(f.get("keywords", "").encode("utf-8"))
        print(f"{loc:8} {row[0]:>8} {row[1]:>9} {row[2]:>9} {kb:>9}")

        kw = f.get("keywords", "")
        entries = kw.split(",")
        if ", " in kw or kw.startswith(" ") or kw.endswith(","):
            errors.append(f"{loc}: keyword field has spaces after commas or a trailing comma")
        if any(len(e.strip()) < 2 for e in entries):
            errors.append(f"{loc}: empty or 1-char keyword entry")
        lowered = [e.strip().lower() for e in entries]
        dups = {e for e in lowered if lowered.count(e) > 1}
        if dups:
            errors.append(f"{loc}: duplicate keyword entries {sorted(dups)}")

        title = f.get("name", "") + " " + f.get("subtitle", "")
        title_words = set(words(title))
        for e in lowered:
            if is_spaceless_script(e):
                if e and e in title.lower():
                    errors.append(f"{loc}: keyword '{e}' already in name/subtitle")
            else:
                for w in words(e):
                    if w in title_words:
                        warnings.append(f"{loc}: keyword word '{w}' (in '{e}') already in name/subtitle")
        kw_words = [w for e in lowered for w in words(e)]
        rep = {w for w in kw_words if kw_words.count(w) > 1 and not is_spaceless_script(w)}
        if rep:
            warnings.append(f"{loc}: words repeated inside the keyword field {sorted(rep)}")

        all_words = set(words(title + " " + kw))
        for b in BANNED_ANYWHERE & all_words:
            errors.append(f"{loc}: banned term '{b}'")
        for b in BANNED_TITLE & title_words:
            errors.append(f"{loc}: '{b}' not allowed in name/subtitle")

    check_long_fields(sorted(data), errors, warnings)

    for store, locs in STOREFRONTS.items():
        present = [l for l in locs if l in data]
        for i, a in enumerate(present):
            for b in present[i + 1:]:
                if {a, b} & SECONDARY.get(store, set()):
                    continue
                wa = set(words(" ".join(data[a].values())))
                wb = set(words(" ".join(data[b].values())))
                shared = sorted((wa & wb) - {"safezone", "ar"} - ALLOWED_SHARED)
                if shared:
                    warnings.append(f"{store}: {a} and {b} both spend chars on {shared}")

    missing_sf = sorted({l for locs in STOREFRONTS.values() for l in locs} - set(data))
    if missing_sf:
        warnings.append(f"storefront locales with no metadata yet: {missing_sf}")

    print()
    for w in warnings:
        print("WARN ", w)
    for e in errors:
        print("ERROR", e)
    print(f"\n{len(data)} locales, {len(errors)} errors, {len(warnings)} warnings")
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()
