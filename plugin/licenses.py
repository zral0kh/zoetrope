#!/usr/bin/env python3
"""Writes ../THIRD-PARTY-LICENSES: the notices of the Rust crates that are compiled into zoetrope.wasm.

The crates are those that cargo links for wasm32 (no proc-macro or build dependencies), plus the crate whose
macros generate code in the plugin. Each crate's own license file is used, the MIT one where it offers a choice.
Run it after a change of the dependencies, with the sources in the cargo registry (`cargo fetch`).
"""

import glob
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "THIRD-PARTY-LICENSES")
EXTRA = ["wasm-minimal-protocol"]


def cargo(*args):
    toolchain = os.path.dirname(subprocess.check_output(["rustup", "which", "cargo"], text=True).strip())
    env = dict(os.environ, RUSTC=os.path.join(toolchain, "rustc"))
    return subprocess.check_output([os.path.join(toolchain, "cargo"), *args], cwd=HERE, env=env, text=True)


def linked():
    out = cargo("tree", "--offline", "--target", "wasm32-unknown-unknown", "-e", "normal,no-proc-macro", "--prefix", "none", "-f", "{p}")
    names = {tuple(line.split()[:2]) for line in out.splitlines() if line and "zoetrope-plugin" not in line}
    return {(name, version.lstrip("v")) for name, version in names}


def license_files(directory):
    names = [n for n in os.listdir(directory) if re.match(r"(LICEN[CS]E|COPYING|UNLICENSE)", n, re.I)]
    return sorted(names)


def pick(files, directory):
    texts = {name: open(os.path.join(directory, name), encoding="utf-8", errors="replace").read().strip() for name in files}
    for name, text in texts.items():
        if "Permission is hereby granted" in text:
            return text
    return next(iter(texts.values()))


def main():
    metadata = json.loads(cargo("metadata", "--offline", "--format-version", "1", "--filter-platform", "wasm32-unknown-unknown"))
    packages = {(p["name"], p["version"]): p for p in metadata["packages"]}
    crates = linked() | {(p["name"], p["version"]) for p in packages.values() if p["name"] in EXTRA}
    groups = {}
    for name, version in sorted(crates):
        package = packages[(name, version)]
        directory = os.path.dirname(package["manifest_path"])
        files = license_files(directory)
        if not files:
            sys.exit(f"no license file in {directory}")
        groups.setdefault(pick(files, directory), []).append(f"{name} {version} ({package['license'] or 'license file'})")
    with open(OUT, "w") as out:
        out.write(
            "zoetrope.wasm is built from the Rust code in plugin/ and the crates below, whose notices follow.\n"
            "Where a crate offers several licenses it is used under the one printed.\n"
            "The code of zoetrope itself is under the license in LICENSE.\n"
        )
        for text, users in sorted(groups.items(), key=lambda item: item[1][0]):
            out.write("\n" + "=" * 78 + "\n" + "\n".join(users) + "\n" + "=" * 78 + "\n\n" + text + "\n")


main()
