#!/usr/bin/env bash
# Builds ../zoetrope.wasm, the plugin that Typst runs: base64, a fingerprint, and a still of an MP4 with H.264.
# Needs the rustup toolchain with the target wasm32-unknown-unknown (rustup target add wasm32-unknown-unknown).
# The toolchain's own binaries are named because a system `cargo` ahead of rustup's on the PATH has no such target.
set -euo pipefail
cd "$(dirname "$0")"
toolchain="$(rustup which cargo | xargs dirname)"
RUSTC="$toolchain/rustc" "$toolchain/cargo" build --release --target wasm32-unknown-unknown
cp target/wasm32-unknown-unknown/release/zoetrope_plugin.wasm ../zoetrope.wasm
