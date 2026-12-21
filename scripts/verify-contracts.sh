#!/usr/bin/env bash
# verify-contracts.sh: lint the locked interface contracts of a product hub.
#
# Usage: verify-contracts.sh [HUB_DIR] [--base REF]
#
# Checks every file under specs/<feature-id>/contracts/ (specs/_template is skipped):
#   OpenAPI (a YAML/JSON file with a top-level `openapi` key)   -> redocly lint
#   JSON Schema (a .json/.yaml file with a top-level `$schema`)  -> meta-schema validation
#   Protobuf (*.proto)                                           -> buf lint, plus buf breaking vs --base
#   Anything else                                                -> error (contracts must be machine-checkable)
# With --base REF it also enforces the contract lock: a spec whose status at REF was ready-for-issues or later
# may not change its contracts/ unless the same change moves the spec back to `draft`.
#
# Tools: python3 with PyYAML and jsonschema; REDOCLY_CMD (default: npx --yes @redocly/cli@2.97.0 lint) when
# OpenAPI files exist; BUF_CMD (default: buf) when .proto files exist.
# Inside GitHub Actions, errors are printed as ::error annotations on the offending file.
# Exit codes: 0 all checks pass, 1 a check failed, 2 usage or environment error.
set -euo pipefail

if ((BASH_VERSINFO[0] < 4)); then
  echo "ERROR: bash 4+ required (found $BASH_VERSION). On macOS: brew install bash" >&2
  exit 2
fi

CORE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$CORE_DIR/scripts/lib/contracts.py"
REDOCLY_CMD="${REDOCLY_CMD:-npx --yes @redocly/cli@2.97.0 lint}"
BUF_CMD="${BUF_CMD:-buf}"
export REDOCLY_TELEMETRY=off

usage() { sed -n '2,19p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

hub="."
base=""
while (($#)); do
  case "$1" in
    --base) base="${2:-}"; [[ -n "$base" ]] || { echo "ERROR: --base needs a ref" >&2; exit 2; }; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "ERROR: unknown option $1" >&2; usage >&2; exit 2 ;;
    *) hub="$1"; shift ;;
  esac
done

[[ -d "$hub/specs" ]] || { echo "ERROR: $hub has no specs/ folder; is it a product hub?" >&2; exit 2; }
hub="$(cd "$hub" && pwd)"
python3 -I -c 'import yaml, jsonschema' 2>/dev/null || {
  echo "ERROR: python3 needs PyYAML and jsonschema (pip install pyyaml jsonschema)" >&2; exit 2; }
if [[ -n "$base" ]] && ! git -C "$hub" rev-parse --verify -q "$base^{commit}" >/dev/null; then
  echo "ERROR: base ref $base not found in $hub (fetch full history, e.g. fetch-depth: 0)" >&2
  exit 2
fi

failed=0
fail() {  # fail FILE MESSAGE
  failed=1
  if [[ "${GITHUB_ACTIONS:-}" == true ]]; then
    echo "::error file=$1,title=verify-contracts::$2"
  else
    echo "FAIL $1: $2"
  fi
}

cd "$hub"
# classify prints "<kind>\t<path>" for each contract file; kind is openapi, jsonschema, proto or unknown.
mapfile -t entries < <(python3 -I "$HELPER" classify .)
if ((${#entries[@]} == 0)); then
  echo "No contract files under specs/*/contracts/; nothing to lint."
fi

openapi=() schemas=() protos=()
for e in "${entries[@]}"; do
  kind="${e%%$'\t'*}" path="${e#*$'\t'}"
  case "$kind" in
    openapi) openapi+=("$path") ;;
    jsonschema) schemas+=("$path") ;;
    proto) protos+=("$path") ;;
    *) fail "$path" "not a recognised contract (OpenAPI, JSON Schema with \$schema, or .proto)" ;;
  esac
done

# JSON Schema: each file must be a valid schema for the draft it declares.
for f in "${schemas[@]}"; do
  if msg="$(python3 -I "$HELPER" check-schema "$f" 2>&1)"; then
    echo "PASS jsonschema $f"
  else
    fail "$f" "invalid JSON Schema: ${msg//$'\n'/ }"
  fi
done

# OpenAPI: redocly's recommended rules. In Actions, redocly writes its own annotations.
if ((${#openapi[@]})); then
  fmt=stylish
  [[ "${GITHUB_ACTIONS:-}" == true ]] && fmt=github-actions
  read -r -a redocly <<<"$REDOCLY_CMD"
  if "${redocly[@]}" --format="$fmt" "${openapi[@]}"; then
    echo "PASS openapi ${#openapi[@]} file(s)"
  else
    rc=$?
    ((rc == 127)) && { echo "ERROR: redocly not runnable ($REDOCLY_CMD)" >&2; exit 2; }
    failed=1
    echo "FAIL openapi: redocly lint reported errors"
  fi
fi

# Protobuf: lint each contracts folder; on a PR or push, also check breaking changes against the base.
if ((${#protos[@]})); then
  read -r -a buf <<<"$BUF_CMD"
  command -v "${buf[0]}" >/dev/null || { echo "ERROR: buf not found ($BUF_CMD); see https://buf.build/docs/installation" >&2; exit 2; }
  mapfile -t proto_dirs < <(printf '%s\n' "${protos[@]}" | xargs -n1 dirname | sort -u)
  for d in "${proto_dirs[@]}"; do
    if "${buf[@]}" lint "$d"; then echo "PASS proto lint $d"; else fail "$d" "buf lint failed"; fi
    if [[ -n "$base" ]] && git cat-file -e "$base:$d" 2>/dev/null; then
      if "${buf[@]}" breaking "$d" --against ".git#ref=$base,subdir=$d"; then
        echo "PASS proto breaking $d"
      else
        fail "$d" "breaking change against $base"
      fi
    fi
  done
fi

# Contract lock.
if [[ -n "$base" ]]; then
  while IFS=$'\t' read -r status path msg; do
    case "$status" in
      PASS) echo "PASS lock $path" ;;
      FAIL) fail "$path" "$msg" ;;
    esac
  done < <(python3 -I "$HELPER" lock . "$base")
fi

if ((failed)); then
  echo "verify-contracts: FAILED"
  exit 1
fi
echo "verify-contracts: OK"
