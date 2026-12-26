#!/usr/bin/env python3
"""Build compact _site/catalog.json strictly from verified iOS IPA archives + custom_apps.json."""
import json
import os
import re
import urllib.parse
import urllib.request

OUT_PATH = os.path.join("_site", "catalog.json")
os.makedirs("_site", exist_ok=True)

HEADERS = {"User-Agent": "RetroBox-CatalogBuilder/1.2"}
VERIFIED_ARCHIVES = [
    "iklassika_archive",
    "iOSObscura",
    "iOSObscura_202408",
    "ios-ipa-collection",
]

EXCLUDED_TOKENS = ("__macosx", ".apk", ".exe", ".jar", ".cab", ".pdf", ".dmg", ".iso")
VERSION_RX = re.compile(r"(?:^|[^0-9])v?(\d+(?:\.\d+){1,3})(?:[^0-9]|$)", re.IGNORECASE)
IOS_REQ_RX = re.compile(r"(?:iOS|os)[\s_\-]*(\d+(?:\.\d+)?)", re.IGNORECASE)


def fetch_json(url, timeout=25):
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8", errors="replace"))


def clean_app_name(filename):
    base = os.path.basename(filename)
    base = re.sub(r"\.ipa$", "", base, flags=re.IGNORECASE)
    base = re.sub(r"[\(_\[].*?[\)\]]", " ", base)
    base = re.sub(r"(?:^|[\s_\-.])v?\d+(?:\.\d+){1,3}.*$", "", base, flags=re.IGNORECASE)
    base = base.replace("_", " ").replace(".", " ").replace("-", " ")
    base = re.sub(r"\s+", " ", base).strip()
    return base if len(base) >= 2 else os.path.splitext(os.path.basename(filename))[0]


def normalize_key(name):
    return re.sub(r"[^a-z0-9а-яё]+", "", name.lower())


def parse_version(filename):
    m = VERSION_RX.search(filename)
    return m.group(1) if m else ""


def parse_min_ios(path):
    m = IOS_REQ_RX.search(path)
    return m.group(1) if m else ""


def pretty_size(b):
    mb = b / (1024.0 * 1024.0)
    if mb >= 1.0:
        return f"{mb:.1f} МБ"
    return f"{b / 1024.0:.0f} КБ"


def main():
    apps = {}

    def add_version(app_name, ver_dict, dev="RetroBox", source_id=""):
        key = normalize_key(app_name)
        if not key:
            return
        entry = apps.get(key)
        if not entry:
            entry = {
                "name": app_name,
                "dev": dev,
                "id": source_id,
                "versions": [],
            }
            apps[key] = entry
        if not any(v["url"] == ver_dict["url"] for v in entry["versions"]):
            entry["versions"].append(ver_dict)

    # 1. Custom apps (highest priority)
    if os.path.exists("custom_apps.json"):
        try:
            with open("custom_apps.json", "r", encoding="utf-8") as f:
                custom = json.load(f)
            for item in custom if isinstance(custom, list) else []:
                name = item.get("name", "")
                for v in item.get("versions", []):
                    add_version(name, v, dev=item.get("dev", "RetroBox"), source_id=item.get("id", "custom"))
        except Exception as e:
            print("Warning: custom_apps.json failed:", e)

    # 2. Verified iOS IPA archives
    for arch_id in VERIFIED_ARCHIVES:
        try:
            url = f"https://archive.org/metadata/{urllib.parse.quote(arch_id)}/files"
            data = fetch_json(url, timeout=25)
            files = data.get("result", []) if isinstance(data, dict) else []
            count = 0
            for fi in files:
                if not isinstance(fi, dict):
                    continue
                path = fi.get("name", "")
                if not isinstance(path, str):
                    continue
                low = path.lower()
                if not low.endswith(".ipa"):
                    continue
                if any(tok in low for tok in EXCLUDED_TOKENS):
                    continue
                if "possiblybroken/" in low:
                    continue
                if count >= 400:
                    break
                size_b = int(str(fi.get("size", 0) or 0))
                if size_b <= 0:
                    continue
                encoded_path = "/".join(urllib.parse.quote(p) for p in path.split("/"))
                dl_url = f"https://archive.org/download/{urllib.parse.quote(arch_id)}/{encoded_path}"
                fname = os.path.basename(path)
                app_name = clean_app_name(fname)
                ver = parse_version(fname) or "1.0"
                min_ios = parse_min_ios(path)
                vdict = {
                    "v": ver,
                    "size": pretty_size(size_b),
                    "bytes": size_b,
                    "url": dl_url,
                }
                if min_ios:
                    vdict["ios"] = min_ios
                add_version(app_name, vdict, dev="RetroBox", source_id=arch_id)
                count += 1
            print(f"Archive {arch_id}: indexed {count} IPA files")
        except Exception as e:
            print(f"Warning: archive {arch_id} skipped: {e}")

    out_apps = []
    for entry in apps.values():
        entry["versions"] = entry["versions"][:18]
        out_apps.append(entry)
    out_apps.sort(key=lambda x: x["name"].lower())

    payload = {"v": 1, "apps": out_apps}
    with open(OUT_PATH, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, separators=(",", ":"))
    print(f"Wrote {OUT_PATH}: {len(out_apps)} apps ({os.path.getsize(OUT_PATH)} bytes)")


if __name__ == "__main__":
    main()
