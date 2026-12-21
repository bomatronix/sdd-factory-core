#!/usr/bin/env bash
# onboard-service.sh: add the Tier-3 spoke layout to a service repository.
#
# Usage: onboard-service.sh <service-dir> --product NAME [--org ORG] [--service NAME]
#                           [--version vX.Y.Z | --from-worktree [--version V]]
#
#   <service-dir>    an existing checkout of the service repo (may already contain code)
#   --product NAME   product hub name (the hub repo is <org>/product-<NAME>-home)
#   --service NAME   service name used in templates (default: basename of <service-dir>)
#   --org, --version, --from-worktree: as in init-product.sh
#
# Files the template would overwrite are refused, so existing code and docs are never replaced.
# Exit codes: 0 onboarded and compliant, 1 onboarded but the linter failed, 2 usage or conflict.
set -euo pipefail

CORE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=schemas/patterns.env source-path=SCRIPTDIR/..
source "$CORE_DIR/schemas/patterns.env"

usage() { sed -n '2,14p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }
die() { echo "onboard-service: $*" >&2; exit 2; }

dir="" product="" org="your-org" service="" version="" worktree=false
while (($#)); do
  case "$1" in
    --product) product="${2:?}"; shift 2 ;;
    --org) org="${2:?}"; shift 2 ;;
    --service) service="${2:?}"; shift 2 ;;
    --version) version="${2:?}"; shift 2 ;;
    --from-worktree) worktree=true; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) usage >&2; die "unknown option $1" ;;
    *) [[ -z "$dir" ]] || die "only one service dir allowed"; dir="$1"; shift ;;
  esac
done
[[ -n "$dir" && -d "$dir" ]] || { usage >&2; die "missing or non-existent <service-dir>"; }
[[ -n "$product" ]] || die "--product is required"
service="${service:-$(basename "$(cd "$dir" && pwd)")}"
for v in "$product" "$service"; do
  [[ "$v" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] || die "names must be lowercase kebab-case: $v"
done

src_core="$CORE_DIR" tmp=""
cleanup() { if [[ -n "$tmp" ]]; then rm -rf "$tmp"; fi; }
trap cleanup EXIT
if $worktree; then
  version="${version:-v0.0.0-dev}"
else
  if [[ -z "$version" ]]; then
    version="$(git -C "$CORE_DIR" tag --list 'v*' --sort=-v:refname | grep -E "$SEMVER_TAG_RE" | head -n1 || true)"
    [[ -n "$version" ]] || die "no vX.Y.Z tag in $CORE_DIR; pass --version or --from-worktree"
  fi
  git -C "$CORE_DIR" rev-parse -q --verify "refs/tags/$version" >/dev/null || die "tag $version not found"
  tmp="$(mktemp -d)"
  git -C "$CORE_DIR" archive "$version" | tar -x -C "$tmp"
  src_core="$tmp"
fi
[[ "$version" =~ $SEMVER_TAG_RE ]] || die "version must look like vX.Y.Z: $version"

conflicts=()
while IFS= read -r rel; do
  rel="${rel#./}"
  [[ "$rel" == *.gitkeep || "$rel" == .factory-version ]] && continue
  [[ -e "$dir/$rel" ]] && conflicts+=("$rel")
done < <(cd "$src_core/templates/service-spoke" && find . -type f)
if ((${#conflicts[@]})); then
  printf 'onboard-service: these files already exist and would be replaced:\n' >&2
  printf '  %s\n' "${conflicts[@]}" >&2
  die "move or merge them by hand, then re-run"
fi

"$src_core/scripts/lib/stamp.sh" spoke "$src_core" "$dir" "$product" "$org" "$version" "$service"
echo "Onboarded $service as a spoke of product-$product-home ($version)"
if "$CORE_DIR/scripts/check-factory-compliance.sh" "$dir" --tier spoke; then
  echo
  echo "Next: fill in .specify/memory/constitution.md (tech stack and the cli-gates block), then commit."
else
  echo "onboard-service: onboarded, but the compliance linter reported problems (see above)" >&2
  exit 1
fi
