#!/usr/bin/env bash
#
# tool/gen_l10n.sh - per-feature localization generator (EN/AR).
#
# For every feature that has lib/features/<feature>/l10n/<feature>_en.arb it:
#   1. validates <feature>_en.arb vs <feature>_ar.arb
#      (same keys in both, every key has an @key description)
#   2. runs ONE `flutter gen-l10n` for that feature  ->  <Feature>L10n
#   3. writes the context.<feature>L10n extension
# Then it rebuilds the delegate registry (l10n.dart) for all generated features.
#
# Everything it writes is generated. Never hand-edit it; re-run this script.

set -euo pipefail

usage() {
  cat <<'EOF'
Usage: tool/gen_l10n.sh [options] [feature ...]

  (no feature)   process every feature that has l10n/<feature>_en.arb
  feature ...    process only the named features (registry is still rebuilt)

Options:
  --check        validate ARB files only, generate nothing
  --no-check     skip validation, just generate
  -h, --help     show this help

Environment:
  FLUTTER        flutter command (default: flutter; e.g. FLUTTER="fvm flutter")
  L10N_REGISTRY  registry file path (default: lib/core/l10n/l10n.dart)

Examples:
  tool/gen_l10n.sh                # everything
  tool/gen_l10n.sh auth           # only the auth feature
  tool/gen_l10n.sh --check chat   # validate chat ARBs, don't generate
EOF
}

# ---------------------------------------------------------------- setup
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

FLUTTER="${FLUTTER:-flutter}"
REGISTRY="${L10N_REGISTRY:-lib/core/l10n/l10n.dart}"
FEATURES_DIR="lib/features"

CHECK_ONLY=0
DO_CHECK=1
NAMES=()
for arg in "$@"; do
  case "$arg" in
  -h | --help)
    usage
    exit 0
    ;;
  --check) CHECK_ONLY=1 ;;
  --no-check) DO_CHECK=0 ;;
  -*)
    echo "Unknown option: $arg" >&2
    usage >&2
    exit 2
    ;;
  *) NAMES+=("$arg") ;;
  esac
done

PKG="$(sed -n 's/^name:[[:space:]]*\([A-Za-z0-9_]*\).*/\1/p' pubspec.yaml 2>/dev/null | head -n1)"
if [ -z "$PKG" ]; then
  echo "Could not read the package name from pubspec.yaml (run from the repo)." >&2
  exit 1
fi

PY=""
if [ "$DO_CHECK" -eq 1 ]; then
  PY="$(command -v python3 || command -v python || true)"
  if [ -z "$PY" ]; then
    echo "warning: python not found, skipping ARB validation (use --no-check to silence)" >&2
  fi
fi

# ---------------------------------------------------------------- helpers
pascal() {
  awk -F_ '{ for (i = 1; i <= NF; i++) printf "%s%s", toupper(substr($i,1,1)), substr($i,2) }' <<<"$1"
}

camel() {
  local p
  p="$(pascal "$1")"
  printf '%s%s' "$(printf '%s' "${p:0:1}" | tr '[:upper:]' '[:lower:]')" "${p:1}"
}

# Write stdin to $1 only if the content changed (keeps diffs and timestamps quiet).
write_if_changed() {
  local dest="$1" tmp
  tmp="$(mktemp)"
  cat >"$tmp"
  if [ -f "$dest" ] && cmp -s "$tmp" "$dest"; then
    rm -f "$tmp"
  else
    mkdir -p "$(dirname "$dest")"
    mv "$tmp" "$dest"
    echo "  wrote $dest"
  fi
}

