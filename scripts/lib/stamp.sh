#!/usr/bin/env bash
# stamp.sh: copy a tier template into DEST and fill its placeholders.
# Shared by scripts/init-product.sh, scripts/onboard-service.sh and the tests.
#
# Usage: stamp.sh hub|spoke CORE_DIR DEST PRODUCT ORG VERSION [SERVICE]
#   CORE_DIR  a checkout (or archive) of sdd-factory-core at VERSION
#   DEST      target directory; created if missing
#
# Product-owned files that already exist in DEST (constitution.md, README.md, ...) are kept.
set -euo pipefail

tier="$1" core="$2" dest="$3" product="$4" org="$5" version="$6" service="${7:-}"
case "$tier" in
  hub) src="$core/templates/product-home" ;;
  spoke) src="$core/templates/service-spoke"; [[ -n "$service" ]] || { echo "stamp.sh: spoke needs SERVICE" >&2; exit 2; } ;;
  *) echo "stamp.sh: tier must be hub or spoke" >&2; exit 2 ;;
esac

mkdir -p "$dest"
# Copy without overwriting existing files (keeps product-owned content on re-runs).
# (cp -n is not portable between GNU and BSD, so walk the tree.)
while IFS= read -r rel; do
  rel="${rel#./}"
  if [[ -d "$src/$rel" ]]; then mkdir -p "$dest/$rel"
  elif [[ ! -e "$dest/$rel" ]]; then cp -p "$src/$rel" "$dest/$rel"
  fi
done < <(cd "$src" && find . -mindepth 1 | sort)

copy_skill() {  # copy_skill NAME -> .agents/skills/NAME and the .claude/skills mirror
  local name="$1" d
  for d in .agents/skills .claude/skills; do
    mkdir -p "$dest/$d/$name"
    cp -a "$core/skills/$name/." "$dest/$d/$name/"
  done
}

if [[ "$tier" == hub ]]; then
  [[ -f "$dest/constitution.md" ]] || cp "$dest/constitution.template.md" "$dest/constitution.md"
  mkdir -p "$dest/specs"
  for s in "$core"/skills/*/; do copy_skill "$(basename "$s")"; done
else
  c="$dest/.specify/memory/constitution.md"
  [[ -f "$c" ]] || cp "$dest/.specify/memory/constitution.template.md" "$c"
  copy_skill implement-sdd-issue
fi

find "$dest" -name .gitkeep -not -path '*/.git/*' -delete
printf '%s\n' "$version" > "$dest/.factory-version"

esc() { printf '%s' "$1" | sed -e 's/[\/&|]/\\&/g'; }
# Only touch files that came from the template, never the service's own code.
targets=()
while IFS= read -r rel; do targets+=("$dest/${rel#./}"); done < <(cd "$src" && find . -type f -not -name .gitkeep)
targets+=("$dest/constitution.md" "$dest/.specify/memory/constitution.md")
for f in "${targets[@]}"; do
  if [[ ! -f "$f" ]] || ! grep -qE '\{\{[A-Z_]+\}\}' "$f"; then continue; fi
  sed -i.bak -e "s|{{PRODUCT_NAME}}|$(esc "$product")|g" -e "s|{{ORG}}|$(esc "$org")|g" \
    -e "s|{{FACTORY_VERSION}}|$(esc "$version")|g" -e "s|{{SERVICE_NAME}}|$(esc "$service")|g" "$f"
  rm -f "$f.bak"
done
# Skill scripts must stay executable after copying.
find "$dest/.agents/skills" "$dest/.claude/skills" -name '*.sh' -exec chmod +x {} +
