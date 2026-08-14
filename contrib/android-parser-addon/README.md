# Experimental BAML 0.225.0 Android ARM64 parser addon

This is an **unofficial, parser-only** Node N-API addon for Termux/Android ARM64. It is not a drop-in replacement for the complete `@boundaryml/baml` package.

It wraps the exact BAML v0.225.0 JSONish parser, schema-aligned coercion, and output-format renderer from upstream commit `da2a673b52dceea8bc592462ab3b0ba2d965f65e`.

## API

```js
const { Baml225Parser } = require('./baml-0.225.0.android-arm64.node');
const parser = new Baml225Parser();

const promptSchema = parser.outputFormat(bamlSource, 'Scout');
const typed = parser.parseFunction(bamlSource, 'Scout', rawModelOutput);
const extracted = parser.parseRaw(rawModelOutput);
```

- `outputFormat(source, functionName)` renders the compact BAML schema used in prompts.
- `parseFunction(source, functionName, raw)` performs exact JSONish parsing and schema-aligned coercion.
- `parseRaw(raw)` performs raw JSONish extraction without schema coercion.

## Build

The wrapper depends on a sparse checkout of BAML at the pinned upstream commit. Place this directory beside `upstream-baml/`, apply `upstream-workspace-sparse.patch` to the sparse workspace if required, then run:

```sh
cargo build --release
cp target/release/libbaml_exact_addon.so baml-0.225.0.android-arm64.node
node test-exact-addon.js
```

Build host used for the release artifact:

- Android 14, AArch64, Termux
- Node v26.2.0
- rustc 1.97.1 (`aarch64-linux-android` host)
- cargo 1.97.1

## Provenance

- BAML version: 0.225.0
- Upstream commit: `da2a673b52dceea8bc592462ab3b0ba2d965f65e`
- License: follows the upstream BAML source and this repository; see the repository license.

The release asset SHA-256 is published alongside the binary.
