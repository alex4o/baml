#!/data/data/com.termux/files/usr/bin/bash
set -Eeuo pipefail

COMMIT=da2a673b52dceea8bc592462ab3b0ba2d965f65e
TAG=0.225.0
EXPECTED_SHA256=fd9c68974a9129b0fec1e895cbc2a6af282d22cc1c045cf3cd5291b7073bfc44
EXPECTED_RUSTC_RELEASE=1.97.1
EXPECTED_RUSTC_COMMIT=8bab26f4f68e0e26f0bb7960be334d5b520ea452
EXPECTED_CARGO_RELEASE=1.97.1
EXPECTED_CARGO_COMMIT=c980f4866141969fab6254a680546a277789d6f0
EXPECTED_RUST_HOST=aarch64-linux-android
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
CHECKOUT="$ROOT/upstream-baml"
TARGET="$ROOT/target"
ADDON_SRC="$ROOT/exact-addon-src"
ARTIFACT="$ROOT/baml-0.225.0.android-arm64.node"
PATCH="$ROOT/upstream-workspace-sparse.patch"
MONITOR_LOG="$ROOT/build-termux-monitor.log"
MIN_FREE_KB=${MIN_FREE_KB:-512000}
BUILD_PID=
MONITOR_PID=
CANDIDATE=

case "$CHECKOUT $TARGET" in
  "$ROOT"/*" $ROOT"/*) ;;
  *) echo "Refusing unsafe cleanup paths" >&2; exit 1 ;;
esac

cleanup() {
  local status=$?
  if [[ -n "${MONITOR_PID:-}" ]]; then kill "$MONITOR_PID" 2>/dev/null || true; wait "$MONITOR_PID" 2>/dev/null || true; fi
  if [[ -n "${BUILD_PID:-}" ]] && kill -0 "$BUILD_PID" 2>/dev/null; then kill "$BUILD_PID" 2>/dev/null || true; wait "$BUILD_PID" 2>/dev/null || true; fi
  if [[ -n "${CANDIDATE:-}" ]]; then
    case "$CANDIDATE" in "$ROOT"/.baml-*.candidate.*) rm -f -- "$CANDIDATE" ;; *) echo "Refusing unsafe candidate cleanup: $CANDIDATE" >&2; status=1 ;; esac
  fi
  if [[ "${KEEP_BUILD_DIRS:-0}" != 1 ]]; then rm -rf -- "$TARGET" "$CHECKOUT"; fi
  exit "$status"
}
trap cleanup EXIT INT TERM

[[ $(uname -m) == aarch64 ]] || { echo "This build must run on AArch64" >&2; exit 1; }
[[ -d /data/data/com.termux/files/usr ]] || { echo "This script is for Termux/Android" >&2; exit 1; }
for prerequisite in git cargo rustc node readelf sha256sum awk df du date tee sleep install cmp stat mktemp grep rm mv dirname basename; do
  command -v "$prerequisite" >/dev/null || { echo "Missing prerequisite: $prerequisite" >&2; exit 1; }
done
[[ -f "$PATCH" && -f "$ADDON_SRC/Cargo.toml" && -f "$ADDON_SRC/Cargo.lock" && -f "$ROOT/test-exact-addon.js" ]] || {
  echo "Missing patch, addon source/lockfile, or exact-addon test" >&2
  exit 1
}

rustc_verbose=$(rustc --version --verbose)
cargo_verbose=$(cargo --version --verbose)
grep -qx "release: $EXPECTED_RUSTC_RELEASE" <<<"$rustc_verbose" || { echo "rustc release must be exactly $EXPECTED_RUSTC_RELEASE" >&2; exit 1; }
grep -qx "commit-hash: $EXPECTED_RUSTC_COMMIT" <<<"$rustc_verbose" || { echo "rustc commit does not match the released checksum toolchain" >&2; exit 1; }
grep -qx "host: $EXPECTED_RUST_HOST" <<<"$rustc_verbose" || { echo "rustc host must be exactly $EXPECTED_RUST_HOST" >&2; exit 1; }
grep -qx "release: $EXPECTED_CARGO_RELEASE" <<<"$cargo_verbose" || { echo "cargo release must be exactly $EXPECTED_CARGO_RELEASE" >&2; exit 1; }
grep -qx "commit-hash: $EXPECTED_CARGO_COMMIT" <<<"$cargo_verbose" || { echo "cargo commit does not match the released checksum toolchain" >&2; exit 1; }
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
[[ $(git -C "$CHECKOUT" rev-list -n1 "$TAG") == "$COMMIT" ]]
git -C "$CHECKOUT" apply --check "$PATCH"
git -C "$CHECKOUT" apply "$PATCH"

: > "$MONITOR_LOG"
(
  cd "$ADDON_SRC"
  CARGO_TARGET_DIR="$TARGET" cargo build --release --locked
) &
BUILD_PID=$!
(
  while kill -0 "$BUILD_PID" 2>/dev/null; do
    free_kb=$(df -Pk "$ROOT" | awk 'NR==2 {print $4}')
    target_kb=$(du -sk "$TARGET" 2>/dev/null | awk '{print $1+0}')
    checkout_kb=$(du -sk "$CHECKOUT" 2>/dev/null | awk '{print $1+0}')
    printf '%s free_kb=%s target_kb=%s checkout_kb=%s\n' "$(date -u +%FT%TZ)" "$free_kb" "$target_kb" "$checkout_kb" >> "$MONITOR_LOG"
    if (( free_kb < MIN_FREE_KB )); then
      echo "Free space fell below ${MIN_FREE_KB} KiB; stopping Cargo" | tee -a "$MONITOR_LOG" >&2
      kill "$BUILD_PID" 2>/dev/null || true
      exit 1
    fi
    sleep 5
  done
) &
MONITOR_PID=$!
wait "$BUILD_PID"
BUILD_PID=
kill "$MONITOR_PID" 2>/dev/null || true
wait "$MONITOR_PID" 2>/dev/null || true
MONITOR_PID=

BUILT="$TARGET/release/libbaml_exact_addon.so"
[[ -s "$BUILT" ]]
readelf -h "$BUILT" | grep -Eq '^  Class:[[:space:]]+ELF64$'
readelf -h "$BUILT" | grep -Eq '^  Type:[[:space:]]+DYN '
readelf -h "$BUILT" | grep -Eq '^  Machine:[[:space:]]+AArch64$'

# Keep the currently published binary untouched until the candidate passes
# architecture checks, the exact parser test, and the release checksum gate.
CANDIDATE=$(mktemp "$ROOT/.baml-${TAG}.candidate.XXXXXX")
install -m 755 "$BUILT" "$CANDIDATE"
cmp --silent "$BUILT" "$CANDIDATE"
BAML_ADDON_PATH="$CANDIDATE" node "$ROOT/test-exact-addon.js"
actual_sha=$(sha256sum "$CANDIDATE" | awk '{print $1}')
[[ "$actual_sha" == "$EXPECTED_SHA256" ]] || {
  echo "Candidate SHA-256 mismatch: expected $EXPECTED_SHA256, got $actual_sha; published artifact was not changed" >&2
  exit 1
}
stat -c 'bytes=%s candidate=%n' "$CANDIDATE"
mv -f -- "$CANDIDATE" "$ARTIFACT"
CANDIDATE=
[[ $(sha256sum "$ARTIFACT" | awk '{print $1}') == "$EXPECTED_SHA256" ]]
echo "$EXPECTED_SHA256  $(basename "$ARTIFACT")"
