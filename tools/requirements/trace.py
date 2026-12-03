"""Validate the requirements catalog against the GDD text and build the traceability matrix.

Usage: python3 -I trace.py <gdd.txt> <requirements_dir> [--write]
"""

import re
import sys
from collections import defaultdict
from pathlib import Path

STATUSES = {"Confirmed", "Proposed", "Open", "Resolved"}
ORDER = ("Confirmed", "Proposed", "Resolved", "Open")
FIELDS = ("Status", "Source", "Description", "Acceptance")

# GDD items that carry no requirement. Used only when nothing cites them.
NO_REQUIREMENT = {
    "§8": "Document information. Metadata of the GDD itself.",
    "§8.1": "Glossary. The README reproduces the terms that the catalog uses.",
    "§8.2": "References of the GDD.",
    "§8.3": "List of attached files of the GDD.",
    "Tabla 1": "Version history of the GDD.",
    "Tabla 42": "List of attached files of the GDD.",
}


def gdd_universe(text: str) -> list[str]:
    body = text.split("\n1. Información general\n", 2)
    body = body[-1] if len(body) > 1 else text
    found: list[str] = []

    def add(token: str) -> None:
        if token not in found:
            found.append(token)

    for line in text.splitlines():
        m = re.match(r"^(\d+(?:\.\d+)*)\. \S", line)
        if m and int(m.group(1).split(".")[0]) <= 8:
            add("§" + m.group(1))
    for n in re.findall(r"^Tabla (\d+)\. ", text, re.M):
        add(f"Tabla {n}")
    for n in re.findall(r"^Figura (\d+)\. ", body, re.M):
        add(f"Figura {n}")
    for code in re.findall(r"^(A\d\d)\t", body, re.M):
        add(code)
    for code in re.findall(r"^(S\d\d)\. ", body, re.M):
        add(code)
    for code in re.findall(r"^(T\d\d)\. ", body, re.M):
        add(code)
    return found


def sort_key(token: str):
    if token.startswith("§"):
        return (0, [int(p) for p in token[1:].split(".")], "")
    if token.startswith("Tabla "):
        return (1, [int(token.split()[1])], "")
    if token.startswith("Figura "):
        return (2, [int(token.split()[1])], "")
    return (3 + "AST".index(token[0]), [int(token[1:])], "")


def parse(req_dir: Path):
    reqs = []
    errors = []
    for path in sorted(req_dir.glob("[0-9][0-9]_*.md")):
        if path.name.startswith(("16_", "17_", "18_")):
            continue
        blocks = re.split(r"^### ", path.read_text(encoding="utf-8"), flags=re.M)[1:]
        for block in blocks:
            head, _, rest = block.partition("\n")
            m = re.match(r"^([A-Z]{3}-\d{3}) (.+)$", head)
            if not m:
                errors.append(f"{path.name}: bad heading '{head}'")
                continue
            rest = re.split(r"^## ", rest, flags=re.M)[0]
            fields = dict(re.findall(r"^- (\w+): (.+)$", rest, re.M))
            for field in FIELDS:
                if field not in fields:
                    errors.append(f"{m.group(1)}: missing {field}")
            if fields.get("Status") not in STATUSES:
                errors.append(f"{m.group(1)}: bad status {fields.get('Status')!r}")
            reqs.append(
                {
                    "id": m.group(1),
                    "title": m.group(2),
                    "file": path.name,
                    "status": fields.get("Status", ""),
                    "sources": [s.strip() for s in fields.get("Source", "").split(",")],
                    "words": len(rest.split()),
                    "resolutions": re.findall(r"^- Resolution \[(OQ-\d+)\]\(16_resolved_questions\.md#([^)]+)\): ", rest, re.M),
                }
            )
            in_acceptance = set(re.findall(r"\bT\d\d\b|Tabla \d+", fields.get("Acceptance", "")))
            for token in sorted(in_acceptance - set(reqs[-1]["sources"])):
                errors.append(f"{m.group(1)}: acceptance names {token}, missing from Source")
    return reqs, errors


