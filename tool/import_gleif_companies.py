"""Build the offline JobTrail directory from GLEIF's public CC0 reference data."""
import argparse
from collections import Counter
import datetime
import json
from pathlib import Path
import re
import time
import unicodedata
from urllib.parse import urlencode
from urllib.request import Request, urlopen

SOURCE = "https://api.gleif.org/api/v1/lei-records"
TERMS = "https://www.gleif.org/en/meta/lei-data-terms-of-use"
FORMS = "https://www.gleif.org/en/lei-data/code-lists/iso-20275-entity-legal-forms-code-list"
# Verified corporate forms from the GLEIF Entity Legal Forms Code List v1.6.
# Prefer Indonesian records, then regional coverage. Exclude branches, funds,
# natural persons, trusts, foundations and other noncompany categories.
COVERAGE = {
    "ID": (950, {"2ZB3", "AEZW", "BUSK", "F77L", "JAJS", "UD1V"}),
    "SG": (610, {"BAMJ", "IWZF", "QGSA", "R997", "VVOX", "Y8W9", "LWXI"}),
    "MY": (450, {"7OYN", "FRUF", "XEOV", "ZWYK"}),
    "TH": (175, {"K09K", "O0OZ"}),
    "PH": (175, {"KJOW", "SPX9", "WHGH"}),
    "AU": (185, {"PQHL", "Q82Q", "R4KK", "TXVC"}),
}
PAGE_SIZE = 200


def clean(text):
    return " ".join(text.split())


def legal_key(name):
    return "".join(character for character in unicodedata.normalize("NFKC", name).casefold()
                   if character.isalnum())


def valid_lei(value):
    return re.fullmatch(r"[A-Z0-9]{18}[0-9]{2}", value) and int(
        "".join(character if character.isdigit() else str(ord(character) - 55) for character in value)
    ) % 97 == 1


def fetch(country, page):
    query = urlencode({"filter[entity.legalAddress.country]": country, "filter[entity.status]": "ACTIVE",
                       "filter[registration.status]": "ISSUED", "filter[entity.category]": "GENERAL",
                       "page[number]": page, "page[size]": PAGE_SIZE, "sort": "lei"})
    request = Request(f"{SOURCE}?{query}", headers={"User-Agent": "JobTrail/2 directory snapshot builder"})
    for attempt in range(3):
        try:
            with urlopen(request, timeout=20) as response:
                return json.load(response)
        except OSError:
            if attempt == 2:
                raise
            time.sleep(1 + attempt)


def build():
    companies = {}
    register_keys = set()
    name_keys = set()
    publications = set()
    for country, (limit, forms) in COVERAGE.items():
        added = 0
        for page in range(1, 16):
            batch = fetch(country, page)
            publications.add(batch["meta"]["goldenCopy"]["publishDate"])
            for record in batch["data"]:
                entity = record["attributes"]["entity"]
                lei = record["id"]
                name = clean(entity["legalName"]["name"])
                form = entity["legalForm"]["id"]
                if (not valid_lei(lei) or not name or lei in companies
                        or entity["category"] != "GENERAL" or entity["status"] != "ACTIVE"
                        or record["attributes"]["registration"]["status"] != "ISSUED"
                        or entity["jurisdiction"].split("-")[0] != country or form not in forms):
                    continue
                register = entity.get("registeredAt", {}).get("id")
                handle = entity.get("registeredAs")
                register_key = (register, legal_key(handle)) if register and handle else None
                name_key = (country, legal_key(name))
                if name_key in name_keys or (register_key and register_key in register_keys):
                    continue
                aliases = {
                    clean(alias["name"])
                    for key in ("otherNames", "transliteratedOtherNames")
                    for alias in entity.get(key, ())
                    if alias.get("type") in {"TRADING_OR_OPERATING_NAME", "ALTERNATIVE_LANGUAGE_LEGAL_NAME",
                                             "AUTO_ASCII_TRANSLITERATED_LEGAL_NAME",
                                             "PREFERRED_ASCII_TRANSLITERATED_LEGAL_NAME", "PREVIOUS_LEGAL_NAME"}
                }
                companies[lei] = {
                    "id": lei, "name": name, "country": country, "legalForm": form,
                    "aliases": sorted(alias for alias in aliases
                                      if alias and alias.casefold() != name.casefold()),
                }
                name_keys.add(name_key)
                if register_key:
                    register_keys.add(register_key)
                added += 1
                if added >= limit:
                    break
            if added >= limit or page >= batch["meta"]["pagination"]["lastPage"]:
                break
        print(f"{country}: {added}", flush=True)
    if len(companies) < 2000:
        raise RuntimeError(f"Only {len(companies)} distinct records validated. Asset was left unchanged.")
    if len(publications) != 1:
        raise RuntimeError("GLEIF snapshot changed mid-import. Re-run with one publication.")
    counts = Counter(record["country"] for record in companies.values())
    return {"source": SOURCE, "license": "CC0-1.0", "terms": TERMS, "legalFormSource": FORMS,
            "publication": publications.pop(),
            "builtAt": datetime.datetime.now(datetime.timezone.utc).date().isoformat(),
            "coverage": dict(counts), "companies": list(companies.values())}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path,
                        default=Path(__file__).resolve().parents[1] / "assets/companies/gleif_directory.json")
    args = parser.parse_args()
    snapshot = build()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    save_snapshot(snapshot, args.output)
    print(f"Wrote {len(snapshot['companies'])} company records to {args.output}")


def save_snapshot(snapshot, output):
    def compact(value):
        return json.dumps(value, ensure_ascii=False, separators=(",", ":"))

    lines = ["{"]
    for key, value in snapshot.items():
        if key != "companies":
            lines.append(f"  {compact(key)}: {compact(value)},")
    lines.append('  "companies": [')
    lines.append(",\n".join("    " + compact(item) for item in snapshot["companies"]))
    lines.extend(("  ]", "}"))
    output.write_text("\n".join(lines) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
