from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path
from subprocess import CompletedProcess
from tempfile import TemporaryDirectory
from unittest import TestCase
from unittest.mock import patch

import check_game


class SearchOutputTests(TestCase):
    def setUp(self):
        tmp = check_game.BUILD / "tmp"
        tmp.mkdir(parents=True, exist_ok=True)
        self.work = Path(self.enterContext(TemporaryDirectory(dir=tmp)))
        self.log = self.work / "check.log"

    def run_export(self, status, output):
        process = CompletedProcess([], status, "시작 씬 한국어 번역 확인\n" + output)
        with patch("check_game.subprocess.run", return_value=process):
            check_game.check_export(
                "editor", "pack", self.work, self.work, {}, self.log
            )

    def test_success_prints_each_scene_and_keeps_json_in_log(self):
        summary = (
            "탐색 비용 · 완료 · 총 방문 3 · 간선 2\n"
            "탐색 비용 · 선택길 · 방문 2 · 간선 2\n"
            "탐색 비용 · 결말 · 방문 1 · 간선 0"
        )
        report = '{"complete":true,"visited":3,"edges":2}'
        with redirect_stdout(StringIO()) as console:
            self.run_export(0, summary + "\n" + report)
        self.assertIn(summary, console.getvalue())
        self.assertNotIn(report, console.getvalue())
        self.assertIn(summary + "\n" + report, self.log.read_text(encoding="utf-8"))

    def test_limit_keeps_costs_and_diagnostic_in_the_failure(self):
        output = (
            "탐색 비용 · 미완료 · 중단 시점까지\n"
            "탐색 비용 · 독립선택 · 방문 50000 · 간선 50000\n"
            '{"complete":false,"diagnostics":[{"kind":"incomplete","limit":"nodes"}]}'
        )
        with redirect_stdout(StringIO()), self.assertRaises(RuntimeError) as failure:
            self.run_export(1, output)
        self.assertIn(output, str(failure.exception))
        self.assertIn(output, self.log.read_text(encoding="utf-8"))
