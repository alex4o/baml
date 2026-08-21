# Exact BAML 0.225.0 parser addon for Termux

This directory documents publishing the **unofficial, parser-only** Android ARM64 N-API addon. It is not a generated BAML client or a replacement for `@boundaryml/baml`. The wrapper directly uses exact upstream SAP internals: BAML's JSONish parser, schema-aligned coercion, and output-format renderer.

## Pinned source and API

- BAML tag/version: `0.225.0`
- Exact commit: `da2a673b52dceea8bc592462ab3b0ba2d965f65e`
- Artifacts: `baml-0.225.0.android-arm64.node`, `baml-0.225.0.darwin-arm64.node`
- Retained wrapper: `../exact-addon-src/`
- Verification test: `../test-exact-addon.js`
- Workspace-only patch: `../upstream-workspace-sparse.patch`
- Build evidence: `../exact-build.log`, `../exact-build-facts.txt`

```js
const { Baml225Parser } = require('./baml-0.225.0.darwin-arm64.node'); // or .android-arm64.node
const parser = new Baml225Parser();
parser.outputFormat(source, functionName);
parser.parseFunction(source, functionName, rawModelOutput);
parser.parseRaw(rawModelOutput);
```

`outputFormat` and `parseFunction` use the same BAML function return type. `parseRaw` only performs JSONish extraction.

## Exact Termux build

Prerequisites on an AArch64 Termux host:

```sh
pkg install git rust nodejs-lts binutils coreutils
# From this fork:
cd /path/to/baml/contrib/android-parser-addon
chmod +x publish/build-termux.sh
./publish/build-termux.sh
```

The executable script performs these exact operations:

1. shallow, blob-filtered clone of tag `0.225.0`, then verifies/checks out commit `da2a673b52dceea8bc592462ab3b0ba2d965f65e`;
2. cone sparse checkout of only the dependency paths observed in `exact-build.log`:

   ```text
   engine/bstd
   engine/baml-compiler
   engine/baml-ids
   engine/baml-rpc
   engine/baml-viz-events
   engine/baml-vm
   engine/baml-lib/ast
   engine/baml-lib/baml-core
   engine/baml-lib/baml-derive
   engine/baml-lib/baml-types
   engine/baml-lib/diagnostics
   engine/baml-lib/jinja
   engine/baml-lib/jinja-runtime
   engine/baml-lib/jsonish
   engine/baml-lib/llm-client
   engine/baml-lib/parser-database
   engine/baml-lib/prompt-parser
   engine/vendored/minijinja
   engine/vendored/minijinja-contrib
   ```

   Cone mode also materializes the parent `engine/Cargo.toml` and `engine/Cargo.lock` files needed by Cargo.
3. applies `upstream-workspace-sparse.patch`, which only narrows workspace membership for sparse operation; it does not modify parser/runtime sources;
4. refuses to build unless `rustc 1.97.1` commit `8bab26f4f68e0e26f0bb7960be334d5b520ea452` and `cargo 1.97.1` commit `c980f4866141969fab6254a680546a277789d6f0` both report host `aarch64-linux-android`, then runs `CARGO_TARGET_DIR=../target cargo build --release --locked` from `exact-addon-src`;
5. uses `readelf` (not the unavailable Termux `file` command) to require an ELF64/AArch64 shared object, installs it to a temporary same-directory candidate, byte-compares and tests that candidate via `BAML_ADDON_PATH`, and requires SHA-256 `fd9c68974a9129b0fec1e895cbc2a6af282d22cc1c045cf3cd5291b7073bfc44`;
6. only after every candidate check succeeds, atomically renames it over the published artifact and verifies the published digest again. A failure leaves the prior artifact untouched;
7. checks every external command it uses, monitors free space and checkout/target sizes in `build-termux-monitor.log`, stops Cargo below 500 MiB free, and removes guarded candidate/`target/`/`upstream-baml/` paths on success or failure.

