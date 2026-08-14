# Experimental BAML 0.225.0 Android ARM64 parser addon

This branch contains an **unofficial, parser-only** Node N-API addon for Termux/Android ARM64. It is not a drop-in replacement for `@boundaryml/baml`.

It wraps the exact BAML v0.225.0 JSONish parser, schema-aligned coercion, and output-format renderer from upstream commit `da2a673b52dceea8bc592462ab3b0ba2d965f65e`.

## Contents

- `exact-addon-src/` — Rust/N-API wrapper and locked dependencies
- `test-exact-addon.js` — output rendering and SAP integration test
- `upstream-workspace-sparse.patch` — narrows the workspace for sparse builds
- `publish/build-termux.sh` — pinned, storage-monitored build and verification
- `publish/README.md` — complete provenance and reproduction guide

## Build

```sh
cd contrib/android-parser-addon
pkg install git rust nodejs-lts binutils coreutils
chmod +x publish/build-termux.sh
./publish/build-termux.sh
```

Release and prebuilt binary:
https://github.com/alex4o/baml/releases/tag/android-parser-addon-v0.225.0
