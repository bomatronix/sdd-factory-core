"""Gate D blind review helpers (SF-011). Run with python3 -I.

assemble FEATURE_ID HUB_DIR SPOKE_DIR DIFF_FILE OUT_FILE [MAX_BYTES]
    Write the reviewer input: the prompt, then the hub spec, contracts and global constitution (HUB_DIR is a
    checkout at Hub-Spec-SHA), the local constitution, the spoke plan.md and validation.md, and the diff. Nothing
    else: no issue or PR comments, no agent transcript. Prints `size=<bytes>` and `too_large=true|false`
    (default limit 300000 bytes); when too large the file is not written.
parse RAW_FILE OUT_JSON
    Pull the review object out of the reviewer's raw output (`claude -p --output-format json` envelope with
    `structured_output` or `result`, a fenced ```json block, or bare JSON) and validate it against
    schemas/blind-review.schema.json. Exit 0 valid (writes OUT_JSON), 1 invalid (prints why).
render REVIEW_JSON MARKDOWN_OUT COMMENTS_OUT
    Write the review summary (verdict, coverage table, findings) and the inline comments as a JSON list for the
    GitHub reviews API. Prints `blockers=<n>`.
"""
import json
import pathlib
import re
import sys

CORE = pathlib.Path(__file__).resolve().parents[2]
PROMPT = CORE / "prompts" / "blind-review.md"
SCHEMA = CORE / "schemas" / "blind-review.schema.json"
SOURCES = "Sources the review may use"


def section(title, path):
    p = pathlib.Path(path)
    text = p.read_text(encoding="utf-8", errors="replace") if p.is_file() else "_(missing)_"
    return f"\n\n## {title}\n<!-- {p.name} -->\n````\n{text.rstrip()}\n````"


def cmd_assemble(fid, hub, spoke, diff_file, out_file, max_bytes="300000"):
    hub, spoke = pathlib.Path(hub), pathlib.Path(spoke)
    parts = [PROMPT.read_text(encoding="utf-8").rstrip(), f"\n\n# Review input for {fid}\n\n{SOURCES}: only what follows."]
    parts.append(section("Global constitution (hub constitution.md)", hub / "constitution.md"))
    parts.append(section(f"Local constitution (.specify/memory/constitution.md)", spoke / ".specify/memory/constitution.md"))
    parts.append(section(f"Hub spec (specs/{fid}/spec.md)", hub / "specs" / fid / "spec.md"))
    contracts = hub / "specs" / fid / "contracts"
    for c in sorted(contracts.rglob("*")) if contracts.is_dir() else []:
        if c.is_file():
            parts.append(section(f"Locked contract (contracts/{c.relative_to(contracts)})", c))
    parts.append(section("Service plan (.specify plan.md)", spoke / ".specify/specs" / fid / "plan.md"))
    parts.append(section("Service validation (.specify validation.md)", spoke / ".specify/specs" / fid / "validation.md"))
    parts.append(section("Diff (merge base to PR head)", diff_file))
    text = "".join(parts) + "\n"
    size = len(text.encode("utf-8"))
    too_large = size > int(max_bytes)
    if not too_large:
        pathlib.Path(out_file).write_text(text, encoding="utf-8")
    print(f"size={size}")
    print(f"too_large={'true' if too_large else 'false'}")


def envelope_note(obj):
    keys = ("subtype", "is_error", "terminal_reason", "num_turns", "stop_reason")
    bits = [f"{k}={obj[k]}" for k in keys if k in obj]
    bits.append("result=" + json.dumps(str(obj.get("result", ""))[:300]))
    if obj.get("permission_denials"):
        bits.append("permission_denials=" + json.dumps(obj["permission_denials"])[:200])
    return "claude envelope: " + ", ".join(bits)


def extract(raw):
    raw = raw.strip()
    if not raw:
        raise ValueError("reviewer printed nothing")
    try:
        obj = json.loads(raw)
    except json.JSONDecodeError:
        obj = None
    if isinstance(obj, list):  # stream-style output: use the final result event
        obj = next((e for e in reversed(obj) if isinstance(e, dict) and e.get("type") == "result"), None)
    if isinstance(obj, dict) and "type" in obj and ("result" in obj or "structured_output" in obj or "is_error" in obj):
        if isinstance(obj.get("structured_output"), dict):
            return obj["structured_output"]
        note = envelope_note(obj)
        raw = str(obj.get("result") or "")
        obj = None
        if "{" not in raw:
            raise ValueError("no JSON object in reviewer output (" + note + ")")
    if isinstance(obj, dict):
        return obj
    m = re.search(r"```(?:json)?\s*\n(.*?)\n```", raw, re.S)
    if m:
        raw = m.group(1)
    start, end = raw.find("{"), raw.rfind("}")
    if start < 0 or end < start:
        raise ValueError("no JSON object in reviewer output")
    return json.loads(raw[start:end + 1])


def cmd_parse(raw_file, out_json):
    from jsonschema import Draft202012Validator
    try:
        review = extract(pathlib.Path(raw_file).read_text(encoding="utf-8", errors="replace"))
    except (ValueError, json.JSONDecodeError) as e:
        print(f"invalid: {e}")
        sys.exit(1)
    errors = sorted(Draft202012Validator(json.loads(SCHEMA.read_text())).iter_errors(review), key=str)
    if errors:
        print("invalid: " + "; ".join(e.message for e in errors[:5]))
        sys.exit(1)
    pathlib.Path(out_json).write_text(json.dumps(review, indent=2) + "\n", encoding="utf-8")
    print("valid")


def cell(s):
    return str(s).replace("|", "\\|").replace("\n", " ")


def cmd_render(review_json, md_out, comments_out):
    r = json.loads(pathlib.Path(review_json).read_text(encoding="utf-8"))
    blockers = [f for f in r["findings"] if f["severity"] == "blocker"]
    icon = "❌" if blockers else "✅"
    lines = [f"## Gate D blind review: {icon} {r['verdict']}", "", r["summary"], "",
             "### Acceptance criteria", "", "| Criterion | Met | Evidence |", "| --- | --- | --- |"]
    lines += [f"| {cell(c['criterion'])} | {'yes' if c['met'] else '**no**'} | {cell(c['evidence'])} |" for c in r["coverage"]]
    lines += ["", "### Findings", ""]
    if r["findings"]:
        lines += ["| Severity | Where | Rule | Explanation |", "| --- | --- | --- | --- |"]
        for f in r["findings"]:
            where = f["file"] + (f":{f['line']}" if f["line"] else "")
            lines.append(f"| {f['severity']} | `{cell(where)}` | {cell(f['rule'])} | {cell(f['explanation'])} |")
    else:
        lines.append("None.")
    lines += ["", "_The reviewer saw only the diff, the pinned hub spec and contracts, both constitutions and the "
              "service plan and validation. It had no access to the coding agent's session or this PR's conversation._"]
    pathlib.Path(md_out).write_text("\n".join(lines) + "\n", encoding="utf-8")
    comments = [{"path": f["file"], "line": f["line"], "side": "RIGHT",
                 "body": f"**{f['severity']}** ({f['rule']}): {f['explanation']}"}
                for f in r["findings"] if f["line"]]
    pathlib.Path(comments_out).write_text(json.dumps(comments, indent=2) + "\n", encoding="utf-8")
    print(f"blockers={len(blockers)}")


COMMANDS = {"assemble": cmd_assemble, "parse": cmd_parse, "render": cmd_render}

if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in COMMANDS:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    COMMANDS[sys.argv[1]](*sys.argv[2:])
