#!/usr/bin/env python3
"""YAML and JSON Schema helpers for check-factory-compliance.sh.

Each subcommand prints one line per finding: "PASS <check> <detail>" or "FAIL <check> <detail>",
and exits 1 if any FAIL was printed. Requires PyYAML and jsonschema
(both installed by `pip install check-jsonschema` or `pip install pyyaml jsonschema`).
"""
import json
import os
import sys

try:
    import yaml
    import jsonschema
except ImportError as exc:  # pragma: no cover
    print(f"ERROR missing Python dependency: {exc.name} (pip install pyyaml jsonschema)", file=sys.stderr)
    sys.exit(2)

failed = False


def report(ok, check, detail):
    global failed
    print(f"{'PASS' if ok else 'FAIL'} {check} {detail}")
    if not ok:
        failed = True


def load_layout(path):
    with open(path, encoding="utf-8") as fh:
        return yaml.safe_load(fh)


def read_frontmatter(path):
    with open(path, encoding="utf-8") as fh:
        lines = fh.read().splitlines()
    if not lines or lines[0].strip() != "---":
        raise ValueError("no frontmatter: file must start with a '---' line")
    for i, line in enumerate(lines[1:], start=1):
        if line.strip() == "---":
            data = yaml.safe_load("\n".join(lines[1:i]))
            if not isinstance(data, dict):
                raise ValueError("frontmatter is not a mapping")
            return data
    raise ValueError("frontmatter not closed by a '---' line")


def cmd_frontmatter(schema_path, *files):
    with open(schema_path, encoding="utf-8") as fh:
        schema = json.load(fh)
    validator = jsonschema.Draft202012Validator(schema)
    for f in files:
        try:
            data = read_frontmatter(f)
        except (ValueError, yaml.YAMLError) as exc:
            report(False, "spec-frontmatter", f"{f}: {exc}")
            continue
        errors = sorted(validator.iter_errors(data), key=lambda e: list(e.path))
        if errors:
            msg = "; ".join(f"{'/'.join(map(str, e.path)) or '(root)'}: {e.message}" for e in errors)
            report(False, "spec-frontmatter", f"{f}: {msg}")
            continue
        folder = os.path.basename(os.path.dirname(os.path.abspath(f)))
        if folder not in ("_template",) and data["feature_id"] != folder:
            report(False, "spec-frontmatter", f"{f}: feature_id '{data['feature_id']}' does not match folder '{folder}'")
            continue
        report(True, "spec-frontmatter", f)


def cmd_layout(layout_path, tier, repo):
    layout = load_layout(layout_path)[tier]
    for item in layout["paths"]:
        p = os.path.join(repo, item["path"])
        exists = os.path.isdir(p) if item["kind"] == "dir" else os.path.isfile(p)
        if item.get("required") and not exists:
            report(False, "layout", f"missing required {item['kind']} {item['path']}")
            continue
        if exists and item.get("executable") and not os.access(p, os.X_OK):
            report(False, "scripts-exec", f"{item['path']} is not executable")
            continue
        if exists:
            report(True, "layout", item["path"])


def cmd_headings(layout_path, tier, repo):
    cfg = load_layout(layout_path)[tier]["constitution"]
    path = os.path.join(repo, cfg["file"])
    if not os.path.isfile(path):
        report(False, "constitution-headings", f"missing {cfg['file']}")
        return
    with open(path, encoding="utf-8") as fh:
        lines = {line.rstrip() for line in fh}
    for heading in cfg["required_headings"]:
        report(heading in lines, "constitution-headings", f"{cfg['file']}: '{heading}'")


def cmd_get(layout_path, dotted):
    node = load_layout(layout_path)
    for key in dotted.split("."):
        node = node[key]
    if isinstance(node, (list, dict)):
        print(json.dumps(node))
    elif isinstance(node, bool):
        print("true" if node else "false")
    else:
        print(node)


def cmd_coverage(layout_path, tier, template_dir):
    """Every file shipped in templates/<tier> must be declared in the layout."""
    items = load_layout(layout_path)[tier]["paths"]
    files_declared = set()
    dirs_declared = set()
    for item in items:
        target = item.get("template", item["path"])
        (dirs_declared if item["kind"] == "dir" else files_declared).add(target)
        if item["kind"] == "file":
            files_declared.add(item["path"])
    for root, _dirs, files in os.walk(template_dir):
        for name in files:
            rel = os.path.relpath(os.path.join(root, name), template_dir)
            if name == ".gitkeep":
                continue
            covered = rel in files_declared or any(rel.startswith(d.rstrip("/") + "/") for d in dirs_declared)
            report(covered, "layout-coverage", rel)


COMMANDS = {
    "frontmatter": cmd_frontmatter,
    "layout": cmd_layout,
    "headings": cmd_headings,
    "get": cmd_get,
    "coverage": cmd_coverage,
}

if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in COMMANDS:
        print(f"usage: factory_lint.py {{{'|'.join(COMMANDS)}}} ...", file=sys.stderr)
        sys.exit(2)
    COMMANDS[sys.argv[1]](*sys.argv[2:])
    sys.exit(1 if failed else 0)
