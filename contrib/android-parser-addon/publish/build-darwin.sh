#!/usr/bin/env bash
set -Eeuo pipefail

# Apple Silicon macOS build of the same parser-only addon as build-termux.sh, from the same
# pinned upstream commit and the same wrapper source. Two differences are platform, not policy:
# a Mach-O cdylib must be linked with dynamic lookup so the napi_* symbols resolve against the
# hosting Node process at load time, and the artifact digest depends on the checkout path, so it
# is reported against the published digest instead of gating the build.

COMMIT=da2a673b52dceea8bc592462ab3b0ba2d965f65e
TAG=0.225.0
PUBLISHED_SHA256=ca03bb86decb87841e9e136062a46ece5dafb67eb56f2bbd24fd6083828da253
EXPECTED_RUSTC_RELEASE=1.95.0
EXPECTED_CARGO_RELEASE=1.95.0
EXPECTED_RUST_HOST=aarch64-apple-darwin
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
CHECKOUT="$ROOT/upstream-baml"
TARGET="$ROOT/target"
ADDON_SRC="$ROOT/exact-addon-src"
ARTIFACT="$ROOT/baml-$TAG.darwin-arm64.node"
PATCH="$ROOT/upstream-workspace-sparse.patch"
CANDIDATE=

cleanup() {
  local status=$?
  if [[ -n "${CANDIDATE:-}" ]]; then
    case "$CANDIDATE" in "$ROOT"/.baml-*.candidate.node) rm -f -- "$CANDIDATE" ;; *) echo "Refusing unsafe candidate cleanup: $CANDIDATE" >&2; status=1 ;; esac
  fi
  if [[ "${KEEP_BUILD_DIRS:-0}" != 1 ]]; then rm -rf -- "$TARGET" "$CHECKOUT"; fi
  exit "$status"
}
trap cleanup EXIT INT TERM

[[ $(uname -s) == Darwin && $(uname -m) == arm64 ]] || { echo "This build must run on Apple Silicon macOS" >&2; exit 1; }
for prerequisite in git cargo rustc node shasum awk file install cmp stat mktemp grep rm mv; do
  command -v "$prerequisite" >/dev/null || { echo "Missing prerequisite: $prerequisite" >&2; exit 1; }
done
[[ -f "$PATCH" && -f "$ADDON_SRC/Cargo.toml" && -f "$ADDON_SRC/Cargo.lock" && -f "$ROOT/test-exact-addon.js" ]] || {
  echo "Missing patch, addon source/lockfile, or exact-addon test" >&2
  exit 1
}

rustc_verbose=$(rustc --version --verbose)
cargo_verbose=$(cargo --version --verbose)
grep -qx "release: $EXPECTED_RUSTC_RELEASE" <<<"$rustc_verbose" || { echo "rustc release must be exactly $EXPECTED_RUSTC_RELEASE" >&2; exit 1; }
grep -qx "host: $EXPECTED_RUST_HOST" <<<"$rustc_verbose" || { echo "rustc host must be exactly $EXPECTED_RUST_HOST" >&2; exit 1; }
grep -qx "release: $EXPECTED_CARGO_RELEASE" <<<"$cargo_verbose" || { echo "cargo release must be exactly $EXPECTED_CARGO_RELEASE" >&2; exit 1; }
grep -qx "host: $EXPECTED_RUST_HOST" <<<"$cargo_verbose" || { echo "cargo host must be exactly $EXPECTED_RUST_HOST" >&2; exit 1; }

rm -rf -- "$CHECKOUT" "$TARGET"
git clone --depth 1 --filter=blob:none --no-checkout --branch "$TAG" \
  https://github.com/BoundaryML/baml.git "$CHECKOUT"

git -C "$CHECKOUT" sparse-checkout init --cone
git -C "$CHECKOUT" sparse-checkout set \
  engine/bstd \
  engine/baml-compiler \
  engine/baml-ids \
  engine/baml-rpc \
  engine/baml-viz-events \
  engine/baml-vm \
  engine/baml-lib/ast \
  engine/baml-lib/baml-core \
  engine/baml-lib/baml-derive \
  engine/baml-lib/baml-types \
  engine/baml-lib/diagnostics \
  engine/baml-lib/jinja \
  engine/baml-lib/jinja-runtime \
  engine/baml-lib/jsonish \
  engine/baml-lib/llm-client \
  engine/baml-lib/parser-database \
  engine/baml-lib/prompt-parser \
  engine/vendored/minijinja \
  engine/vendored/minijinja-contrib
git -C "$CHECKOUT" checkout --detach "$COMMIT"
[[ $(git -C "$CHECKOUT" rev-parse HEAD) == "$COMMIT" ]]
git -C "$CHECKOUT" apply --check "$PATCH"
git -C "$CHECKOUT" apply "$PATCH"

(
  cd "$ADDON_SRC"
  RUSTFLAGS="-C link-arg=-undefined -C link-arg=dynamic_lookup" \
    CARGO_TARGET_DIR="$TARGET" cargo build --release --locked
)

BUILT="$TARGET/release/libbaml_exact_addon.dylib"
[[ -s "$BUILT" ]]
file "$BUILT" | grep -q 'Mach-O 64-bit dynamically linked shared library arm64'

# The published artifact stays untouched until a candidate passes the exact parser test. Node
# loads addons only from a `.node` path, so the candidate carries that suffix.
CANDIDATE="$ROOT/.baml-${TAG}.candidate.node"
rm -f -- "$CANDIDATE"
install -m 755 "$BUILT" "$CANDIDATE"
cmp --silent "$BUILT" "$CANDIDATE"
BAML_ADDON_PATH="$CANDIDATE" node "$ROOT/test-exact-addon.js"
actual_sha=$(shasum -a 256 "$CANDIDATE" | awk '{print $1}')
mv -f -- "$CANDIDATE" "$ARTIFACT"
CANDIDATE=
stat -f 'bytes=%z artifact=%N' "$ARTIFACT"
echo "$actual_sha  $(basename "$ARTIFACT")"
if [[ "$actual_sha" != "$PUBLISHED_SHA256" ]]; then
  echo "Note: digest differs from the published $PUBLISHED_SHA256." >&2
  echo "Mach-O release builds embed the checkout path, so any other build location or toolchain" >&2
  echo "yields another digest. Record this digest wherever the addon is loaded from." >&2
fi
