"""Helpers for verify-contracts.sh (and later the PR gates). Run with python3 -I.

classify HUB            print "<kind>\t<path>" for each file in specs/*/contracts/ (kind: openapi, jsonschema,
                        proto, unknown); specs/_template and .gitkeep are skipped
check-schema FILE       exit 0 if FILE is a valid JSON Schema for the draft its $schema names
lock HUB BASE           print "PASS|FAIL\t<path>\t<message>" for each spec whose contracts changed since BASE
"""
import json
import pathlib
import subprocess
import sys

import yaml

LOCKED = {"ready-for-issues", "in-progress", "implemented", "needs-human"}
SKIP_NAMES = {".gitkeep", ".DS_Store"}


def load_doc(path):
    text = pathlib.Path(path).read_text(encoding="utf-8")
    if str(path).endswith(".json"):
        return json.loads(text)
    return yaml.safe_load(text)


def contract_files(hub):
    root = pathlib.Path(hub)
    for spec_dir in sorted((root / "specs").iterdir()):
        if not spec_dir.is_dir() or spec_dir.name.startswith("_"):
            continue
        cdir = spec_dir / "contracts"
        if not cdir.is_dir():
            continue
        for f in sorted(cdir.rglob("*")):
            if f.is_file() and f.name not in SKIP_NAMES:
                yield f.relative_to(root)


def kind_of(hub, rel):
    path = pathlib.Path(hub) / rel
    if path.suffix == ".proto":
        return "proto"
    if path.suffix not in {".yaml", ".yml", ".json"}:
        return "unknown"
    try:
        doc = load_doc(path)
    except Exception:  # unparseable: let the right linter report it if the name says so
        return "openapi" if "openapi" in path.name else "unknown"
    if isinstance(doc, dict):
        if "openapi" in doc or "swagger" in doc:
            return "openapi"
        if "$schema" in doc:
            return "jsonschema"
    return "unknown"


def cmd_classify(hub):
    for rel in contract_files(hub):
        print(f"{kind_of(hub, rel)}\t{rel}")


def cmd_check_schema(path):
    from jsonschema.validators import validator_for

    try:
        schema = load_doc(path)
    except Exception as exc:
        print(f"cannot parse: {exc}", file=sys.stderr)
        sys.exit(1)
    try:
        validator_for(schema).check_schema(schema)
    except Exception as exc:
        print(getattr(exc, "message", str(exc)), file=sys.stderr)
        sys.exit(1)


def frontmatter_status(text):
    if not text.startswith("---"):
        return None
    parts = text.split("---", 2)
    if len(parts) < 3:
        return None
    try:
        data = yaml.safe_load(parts[1]) or {}
    except yaml.YAMLError:
        return None
    return data.get("status") if isinstance(data, dict) else None


def git(hub, *args, check=True):
    return subprocess.run(["git", "-C", hub, *args], capture_output=True, text=True, check=check)


def cmd_lock(hub, base):
    changed = git(hub, "diff", "--name-only", base, "--", "specs/").stdout.split()
    by_spec = {}
    for p in changed:
        parts = p.split("/")
        if len(parts) >= 4 and parts[2] == "contracts" and not parts[1].startswith("_"):
            by_spec.setdefault(parts[1], []).append(p)
    for spec, paths in sorted(by_spec.items()):
        old = git(hub, "show", f"{base}:specs/{spec}/spec.md", check=False)
        old_status = frontmatter_status(old.stdout) if old.returncode == 0 else None
        new_path = pathlib.Path(hub) / "specs" / spec / "spec.md"
        new_status = frontmatter_status(new_path.read_text(encoding="utf-8")) if new_path.exists() else None
        if old_status in LOCKED and new_status != "draft":
            for p in paths:
                print(f"FAIL\t{p}\tcontract locked: spec {spec} was '{old_status}' at the base; "
                      f"set its status back to 'draft' in the same change to edit contracts")
        else:
            for p in paths:
                print(f"PASS\t{p}\t")


COMMANDS = {"classify": cmd_classify, "check-schema": cmd_check_schema, "lock": cmd_lock}

if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in COMMANDS:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    COMMANDS[sys.argv[1]](*sys.argv[2:])
