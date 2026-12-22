#!/usr/bin/env python3
"""Keeps the Android string resources in step with the iOS string catalogs.

The Kotlin code asks for text by its iOS catalog key:

    tr("Contacts: %lld · Meeting points: %lld", contacts, places)

Running this script turns each such call into a resource lookup, `tr(R.string.contacts_meeting…, …)`,
and writes `res/values*/strings.xml` in every language the iOS app supports. Text that only exists
on Android, or reads differently there, lives in `android_strings.json` as {key: {language: text}}.

    python3 android/strings/sync.py          # rewrite sources and resources
    python3 android/strings/sync.py --check  # report problems only
"""
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ANDROID = HERE.parent
IOS = ANDROID.parent
SOURCES = ANDROID / "app/src/main/kotlin"
RES = ANDROID / "app/src/main/res"
CATALOGS = [
    IOS / "life-triangle/Resources/Localizable.xcstrings",
    IOS / "SafeZoneWidgets/Localizable.xcstrings",
    IOS / "life-triangle/Resources/InfoPlist.xcstrings",
    IOS / "life-triangle/Resources/AppShortcuts.xcstrings",
]
IDS = HERE / "ids.json"
OVERRIDES = [HERE / "android_strings.json"]

LANGUAGES = {
    "en": "values", "tr": "values-tr", "es": "values-es", "fr": "values-fr", "pt-BR": "values-pt-rBR",
    "it": "values-it", "ja": "values-ja", "ko": "values-ko", "zh-Hant": "values-b+zh+Hant",
    "id": "values-in", "el": "values-el", "ro": "values-ro", "hr": "values-hr", "th": "values-th",
    "ar": "values-ar", "he": "values-iw",
}
KEYWORDS = set("as break class continue default do else false final for fun if in int interface is new null object package public return static super switch this throw true try typealias typeof val var void when while".split())
SPEC = re.compile(r"%(?:(\d+)\$)?(lld|@)")
CALL = re.compile(r'\b(tr|trn)\(\s*"((?:[^"\\]|\\.)*)"')
REFERENCE = re.compile(r"\bR\.(?:string|plurals)\.(\w+)")
# Resources that XML files or the system refer to, whatever the Kotlin code uses.
XML_KEYS = json.loads((HERE / "xml_keys.json").read_text()) if (HERE / "xml_keys.json").exists() else {}


def load_catalogs():
    catalog = {}
    for path in reversed(CATALOGS):
        for key, entry in json.loads(path.read_text())["strings"].items():
            texts = {}
            for language, localization in entry.get("localizations", {}).items():
                plural = localization.get("variations", {}).get("plural")
                if plural:
                    texts[language] = {quantity: unit["stringUnit"]["value"] for quantity, unit in plural.items()}
                elif "stringUnit" in localization:
                    texts[language] = localization["stringUnit"]["value"]
            texts.setdefault("en", key)
            catalog[key] = texts
    for path in OVERRIDES:
        for key, texts in json.loads(path.read_text()).items():
            catalog[key] = {"en": key, **texts}
    return catalog


def unescape(literal):
    return re.sub(r"\\(u[0-9a-fA-F]{4}|.)", lambda m: {"n": "\n", "t": "\t"}.get(m[1], chr(int(m[1][1:], 16)) if len(m[1]) == 5 else m[1]), literal)


def slug(key, taken):
    words = re.findall(r"[a-z0-9]+", SPEC.sub(" ", key).replace("'", "").replace("’", "").lower())
    base = "_".join(words)[:48].rstrip("_") or "text"
    if base[0].isdigit() or base in KEYWORDS:
        base = "t_" + base
    name, n = base, 2
    while name in taken:
        name, n = f"{base}_{n}", n + 1
    return name