# Every feature that has an EN template, sorted (stable output).
all_features() {
  local d f
  for d in "$FEATURES_DIR"/*/; do
    [ -d "$d" ] || continue
    f="$(basename "$d")"
    if [ -f "$d/l10n/${f}_en.arb" ]; then
      echo "$f"
    fi
  done | LC_ALL=C sort
}

validate_feature() {
  local f="$1" dir="$FEATURES_DIR/$1/l10n"
  [ -f "$dir/${f}_en.arb" ] || {
    echo "  [$f] missing ${f}_en.arb" >&2
    return 1
  }
  [ -f "$dir/${f}_ar.arb" ] || {
    echo "  [$f] missing ${f}_ar.arb" >&2
    return 1
  }
  [ -n "$PY" ] || return 0
  "$PY" - "$dir/${f}_en.arb" "$dir/${f}_ar.arb" <<'PY' || {
import json, sys

def load(path):
    try:
        with open(path, encoding="utf-8") as fh:
            return json.load(fh)
    except Exception as exc:
        print(f"    cannot parse {path}: {exc}")
        sys.exit(1)

en, ar = load(sys.argv[1]), load(sys.argv[2])
keys = lambda d: {k for k in d if not k.startswith("@")}

def has_desc(d, k):
    meta = d.get("@" + k)
    return isinstance(meta, dict) and bool(str(meta.get("description", "")).strip())

ke, ka = keys(en), keys(ar)
errors = []
errors += [f'key "{k}" missing in AR' for k in sorted(ke - ka)]
errors += [f'key "{k}" missing in EN' for k in sorted(ka - ke)]
errors += [f'key "{k}" has no @{k} description in EN' for k in sorted(ke) if not has_desc(en, k)]
errors += [f'key "{k}" has no @{k} description in AR' for k in sorted(ka) if not has_desc(ar, k)]
for e in errors:
    print("    " + e)
sys.exit(1 if errors else 0)
PY
    echo "  [$f] ARB validation failed (see above)" >&2
    return 1
  }
}

generate_feature() {
  local f="$1" P C out
  P="$(pascal "$f")"
  C="$(camel "$f")"
  out="$FEATURES_DIR/$f/l10n/generated"
  mkdir -p "$out"

  # shellcheck disable=SC2086  # $FLUTTER may be several words (e.g. "fvm flutter")
  $FLUTTER gen-l10n \
    --arb-dir="$FEATURES_DIR/$f/l10n" \
    --output-dir="$out" \
    --template-arb-file="${f}_en.arb" \
    --output-localization-file="${f}_l10n.dart" \
    --output-class="${P}L10n" \
    --no-nullable-getter

  write_if_changed "$out/${f}_l10n_extension.dart" <<EOF
// GENERATED by tool/gen_l10n.sh. DO NOT EDIT BY HAND.
import 'package:flutter/widgets.dart';

import '${f}_l10n.dart';

extension ${P}L10nContext on BuildContext {
  ${P}L10n get ${C}L10n => ${P}L10n.of(this);
}
EOF
}

build_registry() {
  local f list=()
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if [ -f "$FEATURES_DIR/$f/l10n/generated/${f}_l10n.dart" ]; then
      list+=("$f")
    fi
  done < <(all_features)

  {
    echo "// GENERATED by tool/gen_l10n.sh. DO NOT EDIT BY HAND."
    echo "// On a merge conflict, re-run tool/gen_l10n.sh instead of resolving by hand."
    echo "// ignore_for_file: type=lint"
    echo
    echo "import 'package:flutter/widgets.dart';"
    echo
    if [ "${#list[@]}" -gt 0 ]; then
      for f in "${list[@]}"; do
        echo "import 'package:$PKG/features/$f/l10n/generated/${f}_l10n.dart';"
      done
      echo
    fi
    echo "/// Localization delegates of every feature (sorted by feature name)."
    echo "/// Spread into MaterialApp.localizationsDelegates."
    echo "const List<LocalizationsDelegate<dynamic>> featureL10nDelegates = ["
    if [ "${#list[@]}" -gt 0 ]; then
      for f in "${list[@]}"; do
        echo "  $(pascal "$f")L10n.delegate,"
      done
    fi
    echo "];"
  } | write_if_changed "$REGISTRY"
}

# ---------------------------------------------------------------- main
TARGETS=()
if [ "${#NAMES[@]}" -eq 0 ]; then
  while IFS= read -r f; do
    [ -n "$f" ] && TARGETS+=("$f")
  done < <(all_features)
else
  for n in "${NAMES[@]}"; do
    if ! [[ "$n" =~ ^[a-z][a-z0-9_]*$ ]]; then
      echo "Invalid feature name: $n (use snake_case)" >&2
      exit 2
    fi
    if [ ! -f "$FEATURES_DIR/$n/l10n/${n}_en.arb" ]; then
      echo "Feature '$n' has no $FEATURES_DIR/$n/l10n/${n}_en.arb" >&2
      exit 2
    fi
    TARGETS+=("$n")
  done
fi

if [ "${#TARGETS[@]}" -eq 0 ]; then
  echo "No features with l10n found under $FEATURES_DIR/*/l10n/<feature>_en.arb"
  [ "$CHECK_ONLY" -eq 1 ] || build_registry
  exit 0
fi

# 1) validate everything first, so a bad ARB never leaves a half-generated tree
if [ "$DO_CHECK" -eq 1 ]; then
  echo "Validating: ${TARGETS[*]}"
  failed=0
  for f in "${TARGETS[@]}"; do
    validate_feature "$f" || failed=1
  done
  if [ "$failed" -ne 0 ]; then
    echo "Fix the ARB files above, then re-run." >&2
    exit 1
  fi
fi

if [ "$CHECK_ONLY" -eq 1 ]; then
  echo "OK: ARB files are valid."
  exit 0
fi

# 2) generate, one flutter gen-l10n run per feature
if ! command -v "${FLUTTER%% *}" >/dev/null 2>&1; then
  echo "'${FLUTTER%% *}' not found. Set FLUTTER, e.g. FLUTTER=\"fvm flutter\"." >&2
  exit 1
fi

for f in "${TARGETS[@]}"; do
  echo "Generating: $f -> $(pascal "$f")L10n"
  generate_feature "$f"
done

# 3) registry for all generated features
build_registry
echo "Done."
