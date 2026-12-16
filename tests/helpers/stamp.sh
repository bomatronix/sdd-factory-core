#!/usr/bin/env bash
# Test helper: stamp a template into DEST the way init-product.sh (SF-007) will.
# Usage: stamp.sh hub|spoke DEST PRODUCT ORG VERSION [SERVICE]
set -euo pipefail
tier="$1" dest="$2" product="$3" org="$4" version="$5" service="${6:-demo-service}"
core="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
case "$tier" in
  hub) src="$core/templates/product-home" ;;
  spoke) src="$core/templates/service-spoke" ;;
  *) echo "tier must be hub or spoke" >&2; exit 2 ;;
esac
mkdir -p "$dest"
cp -a "$src/." "$dest/"
if [[ "$tier" == hub ]]; then
  cp "$dest/constitution.template.md" "$dest/constitution.md"
  mkdir -p "$dest/specs"
  cp -a "$core/skills/." "$dest/.agents/skills/"
  cp -a "$core/skills/." "$dest/.claude/skills/"
else
  cp "$dest/.specify/memory/constitution.template.md" "$dest/.specify/memory/constitution.md"
  mkdir -p "$dest/.claude/skills/implement-sdd-issue"
  cp "$core/skills/implement-sdd-issue/SKILL.md" "$dest/.agents/skills/implement-sdd-issue/SKILL.md"
  cp "$core/skills/implement-sdd-issue/SKILL.md" "$dest/.claude/skills/implement-sdd-issue/SKILL.md"
fi
find "$dest" -name .gitkeep -delete
grep -rlIE '\{\{[A-Z_]+\}\}' "$dest" | while IFS= read -r f; do
  sed -i.bak -e "s/{{PRODUCT_NAME}}/$product/g" -e "s/{{ORG}}/$org/g" \
    -e "s/{{FACTORY_VERSION}}/$version/g" -e "s/{{SERVICE_NAME}}/$service/g" "$f"
  rm -f "$f.bak"
done
