#!/usr/bin/env bash
# init-product.sh: stamp a new Tier-2 product hub (product-<name>-home) from sdd-factory-core.
#
# Usage: init-product.sh <name> [--org ORG] [--version vX.Y.Z | --from-worktree [--version V]] [--dest DIR]
#
#   <name>           product name, lowercase kebab-case (e.g. demo -> product-demo-home)
#   --org ORG        GitHub owner of the product repos (default: placeholder "your-org")
#   --version V      core tag to stamp from (default: latest vX.Y.Z tag in this checkout)
#   --from-worktree  stamp from this checkout's files instead of a tag (development only);
#                    --version then only sets the pin (default v0.0.0-dev)
#   --dest DIR       target directory (default: ./product-<name>-home). It may already be an
#                    empty git clone; any other existing content is refused.
#
# Exit codes: 0 stamped and compliant, 1 stamped but the linter failed, 2 usage or environment error.
set -euo pipefail

CORE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=schemas/patterns.env source-path=SCRIPTDIR/..
source "$CORE_DIR/schemas/patterns.env"

usage() { sed -n '2,15p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }
die() { echo "init-product: $*" >&2; exit 2; }

name="" org="your-org" version="" dest="" worktree=false
while (($#)); do
  case "$1" in
    --org) org="${2:?--org needs a value}"; shift 2 ;;
    --version) version="${2:?--version needs a value}"; shift 2 ;;
    --dest) dest="${2:?--dest needs a value}"; shift 2 ;;
    --from-worktree) worktree=true; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) usage >&2; die "unknown option $1" ;;
    *) [[ -z "$name" ]] || die "only one product name allowed"; name="$1"; shift ;;
  esac
done

[[ -n "$name" ]] || { usage >&2; die "missing <name>"; }
[[ "$name" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] || die "name must be lowercase kebab-case: $name"
[[ "$org" =~ ^[A-Za-z0-9][A-Za-z0-9-]*$ ]] || die "invalid --org: $org"
dest="${dest:-./product-$name-home}"

src_core="$CORE_DIR"
tmp=""
cleanup() { if [[ -n "$tmp" ]]; then rm -rf "$tmp"; fi; }
trap cleanup EXIT

if $worktree; then
  version="${version:-v0.0.0-dev}"
else
  if [[ -z "$version" ]]; then
    version="$(git -C "$CORE_DIR" tag --list 'v*' --sort=-v:refname | grep -E "$SEMVER_TAG_RE" | head -n1 || true)"
    [[ -n "$version" ]] || die "no vX.Y.Z tag in $CORE_DIR; pass --version or --from-worktree"
  fi
  git -C "$CORE_DIR" rev-parse -q --verify "refs/tags/$version" >/dev/null \
    || die "tag $version not found in $CORE_DIR (git fetch --tags?)"
  tmp="$(mktemp -d)"
  git -C "$CORE_DIR" archive "$version" | tar -x -C "$tmp"
  src_core="$tmp"
fi
[[ "$version" =~ $SEMVER_TAG_RE ]] || die "version must look like vX.Y.Z: $version"

if [[ -e "$dest" ]]; then
  [[ -d "$dest" ]] || die "$dest exists and is not a directory"
  extra="$(find "$dest" -mindepth 1 -maxdepth 1 ! -name .git | head -n1)"
  [[ -z "$extra" ]] || die "$dest is not empty (found $(basename "$extra")); refusing to overwrite"
fi

"$src_core/scripts/lib/stamp.sh" hub "$src_core" "$dest" "$name" "$org" "$version"
[[ -d "$dest/.git" ]] || git -C "$dest" init -q -b main

echo "Stamped product-$name-home from sdd-factory-core $version into $dest"
if "$CORE_DIR/scripts/check-factory-compliance.sh" "$dest" --tier hub; then
  cat <<EOF

Next steps:
  1. Fill in constitution.md, README.md (mission) and docs/architecture.md.
  2. List service repos in workspace.yaml, then run ./scripts/sync-workspace.sh.
  3. Commit and push.
EOF
else
  echo "init-product: stamped, but the compliance linter reported problems (see above)" >&2
  exit 1
fi
