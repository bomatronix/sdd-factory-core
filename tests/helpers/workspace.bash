# Shared fixtures for the M2 script tests: a stamped hub, onboarded spokes behind local bare remotes,
# a fake GitHub URL scheme, and a fake gh CLI.
# shellcheck shell=bash

common_setup() {
  CORE="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  T="$BATS_TEST_TMPDIR"
  export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=t@example.com
  export GIT_CONFIG_GLOBAL="$T/gitconfig"
  : > "$GIT_CONFIG_GLOBAL"
  git config --global init.defaultBranch main
  # https://github.com/acme/<name>.git resolves to a local bare repo under $T/remotes.
  mkdir -p "$T/remotes"
  git config --global url."file://$T/remotes/".insteadOf "https://github.com/acme/"
}

# make_spoke NAME: an onboarded spoke with one service file, pushed to its bare remote.
make_spoke() {
  local name="$1" work="$T/work-$1"
  git init -q --bare "$T/remotes/$name.git"
  mkdir -p "$work"
  git -C "$work" init -q
  echo "print('hi')" > "$work/app.py"
  "$CORE/scripts/onboard-service.sh" "$work" --product demo --org acme --service "$name" --from-worktree >/dev/null
  git -C "$work" add -A && git -C "$work" commit -q -m init
  git -C "$work" remote add origin "https://github.com/acme/$name.git"
  git -C "$work" push -q -u origin main
}

# make_hub: product-demo-home with two services in workspace.yaml, pushed to its bare remote.
make_hub() {
  HUB="$T/product-demo-home"
  git init -q --bare "$T/remotes/product-demo-home.git"
  "$CORE/scripts/init-product.sh" demo --org acme --from-worktree --dest "$HUB" >/dev/null
  cat > "$HUB/workspace.yaml" <<'EOF'
services:
  - name: ping-service
    url: https://github.com/acme/ping-service.git
  - name: pong-service
    url: https://github.com/acme/pong-service.git
    branch: main
EOF
  git -C "$HUB" add -A && git -C "$HUB" commit -q -m init
  git -C "$HUB" remote add origin "https://github.com/acme/product-demo-home.git"
  git -C "$HUB" push -q -u origin main
}

# add_spec ID STATUS AFFECTED DEPENDS: commit and push a minimal valid spec in the hub.
add_spec() {
  local id="$1" status="$2" affected="$3" depends="$4"
  (cd "$HUB" && .agents/skills/draft-cross-repo-spec/scripts/new-spec.sh "$id" "Factory ping" >/dev/null)
  sed -i -e "s|^status: .*|status: $status|" -e "s|^affected_repos: .*|affected_repos: [$affected]|" \
    -e "s|^depends_on: .*|depends_on: [$depends]|" "$HUB/specs/$id/spec.md"
  git -C "$HUB" add -A && git -C "$HUB" commit -q -m "spec $id" && git -C "$HUB" push -q
}

# fake_gh: a gh stub. Logs every call to $GH_LOG. `issue list` prints $GH_EXISTING (an issue number or
# nothing); `issue create` prints a URL and appends the body to $GH_BODIES.
fake_gh() {
  mkdir -p "$T/bin"
  export GH_LOG="$T/gh.log" GH_BODIES="$T/gh-bodies" GH_EXISTING=""
  : > "$GH_LOG"; : > "$GH_BODIES"
  cat > "$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
echo "gh $*" >> "$GH_LOG"
case "$1 $2" in
  "issue list") [[ -n "$GH_EXISTING" ]] && echo "$GH_EXISTING"; exit 0 ;;
  "issue create")
    while (($#)); do [[ "$1" == --body-file ]] && { cat "$2" >> "$GH_BODIES"; echo "----" >> "$GH_BODIES"; }; shift; done
    echo "https://github.com/acme/x/issues/$RANDOM"; exit 0 ;;
  "label create") exit 0 ;;
esac
exit 0
EOF
  chmod +x "$T/bin/gh"
  export PATH="$T/bin:$PATH"
}
