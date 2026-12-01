import os
from pathlib import Path
import tempfile
import unittest

from gd_rules import contract, parse, ui_imports


class GdRuleTests(unittest.TestCase):
    def setUp(self):
        self.root = Path(__file__).resolve().parents[2]
        self.old_root = os.environ.get("QUALITY_PROJECT_ROOT")
        os.environ["QUALITY_PROJECT_ROOT"] = str(self.root)
        (self.root / "build/tmp").mkdir(parents=True, exist_ok=True)
        self.tmp = tempfile.TemporaryDirectory(dir=self.root / "build/tmp")
        self.source = Path(self.tmp.name) / "probe.gd"

    def tearDown(self):
        self.tmp.cleanup()
        if self.old_root is None:
            os.environ.pop("QUALITY_PROJECT_ROOT", None)
        else:
            os.environ["QUALITY_PROJECT_ROOT"] = self.old_root

    def tree(self, text):
        self.source.write_text(text, encoding="utf-8")
        return parse(self.source)

    def test_dependency_with_line_and_allowed_text(self):
        src = 'extends "res://scenes/title.gd"\nconst X = preload("res://ui/panel.tscn")\n'
        self.assertCountEqual(ui_imports(self.tree(src)), [("res://scenes/title.gd", 1), ("res://ui/panel.tscn", 2)])
        self.assertEqual(list(ui_imports(self.tree('extends RefCounted\nconst X = "res://ui/example"\n'))), [])

    def test_assertion_change_and_skip_use_parsed_code(self):
        src = 'extends Node\nfunc test_value(do_skip := false):\n  assert_int(1).is_equal(1)\n'
        original, skipped = contract(self.tree(src))
        self.assertEqual(sum(original.values()), 1)
        self.assertFalse(skipped)
        changed, added = contract(self.tree(src.replace(':= false', ':= true').replace('is_equal(1)', 'is_equal(2)')))
        self.assertTrue(original - changed)
        self.assertTrue(added)
        _, skipped = contract(self.tree('extends Node\nfunc test_value():\n  self.mark_as_skipped("reason")\n'))
        self.assertTrue(skipped)
        self.assertEqual(contract(self.tree(src + '  # self.mark_as_skipped("reason")\n')), (original, {}))
