"""Gate C helper: does a service's OpenAPI document match the locked hub contract? Run with python3 -I.

Usage: conformance.py CONTRACT SERVICE_OPENAPI
Every path, method and response status in CONTRACT must exist in SERVICE_OPENAPI with an equivalent response
body schema: same type, same properties (no extra and no missing fields), same required list, same enum/const
values, recursively; $refs are resolved and documentation-only keywords (title, description, examples) ignored.
Request bodies and parameters are compared the same way. Paths that exist only in the service are allowed. A non-2xx contract response without a body that the service
does not document (e.g. 405 from the framework) is a WARN, not a FAIL.
Prints one "FAIL|WARN<TAB>location<TAB>reason" line per finding; exits 1 if any FAIL, else 0.
"""
import json
import pathlib
import sys

import yaml

METHODS = {"get", "put", "post", "delete", "patch", "head", "options", "trace"}


def load(path):
    text = pathlib.Path(path).read_text(encoding="utf-8")
    return json.loads(text) if path.endswith(".json") else yaml.safe_load(text)


def resolve(doc, node, seen=()):
    while isinstance(node, dict) and "$ref" in node:
        ref = node["$ref"]
        if ref in seen or not ref.startswith("#/"):
            return node
        seen = (*seen, ref)
        target = doc
        for part in ref[2:].split("/"):
            target = target.get(part.replace("~1", "/").replace("~0", "~"), {})
        node = {**target, **{k: v for k, v in node.items() if k != "$ref"}}
    return node


def kind(doc, s):
    """Normalise a schema to the parts that change the wire format."""
    s = resolve(doc, s)
    if not isinstance(s, dict):
        return s
    out = {}
    if "const" in s:
        out["values"] = [s["const"]]
    elif "enum" in s:
        out["values"] = sorted(map(json.dumps, s["enum"]))
    if "const" in s and "values" in out:
        out["values"] = [json.dumps(s["const"])]
    t = s.get("type")
    if isinstance(t, list):
        t = sorted(t)
    if t is None and "properties" in s:
        t = "object"
    if t is not None:
        out["type"] = t
    if "properties" in s:
        out["properties"] = {k: kind(doc, v) for k, v in s["properties"].items()}
        out["required"] = sorted(s.get("required", []))
    if "items" in s:
        out["items"] = kind(doc, s["items"])
    for comb in ("anyOf", "oneOf", "allOf"):
        if comb in s:
            out[comb] = sorted((json.dumps(kind(doc, x), sort_keys=True) for x in s[comb]))
    if "format" in s:
        out["format"] = s["format"]
    return out


def compare(where, want, got, findings):
    if want == got:
        return
    if isinstance(want, dict) and isinstance(got, dict):
        for key in sorted(set(want) | set(got)):
            if key == "properties":
                wp, gp = want.get(key, {}), got.get(key, {})
                for extra in sorted(set(gp) - set(wp)):
                    findings.append((f"{where}.{extra}", "field not in the contract"))
                for missing in sorted(set(wp) - set(gp)):
                    findings.append((f"{where}.{missing}", "contract field missing"))
                for k in sorted(set(wp) & set(gp)):
                    compare(f"{where}.{k}", wp[k], gp[k], findings)
            elif key == "items":
                compare(f"{where}[]", want.get(key), got.get(key), findings)
            elif want.get(key) != got.get(key):
                findings.append((where, f"{key}: contract {json.dumps(want.get(key))}, service {json.dumps(got.get(key))}"))
        return
    findings.append((where, f"contract {json.dumps(want)}, service {json.dumps(got)}"))


def media_schema(doc, obj):
    obj = resolve(doc, obj or {})
    content = obj.get("content") or {}
    media = content.get("application/json") or next(iter(content.values()), {})
    return kind(doc, media.get("schema", {})) if media else None


def main(contract_path, service_path):
    c, s = load(contract_path), load(service_path)
    findings, warnings = [], []
    for path, citem in (c.get("paths") or {}).items():
        sitem = (s.get("paths") or {}).get(path)
        if sitem is None:
            findings.append((path, "path missing from the service"))
            continue
        for method, cop in citem.items():
            if method not in METHODS:
                continue
            where = f"{method.upper()} {path}"
            sop = sitem.get(method)
            if sop is None:
                findings.append((where, "operation missing from the service"))
                continue
            if "requestBody" in cop:
                compare(f"{where} request", media_schema(c, cop["requestBody"]),
                        media_schema(s, sop.get("requestBody")), findings)
            for p in cop.get("parameters", []):
                p = resolve(c, p)
                sp = [resolve(s, x) for x in sop.get("parameters", [])]
                match = [x for x in sp if x.get("name") == p.get("name") and x.get("in") == p.get("in")]
                if not match:
                    findings.append((f"{where} {p.get('in')}:{p.get('name')}", "parameter missing from the service"))
                else:
                    compare(f"{where} {p.get('in')}:{p.get('name')}", kind(c, p.get("schema", {})),
                            kind(s, match[0].get("schema", {})), findings)
            for status, cresp in (cop.get("responses") or {}).items():
                sresp = (sop.get("responses") or {}).get(str(status))
                if sresp is None:
                    bodyless = not (resolve(c, cresp) or {}).get("content")
                    if bodyless and not str(status).startswith("2"):
                        # Framework-level statuses (405, 422...) are often not in generated documents.
                        warnings.append((f"{where} {status}", "not documented by the service; check it by test"))
                    else:
                        findings.append((f"{where} {status}", "response status missing from the service"))
                    continue
                want = media_schema(c, cresp)
                if want is not None:
                    compare(f"{where} {status}", want, media_schema(s, sresp), findings)
    for loc, reason in warnings:
        print(f"WARN\t{loc}\t{reason}")
    for loc, reason in findings:
        print(f"FAIL\t{loc}\t{reason}")
    return 1 if findings else 0


if __name__ == "__main__":
    if len(sys.argv) != 3:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    sys.exit(main(*sys.argv[1:]))
