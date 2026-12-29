#!/bin/sh
set -eu

revision=8bdecc4d2bdd3eb53f3c7961372f8b102ea86dd0
upstream="https://raw.githubusercontent.com/dkaraush/tinyasr/$revision"
assets="$(cd "$(dirname "$0")" && pwd)/NumberRowApp/TinyASR"
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT

fetch_asset() {
    remote_path="$1"
    filename="$2"
    sha256="$3"
    curl -fsSL --retry 2 "$upstream/$remote_path" -o "$scratch/download"
    case "$remote_path" in
        *.gz) gzip -dc "$scratch/download" > "$scratch/$filename" ;;
        *) mv "$scratch/download" "$scratch/$filename" ;;
    esac
    printf '%s  %s\n' "$sha256" "$scratch/$filename" | shasum -a 256 -c -
    mv "$scratch/$filename" "$assets/$filename"
}

fetch_asset web/tinyasr.wasm tinyasr.wasm feaf674f85b66ff80243397f3c10f103d5eef92ffae277490601ea45af2eb0e7
fetch_asset models/en-fa.tzf.gz en-fa.tzf 35464d05b0f542c898a1194fb7d5abcb99f2743760abcf4dc48934e08a0583c8
fetch_asset models/silero_vad.onnx.gz silero_vad.onnx f6f4407b41e05e277e7f5cfd9b9ae957b1dfe763c6076a934734c0b448e09b31