def main() -> int:
    gdd = Path(sys.argv[1]).read_text(encoding="utf-8")
    req_dir = Path(sys.argv[2])
    write = "--write" in sys.argv
    universe = gdd_universe(gdd)
    reqs, errors = parse(req_dir)

    ids = [r["id"] for r in reqs]
    for dup in {i for i in ids if ids.count(i) > 1}:
        errors.append(f"duplicate id {dup}")
    by_prefix = defaultdict(list)
    for r in reqs:
        by_prefix[r["id"][:3]].append(int(r["id"][4:]))
    for prefix, nums in by_prefix.items():
        if nums != list(range(1, len(nums) + 1)):
            errors.append(f"{prefix}: numbering is not 1..{len(nums)} in order: {nums}")

    cited = defaultdict(list)
    for r in reqs:
        for token in r["sources"]:
            if token not in universe:
                errors.append(f"{r['id']}: source '{token}' is not in the GDD")
            cited[token].append(r["id"])

    known = set(ids)
    for path in sorted(req_dir.glob("*.md")):
        if path.name.startswith("17_"):
            continue
        for ref in set(re.findall(r"\b[A-Z]{3}-\d{3}\b", path.read_text(encoding="utf-8"))):
            if ref not in known:
                errors.append(f"{path.name}: reference to unknown requirement {ref}")

    questions = {}
    resolved_file = req_dir / "16_resolved_questions.md"
    for block in re.split(r"^### ", resolved_file.read_text(encoding="utf-8"), flags=re.M)[1:]:
        oid = block.split()[0]
        head = block.partition("\n")[0]
        fields = dict(re.findall(r"^- (\w+): (.+)$", block, re.M))
        for field in ("State", "Basis", "Source", "Question", "Resolution", "Reason", "Affects"):
            if field not in fields:
                errors.append(f"{oid}: missing {field}")
        for token in (s.strip() for s in fields.get("Source", "").split(",")):
            if token not in universe:
                errors.append(f"{oid}: source '{token}' is not in the GDD")
        questions[oid] = {
            "state": fields.get("State", ""),
            "affects": re.findall(r"[A-Z]{3}-\d{3}", fields.get("Affects", "")),
            "anchor": re.sub(r"[^\w\- ]", "", head.lower()).replace(" ", "-"),
        }
    numbers = sorted(int(q[3:]) for q in questions)
    if numbers != list(range(1, len(numbers) + 1)):
        errors.append(f"OQ numbering has gaps: {numbers}")
    by_id = {r["id"]: r for r in reqs}
    for oid, q in questions.items():
        for rid in q["affects"]:
            if rid in by_id and oid not in [o for o, _ in by_id[rid]["resolutions"]]:
                errors.append(f"{oid}: affects {rid}, which has no Resolution line for it")
    for r in reqs:
        for oid, anchor in r["resolutions"]:
            if oid in questions and anchor != questions[oid]["anchor"]:
                errors.append(f"{r['id']}: link to {oid} uses anchor '{anchor}', expected '{questions[oid]['anchor']}'")
            if oid not in questions:
                errors.append(f"{r['id']}: Resolution line names unknown {oid}")
            elif r["id"] not in questions[oid]["affects"]:
                errors.append(f"{r['id']}: Resolution line for {oid}, which does not list it under Affects")
        closed = [o for o, _ in r["resolutions"] if questions.get(o, {}).get("state") == "Closed"]
        if r["status"] == "Resolved" and not closed:
            errors.append(f"{r['id']}: status Resolved with no closed question")
        if r["status"] == "Open" and r["resolutions"] and len(closed) == len(r["resolutions"]):
            errors.append(f"{r['id']}: status Open, and every question that affects it is closed")

    uncovered = [t for t in universe if t not in cited and t not in NO_REQUIREMENT]
    for token in uncovered:
        errors.append(f"GDD item with no requirement and no stated reason: {token}")

    print(f"requirements: {len(reqs)}  gdd items: {len(universe)}  cited: {len(cited)}")
    for prefix, nums in by_prefix.items():
        print(f"  {prefix}: {len(nums)}")
    print("status:", {s: sum(r['status'] == s for r in reqs) for s in ORDER})
    print("questions:", len(questions), {s: sum(q["state"] == s for q in questions.values()) for s in sorted({q["state"] for q in questions.values()})},
          " requirements with a resolution:", sum(bool(r["resolutions"]) for r in reqs))
    print("shortest blocks:", sorted((r["words"], r["id"]) for r in reqs)[:5])
    for e in errors:
        print("ERROR", e)
    if errors or not write:
        return 1 if errors else 0

    files = defaultdict(list)
    for r in reqs:
        files[r["file"]].append(r)
    out = [
        "# Traceability matrix",
        "",
        "This file maps each numbered item of the GDD v1.1.0 to the requirements that cite it. "
        "A script generated it on 2026-11-28 from the `Source` line of each requirement. "
        "The script is [`tools/requirements/trace.py`](../../../tools/requirements/trace.py). "
        "Run it again with `--write` when a requirement changes, and do not edit this file by hand.",
        "",
        "The script reads every section number, table, figure, asset code, scene code, and test code "
        "from the GDD text. It fails when a requirement cites an item that the GDD does not contain, "
        "and when a GDD item has neither a requirement nor a reason in the last table. "
        "It also fails when a resolved question and the requirements that it affects do not cite each other.",
        "",
        "## Requirements per file",
        "",
        "| File | IDs | Requirements | Confirmed | Proposed | Resolved | Open |",
        "|---|---|---|---|---|---|---|",
    ]
    for name, items in files.items():
        prefixes = ", ".join(dict.fromkeys(r["id"][:3] for r in items))
        counts = " | ".join(str(sum(r["status"] == s for r in items)) for s in ORDER)
        out.append(f"| [{name}]({name}) | {prefixes} | {len(items)} | {counts} |")
    totals = " | ".join(str(sum(r["status"] == s for r in reqs)) for s in ORDER)
    out.append(f"| Total | | {len(reqs)} | {totals} |")

    groups = [
        ("GDD sections", lambda t: t.startswith("§")),
        ("GDD tables", lambda t: t.startswith("Tabla ")),
        ("GDD figures", lambda t: t.startswith("Figura ")),
        ("Production assets, Tabla 24", lambda t: re.fullmatch(r"A\d\d", t)),
        ("Narrative scenes, Tabla 25", lambda t: re.fullmatch(r"S\d\d", t)),
        ("Technical acceptance tests, Tabla 39", lambda t: re.fullmatch(r"T\d\d", t)),
    ]
    for title, match in groups:
        out += ["", f"## {title}", "", "| GDD item | Requirements |", "|---|---|"]
        for token in sorted((t for t in universe if match(t)), key=sort_key):
            if token in cited:
                out.append(f"| {token} | {', '.join(cited[token])} |")
            else:
                out.append(f"| {token} | None. See the last table. |")

    out += [
        "",
        "## Resolved questions",
        "",
        "Each row lists the requirements that carry a `Resolution` line for the question. "
        "[16_resolved_questions.md](16_resolved_questions.md) holds the full text.",
        "",
        "| Question | State | Requirements |",
        "|---|---|---|",
    ]
    for oid in sorted(questions, key=lambda q: int(q[3:])):
        out.append(f"| {oid} | {questions[oid]['state']} | {', '.join(questions[oid]['affects'])} |")

    out += ["", "## GDD items with no requirement", "", "| GDD item | Reason |", "|---|---|"]
    for token, reason in NO_REQUIREMENT.items():
        if token not in cited:
            out.append(f"| {token} | {reason} |")
    (req_dir / "17_traceability.md").write_text("\n".join(out) + "\n", encoding="utf-8")
    print("wrote 17_traceability.md")
    return 0


if __name__ == "__main__":
    sys.exit(main())
