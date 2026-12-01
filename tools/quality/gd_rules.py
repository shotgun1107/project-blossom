"""Blossom's core dependency boundary and gdUnit assertion contract."""
from collections import Counter
import hashlib
import json
import os
from pathlib import Path
import sys


def parse(source):
    project = Path(os.environ["QUALITY_PROJECT_ROOT"])
    sys.path.insert(0, os.environ.get("BLOSSOM_GDTOOLKIT_DIR", str(project / "build/quality-tools")))
    from gdtoolkit.parser import parser
    return parser.parse(source.read_text(encoding="utf-8-sig"), gather_metadata=True)


def tree_nodes(tree, name):
    return tree.find_data(name)


def ui_imports(tree):
    for node in tree_nodes(tree, "standalone_call"):
        if str(node.children[0]) not in {"preload", "load"}:
            continue
        for literal in tree_nodes(node, "string"):
            resource = str(literal.children[0]).strip("\"'")
            if resource.startswith(("res://ui/", "res://scenes/")):
                yield resource, node.meta.line
    for extends in tree_nodes(tree, "extends_stmt"):
        for literal in tree_nodes(extends, "string"):
            value = str(literal.children[0]).strip("\"'")
            if value.startswith(("res://ui/", "res://scenes/")):
                yield value, extends.meta.line


def contract(tree):
    assertions, skips = Counter(), Counter()
    for fn in tree_nodes(tree, "func_def"):
        header = next(tree_nodes(fn, "func_header"))
        name = str(header.children[0])
        if not name.startswith("test_"):
            continue
        for statement in tree_nodes(fn, "expr_stmt"):
            calls = [str(call.children[0]) for call in tree_nodes(statement, "standalone_call")]
            if any(call.startswith("assert_") or call == "assert" for call in calls):
                assertions[(name, statement.pretty())] += 1
            methods = [str(attr.children[-1]) for attr in tree_nodes(statement, "getattr")]
            if any(call in {"skip", "mark_as_skipped"} for call in calls + methods):
                skips[(name, statement.pretty())] += 1
        for args in tree_nodes(header, "func_args"):
            for arg in args.children:
                if not hasattr(arg, "children") or str(arg.children[0]) not in {"do_skip", "_do_skip"}:
                    continue
                values = [str(t) for t in arg.scan_values(lambda t: isinstance(t, str))]
                if values[-1] != "false":
                    skips[(name, arg.pretty())] += 1
    return assertions, skips


def inspect(file, base):
    name = file.as_posix()
    if not name.startswith(("game/engine/", "game/core/", "game/tests/")):
        return
    tree = parse(file)
    if not name.startswith("game/tests/"):
        for resource, line in ui_imports(tree):
            yield dict(rule="core-ui", fingerprint=resource, file=name, line=line,
                       reason="Engine core loads a screen resource: " + resource,
                       fix="Return the transition result; load the screen from the presentation layer.")
    elif base and (base / file).is_file():
        original, old_skips = contract(parse(base / file))
        current, new_skips = contract(tree)
        for key in list((original-current).keys()) + list((new_skips-old_skips).keys()):
            yield dict(rule="gdunit-contract", fingerprint=hashlib.sha256(repr(key).encode()).hexdigest(),
                       file=name, review=True, reason="Assertion removed/changed or skip added: " + key[0],
                       fix="Compare the original expectation and explicitly review the intended behavior.")


def main():
    base = os.environ.get("QUALITY_BASE_DIR")
    findings = []
    for item in json.loads(Path(sys.argv[1]).read_text(encoding="utf-8")):
        file = Path(item["path"])
        if file.suffix == ".gd" and file.is_file():
            findings.extend(inspect(file, Path(base) if base else None))
    report = dict(version=1, status="fail" if findings else "pass", violations=findings)
    (Path(os.environ["QUALITY_RUN_DIR"]) / "report.json").write_text(json.dumps(report), encoding="utf-8")
    return int(bool(findings))


if __name__ == "__main__":
    sys.exit(main())
