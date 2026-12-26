#!/usr/bin/env python3
"""Build compact _site/tweaks.json from free rootful Cydia repos + custom_tweaks.json + custom_debs/."""
import bz2
import glob
import gzip
import json
import os
import shutil
import subprocess
import urllib.request

OUT_PATH = os.path.join("_site", "tweaks.json")
DEBS_OUT = os.path.join("_site", "debs")
os.makedirs(DEBS_OUT, exist_ok=True)

HEADERS = {"User-Agent": "Telesphoreo APT-HTTP/1.0.592"}

REPOS = [
    ("BigBoss", "http://apt.thebigboss.org/repofiles/cydia/dists/stable/main/binary-iphoneos-arm/Packages.bz2", "http://apt.thebigboss.org/repofiles/cydia/"),
    ("Akemi", "https://cydia.akemi.ai/Packages.bz2", "https://cydia.akemi.ai/"),
    ("rpetrich", "https://rpetri.ch/repo/Packages.bz2", "https://rpetri.ch/repo/"),
    ("Skyglow", "https://cydia.skyglow.es/Packages.bz2", "https://cydia.skyglow.es/"),
    ("Chariz", "https://repo.chariz.com/Packages.bz2", "https://repo.chariz.com/"),
    ("Saurik", "http://apt.saurik.com/dists/ios/main/binary-iphoneos-arm/Packages.bz2", "http://apt.saurik.com/"),
]

PRIORITY_IDS = {
    "mobilesubstrate", "com.saurik.substrate.safemode", "net.angelxwind.appsyncunified",
    "ai.akemi.appsyncunified", "preferenceloader", "com.tigisoftware.filza",
    "com.saurik.afc2d", "com.cannathea.afc2d-arm64", "com.ianb821.guestmode",
    "com.yourcompany.applocker", "com.ryannair05.biolockdown", "com.if0x.springtomize3",
    "libactivator", "com.r333d.cylinder", "com.aaronash.barrel", "winterboard",
    "com.rpetrich.displayrecorder", "com.bagxml.tuberepair", "ai.akemi.checkmatestore",
    "com.linusyang.appsyncunified",
}


def fetch_packages_text(url, timeout=20):
    candidates = [url]
    if url.endswith(".bz2"):
        candidates.append(url[:-4] + ".gz")
        candidates.append(url[:-4])
    for u in candidates:
        try:
            req = urllib.request.Request(u, headers=HEADERS)
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                raw = resp.read()
            if u.endswith(".bz2"):
                return bz2.decompress(raw).decode("utf-8", errors="replace")
            if u.endswith(".gz"):
                return gzip.decompress(raw).decode("utf-8", errors="replace")
            return raw.decode("utf-8", errors="replace")
        except Exception:
            continue
    return ""


def parse_stanzas(text):
    stanzas = []
    cur = {}
    last_key = None
    for line in text.splitlines():
        if not line.strip():
            if cur:
                stanzas.append(cur)
                cur = {}
                last_key = None
            continue
        if line.startswith((" ", "\t")) and last_key:
            cur[last_key] += " " + line.strip()
        elif ":" in line:
            k, v = line.split(":", 1)
            last_key = k.strip().lower()
            cur[last_key] = v.strip()
    if cur:
        stanzas.append(cur)
    return stanzas


def main():
    custom_items = []

    if os.path.exists("custom_tweaks.json"):
        try:
            with open("custom_tweaks.json", "r", encoding="utf-8") as f:
                data = json.load(f)
            if isinstance(data, list):
                for item in data:
                    if isinstance(item, dict):
                        item.setdefault("sec", "Эксклюзив RetroBox")
                        item.setdefault("repo", "RetroBox")
                        custom_items.append(item)
        except Exception as e:
            print("Warning: custom_tweaks.json failed:", e)

    for deb in sorted(glob.glob(os.path.join("custom_debs", "*.deb"))):
        try:
            dst = os.path.join(DEBS_OUT, os.path.basename(deb))
            shutil.copy2(deb, dst)
            out = subprocess.check_output(["dpkg-deb", "-f", deb], text=True, stderr=subprocess.DEVNULL)
            meta = parse_stanzas(out)
            if meta:
                m = meta[0]
                custom_items.append({
                    "id": m.get("package", os.path.basename(deb)),
                    "name": m.get("name", m.get("package", os.path.basename(deb))),
                    "ver": m.get("version", "1.0"),
                    "desc": m.get("description", ""),
                    "sec": "Эксклюзив RetroBox",
                    "dep": m.get("depends", ""),
                    "size": int(os.path.getsize(deb)),
                    "url": "debs/" + os.path.basename(deb),
                    "repo": "RetroBox",
                })
        except Exception as e:
            print("Warning: custom deb skipped:", deb, e)

    seen = set()
    tweaks = []
    for item in custom_items:
        pid = item.get("id", "")
        if pid:
            seen.add(pid)
        tweaks.append(item)

    for repo_name, pkg_url, base_url in REPOS:
        try:
            txt = fetch_packages_text(pkg_url, timeout=20)
            if not txt:
                print(f"Repo {repo_name}: empty/unreachable")
                continue
            added = 0
            for st in parse_stanzas(txt):
                pid = st.get("package", "")
                arch = st.get("architecture", "").lower()
                tag = st.get("tag", "").lower()
                fn = st.get("filename", "")
                if not pid or not fn:
                    continue
                if arch not in ("iphoneos-arm", "all"):
                    continue
                if "cydia::commercial" in tag:
                    continue
                if pid in seen:
                    continue
                if pid not in PRIORITY_IDS and added >= 180:
                    continue
                seen.add(pid)
                try:
                    size_b = int(st.get("size", "0") or 0)
                except ValueError:
                    size_b = 0
                tweaks.append({
                    "id": pid,
                    "name": st.get("name") or pid,
                    "ver": st.get("version") or "1.0",
                    "desc": (st.get("description") or "")[:180],
                    "sec": st.get("section") or "Tweaks",
                    "dep": st.get("depends") or "",
                    "size": size_b,
                    "url": base_url.rstrip("/") + "/" + fn.lstrip("./"),
                    "repo": repo_name,
                })
                added += 1
            print(f"Repo {repo_name}: added {added} packages")
        except Exception as e:
            print(f"Warning: repo {repo_name} skipped: {e}")

    payload = {"v": 1, "customCount": len(custom_items), "tweaks": tweaks}
    with open(OUT_PATH, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, separators=(",", ":"))
    print(f"Wrote {OUT_PATH}: {len(tweaks)} tweaks ({os.path.getsize(OUT_PATH)} bytes)")


if __name__ == "__main__":
    main()
