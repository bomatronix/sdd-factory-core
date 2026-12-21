#!/usr/bin/env bash
# run-local-factory.sh: run a coding agent on one feature in one spoke, on this machine, with no CI.
# Managed by sdd-factory-core. Change it there, not here.
#
# Usage: ./scripts/run-local-factory.sh <feature-id> <service> [claude|codex|opencode] [--dry-run]
#
# Checks that specs/<feature-id>/ is committed and not a draft, switches repos/<service> to
# feat/<feature-id>, then starts the agent headless with FACTORY_MODE=local and the
# implement-sdd-issue skill. The agent commits on the branch; nothing is pushed.
#
# Environment:
#   FACTORY_AGENT_CMD   run this command instead of a known agent (gets the prompt as its last argument)
#   FACTORY_AGENT_ARGS  extra arguments appended to the agent command
#
# Exit codes: 0 agent finished and left a commit, 1 agent failed or left no commit,
#             2 usage, precondition or environment error.
set -euo pipefail

if ((BASH_VERSINFO[0] < 4)); then
  echo "ERROR: bash 4+ required (found $BASH_VERSION). On macOS: brew install bash" >&2
  exit 2
fi

HUB="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
AGENTS=(claude codex opencode)
usage() { sed -n '2,17p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }
die() { echo "run-local-factory: $*" >&2; exit 2; }

dry=false args=()
while (($#)); do
  case "$1" in
    --dry-run) dry=true; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) usage >&2; die "unknown option $1" ;;
    *) args+=("$1"); shift ;;
  esac
done
((${#args[@]} >= 2 && ${#args[@]} <= 3)) || { usage >&2; die "expected <feature-id> <service> [agent]"; }
feature="${args[0]}" service="${args[1]}" agent="${args[2]:-claude}"

known=false
for a in "${AGENTS[@]}"; do [[ "$a" == "$agent" ]] && known=true; done
if ! $known && [[ -z "${FACTORY_AGENT_CMD:-}" ]]; then
  die "unknown agent '$agent'. Supported: ${AGENTS[*]} (or set FACTORY_AGENT_CMD)"
fi

command -v python3 >/dev/null || die "python3 not found"
python3 -I -c 'import yaml' 2>/dev/null || die "python3 needs PyYAML (pip install pyyaml)"

spec_dir="$HUB/specs/$feature"
[[ -f "$spec_dir/spec.md" ]] || die "no spec at specs/$feature/spec.md"

# Read status, limits and affected repos from the spec frontmatter.
read -r status minutes retries affected < <(python3 -I - "$spec_dir/spec.md" <<'PY'
import sys, yaml
text = open(sys.argv[1]).read()
if not text.startswith("---"):
    sys.exit("spec.md has no frontmatter")
fm = yaml.safe_load(text.split("---", 2)[1]) or {}
print(fm.get("status", ""), fm.get("max_agent_minutes", 60), fm.get("max_ci_retries", 3),
      ",".join(fm.get("affected_repos") or []) or "-")
PY
) || die "could not read specs/$feature/spec.md frontmatter"

case "$status" in
  verified|ready-for-issues|in-progress) ;;
  draft) die "spec status is 'draft'; a human must verify it before agents implement it" ;;
  *) die "spec status is '$status'; only verified, ready-for-issues or in-progress specs can run" ;;
esac
if [[ ",$affected," != *",$service,"* ]]; then
  die "'$service' is not in affected_repos ($affected) of $feature"
fi

[[ -z "$(git -C "$HUB" status --porcelain -- "specs/$feature")" ]] \
  || die "specs/$feature has uncommitted changes; commit them so Hub-Spec-SHA points at what the agent reads"
hub_sha="$(git -C "$HUB" rev-parse HEAD)"
if upstream="$(git -C "$HUB" rev-parse -q --verify '@{u}' 2>/dev/null)" && [[ "$upstream" != "$hub_sha" ]]; then
  echo "warning: hub HEAD $hub_sha is not pushed; cloud reviewers will not see this SHA" >&2
fi

spoke="$HUB/repos/$service"
[[ -d "$spoke/.git" ]] || die "repos/$service not found; run ./scripts/sync-workspace.sh first"
[[ -d "$spoke/.specify" ]] || die "repos/$service is not onboarded (no .specify/)"
[[ -f "$spoke/.agents/skills/implement-sdd-issue/SKILL.md" ]] || die "repos/$service lacks the implement-sdd-issue skill; run sync-workspace.sh"
[[ -z "$(git -C "$spoke" status --porcelain)" ]] || die "repos/$service has uncommitted changes; commit or stash them first"

