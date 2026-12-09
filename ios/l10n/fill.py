"""Put translations into a String Catalog.

    python3 l10n/fill.py Etymon/Localizable.xcstrings l10n/it.json l10n/es.json …

Each JSON file is named after its language and maps an English key (as the catalog has it)
to its translation: a string, or {"one": …, "other": …} for a count (the first %lld/%d in
the key). Keys the catalog doesn't have are reported and skipped; a translation whose
format specifiers don't match the key's is refused. Prints what is still untranslated.
"""
import json, re, sys
from pathlib import Path

SPEC = re.compile(r"%(?:\d+\$)?(?:lld|ld|d|@|f|\.\d+f|%)")


def specs(s):
    return sorted(m for m in SPEC.findall(re.sub(r"%(\d+)\$", "%", s)) if m != "%%")


def unit(v):
    return {"stringUnit": {"state": "translated", "value": v}}


def main():
    catalog_path, *files = sys.argv[1:]
    catalog = json.loads(Path(catalog_path).read_text())
    strings = catalog["strings"]
    bad = 0
    for f in files:
        lang = Path(f).stem
        for key, value in json.loads(Path(f).read_text()).items():
            if key not in strings:
                continue
            entry = strings[key]
            if entry.get("shouldTranslate") is False:
                continue
            forms = value if isinstance(value, dict) else {"other": value}
            if any(specs(v) != specs(key) for v in forms.values()
                   if not (isinstance(value, dict) and specs(v) == [s for s in specs(key) if s not in ("%lld", "%d")])):
                print(f"{lang}: specifiers differ: {key!r} -> {value!r}")
                bad += 1
                continue
            loc = entry.setdefault("localizations", {})
            if isinstance(value, dict):
                loc[lang] = {"variations": {"plural": {k: unit(v) for k, v in value.items()}}}
            else:
                loc[lang] = unit(value)
    Path(catalog_path).write_text(json.dumps(catalog, ensure_ascii=False, indent=2,
                                             separators=(",", " : ")) + "\n")
    langs = [Path(f).stem for f in files]
    for lang in langs:
        missing = [k for k, e in strings.items() if e.get("shouldTranslate") is not False
                   and k.strip() and lang not in e.get("localizations", {})]
        print(f"{lang}: {len(missing)} untranslated" + (": " + repr(missing[:10]) if missing else ""))
    sys.exit(1 if bad else 0)


main()
