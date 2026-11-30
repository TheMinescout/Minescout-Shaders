#!/usr/bin/env python3
"""Download the Minecraft 26.3 client, Linux libraries, and assets.

Mojang's launcher normally does this. We are launching directly instead,
because the official launcher requires an account login.
"""
import json, os, sys, hashlib, urllib.request, concurrent.futures as cf

MC = "/workspace/mc"
VERSION = "26.3"

def fetch(url, dest, sha1=None):
    if os.path.exists(dest) and (sha1 is None or _sha1(dest) == sha1):
        return dest
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    tmp = dest + ".part"
    req = urllib.request.Request(url, headers={"User-Agent": "minescout-test/1.0"})
    with urllib.request.urlopen(req, timeout=120) as r, open(tmp, "wb") as f:
        while True:
            chunk = r.read(1 << 16)
            if not chunk:
                break
            f.write(chunk)
    if sha1 and _sha1(tmp) != sha1:
        os.remove(tmp)
        raise RuntimeError("sha1 mismatch for " + url)
    os.replace(tmp, dest)
    return dest

def _sha1(path):
    h = hashlib.sha1()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()

def allowed(lib):
    rules = lib.get("rules")
    if not rules:
        return True
    ok = False
    for rule in rules:
        os_name = rule.get("os", {}).get("name")
        if os_name is None or os_name == "linux":
            ok = rule["action"] == "allow"
        elif rule["action"] == "allow":
            pass
    return ok

def main():
    version = json.load(open(f"/tmp/{VERSION.replace('.', '')}.json"))
    jobs = []

    # client jar
    jar = version["downloads"]["client"]
    jobs.append((jar["url"], f"{MC}/versions/{VERSION}/{VERSION}.jar", jar["sha1"]))

    # libraries
    for lib in version["libraries"]:
        if not allowed(lib):
            continue
        name = lib["name"]
        dl = lib.get("downloads", {})
        if "classifiers" in dl:
            cls = dl["classifiers"].get("natives-linux")
            if cls:
                path = f"{MC}/libraries/{cls['path']}"
                jobs.append((cls["url"], path, cls["sha1"]))
        elif "artifact" in dl:
            art = dl["artifact"]
            path = f"{MC}/libraries/{art['path']}"
            jobs.append((art["url"], path, art["sha1"]))
        elif "url" in lib:
            group, artifact, ver = name.split(":")[:3]
            rel = f"{group.replace('.', '/')}/{artifact}/{ver}/{artifact}-{ver}.jar"
            jobs.append((lib["url"] + rel, f"{MC}/libraries/{rel}", None))

    # assets
    index = json.load(open(f"{MC}/assetindex.json"))
    ai = version["assetIndex"]
    os.makedirs(f"{MC}/assets/indexes", exist_ok=True)
    fetch(ai["url"], f"{MC}/assets/indexes/{ai['id']}.json")
    for name, obj in index["objects"].items():
        h = obj["hash"]
        jobs.append((f"https://resources.download.minecraft.net/{h[:2]}/{h}",
                     f"{MC}/assets/objects/{h[:2]}/{h}", h))

    print(f"{len(jobs)} files to fetch")
    done = 0
    failed = []
    with cf.ThreadPoolExecutor(max_workers=8) as pool:
        futs = {pool.submit(fetch, u, p, s): p for u, p, s in jobs}
        for fut in cf.as_completed(futs):
            done += 1
            try:
                fut.result()
            except Exception as e:
                failed.append((futs[fut], str(e)))
            if done % 500 == 0:
                print(f"  {done}/{len(jobs)}")
    print(f"done, {len(failed)} failures")
    for p, e in failed[:10]:
        print("  FAIL", p, e)
    return 1 if failed else 0

if __name__ == "__main__":
    sys.exit(main())
