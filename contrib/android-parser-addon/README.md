# Experimental BAML 0.225.0 parser addon (Android ARM64, macOS ARM64)

This branch contains an **unofficial, parser-only** Node N-API addon for Termux/Android ARM64 and Apple Silicon macOS. It is not a drop-in replacement for `@boundaryml/baml`.

It wraps the exact BAML v0.225.0 JSONish parser, schema-aligned coercion, and output-format renderer from upstream commit `da2a673b52dceea8bc592462ab3b0ba2d965f65e`.

## Contents

- `exact-addon-src/` — Rust/N-API wrapper and locked dependencies
- `test-exact-addon.js` — output rendering and SAP integration test
- `upstream-workspace-sparse.patch` — narrows the workspace for sparse builds
- `publish/build-termux.sh` — pinned, storage-monitored Android build and verification
- `publish/build-darwin.sh` — pinned Apple Silicon macOS build and verification
- `publish/README.md` — complete provenance and reproduction guide

## Build

Android ARM64 (Termux):

```sh
cd contrib/android-parser-addon
pkg install git rust nodejs-lts binutils coreutils
./publish/build-termux.sh
```

macOS ARM64:

```sh
cd contrib/android-parser-addon
rustup default 1.95.0
./publish/build-darwin.sh
```

Both scripts build the same wrapper from the same pinned upstream commit, differing only in linker flags and platform tooling.

Releases and prebuilt binaries:

- https://github.com/alex4o/baml/releases/tag/android-parser-addon-v0.225.0
- https://github.com/alex4o/baml/releases/tag/darwin-parser-addon-v0.225.0
