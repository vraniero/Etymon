"""Put the translated store page (localized.json) on an App Store version that is being prepared.

    python push_localized.py <appStoreVersion id> [--dry-run]

Needs pyjwt + requests and the API key in ~/.appstoreconnect/private_keys. Creates or updates,
for each locale: the version's description, keywords, promotional text and What's New, and the name and
subtitle on the app info that is still editable (one exists while a new version is prepared).
es-MX and fr-CA get copies of es-ES and fr-FR (the US store also indexes es-MX keywords).
Screenshots are not set: a locale without its own uses the English ones.
"""
import json, os, sys, time
from pathlib import Path
import jwt, requests

KEY_ID, ISSUER, APP = "8FTR55CRV3", "71e59cb7-1c60-4404-af5f-8666279cb65b", "6836252827"
KEY = (Path.home() / f".appstoreconnect/private_keys/AuthKey_{KEY_ID}.p8").read_text()
BASE = "https://api.appstoreconnect.apple.com"
DRY = "--dry-run" in sys.argv


def call(method, path, body=None):
    now = int(time.time())
    token = jwt.encode({"iss": ISSUER, "iat": now, "exp": now + 1000, "aud": "appstoreconnect-v1"},
                       KEY, algorithm="ES256", headers={"kid": KEY_ID, "typ": "JWT"})
    if DRY and method != "GET":
        print("would", method, path, json.dumps(body, ensure_ascii=False)[:200])
        return {"data": {"id": "dry"}}
    r = requests.request(method, BASE + path, json=body, headers={"Authorization": "Bearer " + token})
    if r.status_code >= 400:
        sys.exit(f"{method} {path}: {r.status_code} {r.text[:1500]}")
    return r.json() if r.content else {}


def upsert(kind, parent_rel, parent_type, parent_id, existing, locale, attrs):
    if locale in existing:
        call("PATCH", f"/v1/{kind}/{existing[locale]}",
             {"data": {"type": kind, "id": existing[locale], "attributes": attrs}})
        print("updated", kind, locale)
    else:
        call("POST", f"/v1/{kind}", {"data": {
            "type": kind, "attributes": {"locale": locale, **attrs},
            "relationships": {parent_rel: {"data": {"type": parent_type, "id": parent_id}}}}})
        print("created", kind, locale)


def main():
    version = next(a for a in sys.argv[1:] if not a.startswith("--"))
    pages = json.loads((Path(__file__).parent / "localized.json").read_text())
    english = pages.pop("en-US")  # only What's New: the rest of the English page is in listing.md
    pages["es-MX"] = {k: v.replace("vuestras palabras", "sus palabras") for k, v in pages["es-ES"].items()}
    pages["fr-CA"] = dict(pages["fr-FR"])

    infos = call("GET", f"/v1/apps/{APP}/appInfos")["data"]
    editable = [i for i in infos if i["attributes"].get("state") not in ("READY_FOR_DISTRIBUTION", "REPLACED_WITH_NEW_INFO")]
    if not editable:
        sys.exit("No editable app info: create the new version first.")
    info = editable[0]["id"]

    have_v = {l["attributes"]["locale"]: l["id"] for l in
              call("GET", f"/v1/appStoreVersions/{version}/appStoreVersionLocalizations")["data"]}
    have_i = {l["attributes"]["locale"]: l["id"] for l in
              call("GET", f"/v1/appInfos/{info}/appInfoLocalizations")["data"]}
    for locale, p in pages.items():
        upsert("appInfoLocalizations", "appInfo", "appInfos", info, have_i, locale,
               {"name": p["name"], "subtitle": p["subtitle"],
                "privacyPolicyUrl": "https://vraniero.github.io/Etymon/site/privacy.html"})
        # a new app info locale also creates the version's page for it: look again
        have_v = {l["attributes"]["locale"]: l["id"] for l in
                  call("GET", f"/v1/appStoreVersions/{version}/appStoreVersionLocalizations")["data"]}
        upsert("appStoreVersionLocalizations", "appStoreVersion", "appStoreVersions", version, have_v, locale,
               {"description": p["description"], "keywords": p["keywords"],
                "promotionalText": p["promotionalText"], "whatsNew": p["whatsNew"],
                "supportUrl": "https://vraniero.github.io/Etymon/site/"})
    if "en-US" in have_v:
        call("PATCH", f"/v1/appStoreVersionLocalizations/{have_v['en-US']}", {"data": {
            "type": "appStoreVersionLocalizations", "id": have_v["en-US"],
            "attributes": {"whatsNew": english["whatsNew"]}}})
        print("updated What's New, en-US")


main()