branch="feat/$feature"
base="$(git -C "$spoke" rev-parse HEAD)"
if git -C "$spoke" rev-parse -q --verify "refs/heads/$branch" >/dev/null; then
  base="$(git -C "$spoke" rev-parse "$branch")"
  if $dry; then echo "Would resume on existing branch $branch"
  else git -C "$spoke" switch --quiet "$branch"; echo "Resuming on existing branch $branch"; fi
else
  if $dry; then echo "Would create branch $branch in repos/$service"
  else git -C "$spoke" switch --quiet -c "$branch"; echo "Created branch $branch in repos/$service"; fi
fi

prompt="Follow the skill .agents/skills/implement-sdd-issue/SKILL.md exactly, step by step.
Feature-ID: $feature
Hub-Spec-SHA: $hub_sha
Hub spec folder (read-only): $spec_dir (spec.md, plan.md, validation.md, contracts/)
Global constitution (read-only): $HUB/constitution.md
Local constitution: .specify/memory/constitution.md
Mode: local (FACTORY_MODE=local). Commit on branch $branch. Do not push and do not open a pull request.
max_ci_retries: $retries. Stop and write the blocker as the skill describes if gates still fail after that."

# The prompt goes last for every agent except claude, where it must follow -p directly
# (--add-dir is variadic and would swallow a trailing prompt).
cmd=() prompt_last=true
if [[ -n "${FACTORY_AGENT_CMD:-}" ]]; then
  read -r -a cmd <<< "$FACTORY_AGENT_CMD"
else
  case "$agent" in
    claude) cmd=(claude -p "$prompt" --permission-mode acceptEdits --allowedTools Bash --add-dir "$HUB"); prompt_last=false ;;
    codex) cmd=(codex exec --sandbox workspace-write --cd "$spoke") ;;
    opencode) cmd=(opencode run --auto) ;;
  esac
  command -v "${cmd[0]}" >/dev/null || die "'${cmd[0]}' CLI not found on PATH"
fi
if [[ -n "${FACTORY_AGENT_ARGS:-}" ]]; then
  read -r -a extra <<< "$FACTORY_AGENT_ARGS"; cmd+=("${extra[@]}")
fi
if $prompt_last; then cmd+=("$prompt"); fi

limit=()
if command -v timeout >/dev/null; then limit=(timeout "${minutes}m")
elif command -v gtimeout >/dev/null; then limit=(gtimeout "${minutes}m")
else echo "warning: no 'timeout' command; max_agent_minutes ($minutes) is not enforced" >&2
fi

echo "Agent: $agent | Hub-Spec-SHA: $hub_sha | limit: ${minutes} min | retries: $retries"
if $dry; then
  shown=()
  for c in "${cmd[@]}"; do if [[ "$c" == "$prompt" ]]; then shown+=("<prompt>"); else shown+=("$c"); fi; done
  printf '[dry-run] (cd repos/%s && FACTORY_MODE=local' "$service"
  printf ' %q' "${limit[@]}" "${shown[@]}"; printf ')\n'
  printf '%s\n' "--- prompt ---" "$prompt"
  exit 0
fi

set +e
(cd "$spoke" && FACTORY_MODE=local HUB_SPEC_SHA="$hub_sha" FEATURE_ID="$feature" "${limit[@]}" "${cmd[@]}")
rc=$?
set -e
((rc == 124)) && echo "run-local-factory: agent stopped after max_agent_minutes ($minutes)" >&2

validation="$spoke/.specify/specs/$feature/validation.md"
echo
echo "================ Agent Execution Evidence ($service) ================"
if [[ -f "$validation" ]]; then
  sed -n '/^## Agent Execution Evidence/,$p' "$validation"
else
  echo "(no .specify/specs/$feature/validation.md was written)"
fi
blocked="$spoke/.specify/specs/$feature/BLOCKED.md"
[[ -f "$blocked" ]] && { echo; echo "================ BLOCKED ================"; cat "$blocked"; }

commits="$(git -C "$spoke" rev-list --count "$base..HEAD")"
echo
echo "Branch $branch: $commits new commit(s); agent exit code $rc"
if ((rc != 0)) || ((commits == 0)) || [[ -f "$blocked" ]]; then exit 1; fi
exit 0
