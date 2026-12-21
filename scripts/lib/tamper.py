"""Gate B helper: find weakened tests between two commits. Run with python3 -I.

Usage: tamper.py REPO BASE HEAD
Prints one "FAIL<TAB>path<TAB>reason" line per finding and exits 1, or exits 0 when nothing was weakened.
Checks existing test files only (new tests are always fine): deleted, fewer assertions, more skip/only markers.
Checks every changed file for a lowered or removed coverage threshold.
"""
import re
import subprocess
import sys

RULES = [
    {   # Python
        "test": re.compile(r"(^|/)(test_[^/]*\.py|[^/]*_test\.py|conftest\.py)$"),
        "assert": re.compile(r"\bassert\b|pytest\.raises\(|self\.assert[A-Z]\w*\("),
        "skip": re.compile(r"pytest\.mark\.(skip|skipif|xfail)\b|pytest\.(skip|xfail)\(|unittest\.skip|@skip\b"),
    },
    {   # TypeScript / JavaScript
        "test": re.compile(r"\.(test|spec)\.(t|j)sx?$"),
        "assert": re.compile(r"\bexpect\(|\bassert\.\w+\(|\bassert\("),
        "skip": re.compile(r"\b(it|test|describe)\.(skip|only|todo)\b|\bx(it|describe|test)\(|\bf(it|describe)\("),
    },
]
COVERAGE = [
    re.compile(r"--cov-fail-under[= ]?(\d+(?:\.\d+)?)"),
    re.compile(r"\bfail_under\s*=\s*(\d+(?:\.\d+)?)"),
    re.compile(r"\bfail-under\s*=\s*(\d+(?:\.\d+)?)"),
    re.compile(r"\"?(?:lines|branches|functions|statements)\"?\s*:\s*(\d+(?:\.\d+)?)"),
]


def git(repo, *args, check=True):
    return subprocess.run(["git", "-C", repo, *args], capture_output=True, text=True, check=check)


def show(repo, rev, path):
    r = git(repo, "show", f"{rev}:{path}", check=False)
    return r.stdout if r.returncode == 0 else None


def rule_for(path):
    for rule in RULES:
        if rule["test"].search(path):
            return rule
    return None


def thresholds(text):
    found = []
    for line in text.splitlines():
        for rx in COVERAGE:
            found += [float(v) for v in rx.findall(line)]
    return found


def main(repo, base, head):
    findings = []
    out = git(repo, "diff", "--name-status", "-M", base, head).stdout
    for line in out.splitlines():
        parts = line.split("\t")
        status = parts[0]
        old = parts[1]
        new = parts[2] if status.startswith(("R", "C")) else parts[1]
        rule = rule_for(old)
        if rule and not status.startswith("A"):
            before = show(repo, base, old) or ""
            if status.startswith("D"):
                findings.append((old, "existing test file deleted"))
                continue
            after = show(repo, head, new) or ""
            nb, na = len(rule["assert"].findall(before)), len(rule["assert"].findall(after))
            if na < nb:
                findings.append((new, f"assertions dropped from {nb} to {na}"))
            sb, sa = len(rule["skip"].findall(before)), len(rule["skip"].findall(after))
            if sa > sb:
                findings.append((new, f"skip/only markers rose from {sb} to {sa}"))
        if not status.startswith("A"):
            before = show(repo, base, old) or ""
            after = (show(repo, head, new) or "") if not status.startswith("D") else ""
            tb, ta = thresholds(before), thresholds(after)
            if tb and (not ta or min(ta) < min(tb)):
                now = f"{min(ta):g}" if ta else "removed"
                findings.append((new, f"coverage threshold lowered from {min(tb):g} to {now}"))
    for path, reason in findings:
        print(f"FAIL\t{path}\t{reason}")
    return 1 if findings else 0


if __name__ == "__main__":
    if len(sys.argv) != 4:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    sys.exit(main(*sys.argv[1:]))