Set `MIN_FREE_KB` to raise the free-space floor. For debugging only, `KEEP_BUILD_DIRS=1 ./publish/build-termux.sh` retains checkout and target; otherwise cleanup is automatic and guarded to paths below the spike directory.

Equivalent pinned commands are embodied in the script (use the script to avoid omissions):

```sh
git clone --depth 1 --filter=blob:none --no-checkout --branch 0.225.0 \
  https://github.com/BoundaryML/baml.git upstream-baml
git -C upstream-baml sparse-checkout init --cone
git -C upstream-baml sparse-checkout set engine/bstd engine/baml-compiler engine/baml-ids engine/baml-rpc engine/baml-viz-events engine/baml-vm engine/baml-lib/ast engine/baml-lib/baml-core engine/baml-lib/baml-derive engine/baml-lib/baml-types engine/baml-lib/diagnostics engine/baml-lib/jinja engine/baml-lib/jinja-runtime engine/baml-lib/jsonish engine/baml-lib/llm-client engine/baml-lib/parser-database engine/baml-lib/prompt-parser engine/vendored/minijinja engine/vendored/minijinja-contrib
git -C upstream-baml checkout --detach da2a673b52dceea8bc592462ab3b0ba2d965f65e
git -C upstream-baml apply "$PWD/upstream-workspace-sparse.patch"
CARGO_TARGET_DIR="$PWD/target" cargo build --release --locked --manifest-path exact-addon-src/Cargo.toml
candidate=$(mktemp "$PWD/.baml-0.225.0.candidate.XXXXXX")
install -m 755 target/release/libbaml_exact_addon.so "$candidate"
BAML_ADDON_PATH="$candidate" node test-exact-addon.js
test "$(sha256sum "$candidate" | awk '{print $1}')" = fd9c68974a9129b0fec1e895cbc2a6af282d22cc1c045cf3cd5291b7073bfc44
mv -f "$candidate" baml-0.225.0.android-arm64.node
```

## Published artifact

The retained production artifact is 6,165,096 bytes with SHA-256:

```text
fd9c68974a9129b0fec1e895cbc2a6af282d22cc1c045cf3cd5291b7073bfc44
```

Build host recorded for it: Android 14 AArch64/Termux, Node v26.2.0, rustc/cargo 1.97.1 (`aarch64-linux-android`). The exact rustc/cargo release, commit hashes, and host accepted for this checksum are enforced by the script as listed above; a different toolchain requires a deliberate checksum/toolchain update. The script verifies rather than merely prints the expected digest.

## Exact macOS ARM64 build

Prerequisites on an Apple Silicon macOS host: `rustup default 1.95.0`, Node, and the Command Line Tools (`git`, `file`, `shasum`).

```sh
cd /path/to/baml/contrib/android-parser-addon
./publish/build-darwin.sh
```

The script performs the same pinned clone, sparse checkout, workspace patch, and `cargo build --release --locked` as the Termux script, then verifies `Mach-O 64-bit dynamically linked shared library arm64`, tests a temporary `.node` candidate through `BAML_ADDON_PATH`, and reports its digest.

Two platform differences:

- `RUSTFLAGS="-C link-arg=-undefined -C link-arg=dynamic_lookup"` is required. A Mach-O `cdylib` must resolve the `napi_*` symbols against the hosting Node process at load time; ELF cdylibs allow them to stay undefined without a flag.
- The digest is reported, not enforced. Release builds embed the checkout path, so rebuilds at the same path are byte-identical while another location produces another digest. Whatever loads the addon must pin the digest it actually received.

Published macOS artifact: 5,842,128 bytes, built at `/Volumes/Projects/baml/contrib/android-parser-addon`.

```text
ca03bb86decb87841e9e136062a46ece5dafb67eb56f2bbd24fd6083828da253
```

Recorded host: macOS 26.6 (25G72) arm64, Node v26.7.0, rustc/cargo 1.95.0 (`aarch64-apple-darwin`). See `../exact-build-facts-darwin.txt`.