def android_text(text, has_arguments):
    if has_arguments:
        position = 0
        parts, last = [], 0
        for match in re.finditer(r"%%|%(?:(\d+)\$)?(lld|@)|%", text):
            parts.append(text[last:match.start()])
            last = match.end()
            if match[2]:
                position += 1
                parts.append(f"%{match[1] or position}${'d' if match[2] == 'lld' else 's'}")
            else:
                parts.append("%%")
        text = "".join(parts) + text[last:]
    text = text.replace("\\", "\\\\").replace("&", "&amp;").replace("<", "&lt;").replace("'", "\\'").replace('"', '\\"').replace("\n", "\\n")
    if text[:1] in "@?":
        text = "\\" + text
    return f'"{text}"' if text != text.strip() or "  " in text else text


def main():
    check = "--check" in sys.argv
    catalog = load_catalogs()
    ids = json.loads(IDS.read_text()) if IDS.exists() else {}
    for key, name in XML_KEYS.items():
        ids[key] = name
    names = {name: key for key, name in ids.items()}
    problems, used = [], set(XML_KEYS)

    def is_plural(key):
        return any(isinstance(text, dict) for text in catalog[key].values())

    for path in sorted(SOURCES.rglob("*.kt")):
        source = path.read_text()

        def replace(match):
            key = unescape(match[2])
            if key not in catalog:
                problems.append(f"{path.relative_to(SOURCES)}: not in any catalog: {key!r}")
                return match[0]
            if key not in ids:
                ids[key] = slug(key, names)
                names[ids[key]] = key
            return f"trn(R.plurals.{ids[key]}" if is_plural(key) else f"tr(R.string.{ids[key]}"

        rewritten = CALL.sub(replace, source)
        if rewritten != source and not check:
            for needed in ("com.safezonear.trn" if "trn(R." in rewritten else None, "com.safezonear.tr" if re.search(r"\btr\(R\.", rewritten) else None, "com.safezonear.R"):
                package = re.search(r"^package (\S+)", rewritten, re.M)[1]
                if needed and package != "com.safezonear" and not re.search(rf"^import {re.escape(needed)}$", rewritten, re.M):
                    rewritten = re.sub(r"^(package .+\n)(\n?)", rf"\1\nimport {needed}\n", rewritten, count=1, flags=re.M)
            path.write_text(rewritten)
        for name in REFERENCE.findall(rewritten):
            if name in names:
                used.add(names[name])
            else:
                problems.append(f"{path.relative_to(SOURCES)}: unknown resource {name}")

    for key in used:
        if key not in catalog:
            problems.append(f"no longer in any catalog: {key!r}")
        else:
            missing = [language for language in LANGUAGES if language not in catalog[key]]
            if missing:
                problems.append(f"missing {', '.join(missing)}: {key!r}")
            count = len(SPEC.findall(key))
            for language, text in catalog[key].items():
                for variant in (text.values() if isinstance(text, dict) else [text]):
                    if language in LANGUAGES and len(SPEC.findall(variant)) > count:
                        problems.append(f"{language} has extra arguments: {key!r}")

    if not check:
        IDS.write_text(json.dumps({key: ids[key] for key in sorted(used)}, ensure_ascii=False, indent=1) + "\n")
        for language, folder in LANGUAGES.items():
            lines = ['<?xml version="1.0" encoding="utf-8"?>', "<!-- Generated by android/strings/sync.py. Do not edit. -->", "<resources>"]
            for key in sorted(used & catalog.keys(), key=lambda k: ids[k]):
                text = catalog[key].get(language)
                if text is None:
                    continue
                arguments = bool(SPEC.search(key))
                if is_plural(key):
                    variants = text if isinstance(text, dict) else {"other": text}
                    lines.append(f'    <plurals name="{ids[key]}">')
                    lines += [f'        <item quantity="{q}">{android_text(v, arguments)}</item>' for q, v in variants.items()]
                    lines.append("    </plurals>")
                else:
                    raw = '' if arguments or "%" not in text else ' formatted="false"'
                    lines.append(f'    <string name="{ids[key]}"{raw}>{android_text(text, arguments)}</string>')
            lines.append("</resources>")
            (RES / folder).mkdir(parents=True, exist_ok=True)
            (RES / folder / "strings.xml").write_text("\n".join(lines) + "\n")

    print(f"{len(used)} strings in {len(LANGUAGES)} languages")
    for problem in sorted(set(problems)):
        print("  !", problem)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
