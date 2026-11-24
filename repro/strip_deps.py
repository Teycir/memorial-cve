#!/usr/bin/env python3
"""Iteratively strip workspace deps that cannot resolve in the sparse harness.

Run from the harness root. Each pass runs `bun install`, collects dependency
names that failed to resolve (missing workspace packages or private packages
absent from this checkout), removes them from every package.json, and retries.
Harness-only change; target source is unmodified.
"""
import glob
import json
import re
import subprocess
import sys

SECTIONS = ("dependencies", "devDependencies", "peerDependencies", "optionalDependencies")


def strip(names):
    changed = 0
    for f in glob.glob("**/package.json", recursive=True):
        if "node_modules" in f:
            continue
        try:
            pkg = json.load(open(f))
        except Exception:
            continue
        hit = False
        for sec in SECTIONS:
            deps = pkg.get(sec)
            if isinstance(deps, dict):
                for k in [k for k in deps if k in names]:
                    del deps[k]
                    hit = True
        if hit:
            json.dump(pkg, open(f, "w"), indent=2)
            changed += 1
    return changed


def main():
    for i in range(15):
        p = subprocess.run(["bun", "install"], capture_output=True, text=True, timeout=900)
        out = p.stdout + p.stderr
        if p.returncode == 0:
            print("INSTALL OK")
            print(out[-1500:])
            return 0
        names = set()
        for m in re.finditer(r'Workspace dependency "([^"]+)" not found', out):
            names.add(m.group(1))
        for m in re.finditer(r"error: ([@\w./-]+)@(?:workspace:[^\s]+|[\^~]?\d[\d.]*) failed to resolve", out):
            names.add(m.group(1))
        # private packages 404 on npm (non-workspace specs)
        for m in re.finditer(r"error: GET https://registry\.npmjs\.org/(@[\w./-]+|[\w./-]+) - 404", out):
            names.add(m.group(1).replace("%2f", "/"))
        names = {n for n in names if not n.startswith("@types/")}
        if not names:
            print("NO PARSEABLE FAILURES; install output tail:")
            print(out[-3000:])
            return 1
        print(f"iter {i}: stripping {len(names)} unresolvable deps")
        strip(names)
    print("gave up after 15 iterations")
    return 1


if __name__ == "__main__":
    sys.exit(main())
