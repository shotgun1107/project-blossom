import shutil
import subprocess
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

from .loader import DialogueError
from .script_diff import compare

ROOT = Path(__file__).resolve().parents[2]
FIXTURES = Path(__file__).parent / "fixtures" / "script_diff"


class ScriptDiffTests(unittest.TestCase):
    def setUp(self):
        temporary = ROOT / "build" / "tmp"
        temporary.mkdir(parents=True, exist_ok=True)
        self.work = Path(self.enterContext(TemporaryDirectory(dir=temporary)))
        shutil.copytree(FIXTURES, self.work, dirs_exist_ok=True)
        self.manuscript = self.work / "원고.md"
        self.mapping = self.work / "대응표.yml"
        self.texts = self.work / "글.yml"

    def run_cli(self):
        return subprocess.run(
            [
                sys.executable,
                "-X",
                "utf8",
                "-m",
                "tools.dialogue.script_diff",
                "--manuscript",
                str(self.manuscript),
                "--mapping",
                str(self.mapping),
                "--texts",
                str(self.texts),
            ],
            cwd=ROOT,
            capture_output=True,
            encoding="utf-8",
        )

    def test_matching_cli_accepts_both_separators_and_ignores_non_display_lines(self):
        result = self.run_cli()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("일치", result.stdout)

    def test_whitespace_in_display_text_and_choice_conditions(self):
        line = "비가 내렸다."
        source = self.manuscript.read_text(encoding="utf-8").replace(line, f" {line} ")
        text = self.texts.read_text(encoding="utf-8").replace(line, f"' {line} '")
        self.manuscript.write_text(source, encoding="utf-8")
        self.texts.write_text(text, encoding="utf-8")
        self.assertEqual(compare([self.manuscript], self.mapping, [self.texts]), [])
        self.manuscript.write_text(source + "선택 조건 ①｜   \n", encoding="utf-8")
        result = self.run_cli()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(f"{self.manuscript}:21:1 ($) 원고 표기 오류", result.stderr)

    def test_cli_reports_missing_added_and_one_space_change(self):
        text = self.texts.read_text(encoding="utf-8")
        text = text.replace("객잔_서술: 비가 내렸다.\n", "")
        text = text.replace("제가 뜯었습니다.", "제가  뜯었습니다.")
        self.texts.write_text(text + "객잔_추가: 없던 문구다.\n", encoding="utf-8")

        result = self.run_cli()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(f"누락 {self.manuscript}:9 · 글 키 '객잔_서술'", result.stderr)
        self.assertIn(f"변경 {self.manuscript}:7 · 글 키 '객잔_대사'", result.stderr)
        self.assertIn("추가 원고 위치 없음 · 글 키 '객잔_추가'", result.stderr)
        self.assertIn(f"{self.texts}:4:1", result.stderr)

    def test_missing_mapping_and_stale_mapping_are_reported(self):
        mapping = self.mapping.read_text(encoding="utf-8")
        self.mapping.write_text(mapping.replace("  9:", "  8:"), encoding="utf-8")
        missing, added = compare([self.manuscript], self.mapping, [self.texts])
        self.assertIn(f"누락 {self.manuscript}:9 · 글 키 없음", missing)
        self.assertIn(f"추가 원고 표시 문구 없음 ({self.manuscript}:8)", added)
        self.assertIn("글 키 '객잔_서술'", added)

    def test_yaml_is_compared_after_decoding_its_line_breaks(self):
        text = self.texts.read_text(encoding="utf-8").replace(
            "비가 내렸다.", ">-\n  비가\n  내렸다."
        )
        self.texts.write_text(text, encoding="utf-8")
        self.assertEqual(compare([self.manuscript], self.mapping, [self.texts]), [])

        self.texts.write_text(text.replace(">-", "|-"), encoding="utf-8")
        (difference,) = compare([self.manuscript], self.mapping, [self.texts])
        self.assertIn(f"변경 {self.manuscript}:9", difference)
        self.assertIn(r"비가\n내렸다.", difference)

    def test_malformed_manuscript_reports_original_line(self):
        for invalid in (
            "탐정 구분 기호 없는 문장",
            "｜문장",
            "선택지｜문구",
            "그 밖에는 →",
            "상태｜직후",
        ):
            with self.subTest(invalid=invalid):
                self.manuscript.write_text(
                    f"# 객잔\n\n메모｜작가 메모\n{invalid}\n", encoding="utf-8"
                )
                with self.assertRaises(DialogueError) as caught:
                    compare([self.manuscript], self.mapping, [self.texts])
                self.assertEqual(caught.exception.location.file, self.manuscript)
                self.assertEqual(caught.exception.location.line, 4)
                self.assertIn("원고 표기 오류", str(caught.exception))

    def test_only_existing_episode_starts_supply_titles(self):
        scenes = self.work / "장면" / "0장" / "광산"
        scenes.mkdir(parents=True)
        (scenes / "제0장_광산_시작.yml").write_text(
            "- 서술: 객잔_서술", encoding="utf-8"
        )
        texts = self.work / "글" / "ko" / "광산.yml"
        texts.parent.mkdir(parents=True)
        original = self.texts.read_text(encoding="utf-8")
        title = "제0장_광산_시작_편제목: 〈광산〉\n"
        texts.write_text(original + title, encoding="utf-8")
        self.assertEqual(compare([self.manuscript], self.mapping, [texts]), [])
        texts.write_text(
            original.replace("비가 내렸다.", "비가 그쳤다.")
            + title
            + "제0장_미등록_시작_편제목: 〈미등록〉\n",
            encoding="utf-8",
        )
        changed, extra = compare([self.manuscript], self.mapping, [texts])
        self.assertIn("변경", changed)
        self.assertIn("추가 원고 위치 없음 · 글 키 '제0장_미등록_시작_편제목'", extra)

    def test_only_declared_character_name_keys_are_excluded(self):
        text = self.texts.read_text(encoding="utf-8")
        self.texts.write_text(
            text + "탐정_이름: 탐정\n인물_미등록: 단역\n", encoding="utf-8"
        )
        characters = self.work / "인물.yml"
        characters.write_text(
            "탐정: {이름: 탐정_이름, 표정: [], 설명: 조사하는 사람}\n", encoding="utf-8"
        )
        (difference,) = compare(
            [self.manuscript], self.mapping, [self.texts], characters
        )
        self.assertIn("추가 원고 위치 없음 · 글 키 '인물_미등록'", difference)

    def test_notice_names_require_declarations_not_just_references(self):
        definitions = self.work / "정의"
        definitions.mkdir()
        characters = definitions / "인물.yml"
        characters.write_text("{}", encoding="utf-8")
        (definitions / "전역단서.yml").write_text(
            "첫익사: {타입: 논리, 기본값: false}\n", encoding="utf-8"
        )
        scenes = self.work / "장면" / "다리"
        scenes.mkdir(parents=True)
        (scenes / "시작.yml").write_text(
            "- 복귀점: 다리1514\n- 서술: 객잔_서술\n"
            "- 단서획득: 미등록단서\n- 강제회귀: 미등록복귀점\n",
            encoding="utf-8",
        )
        with self.texts.open("a", encoding="utf-8") as file:
            file.write('다리1514: "15:14"\n첫익사: 첫 익사\n')
        self.assertEqual(
            compare([self.manuscript], self.mapping, [self.texts], characters), []
        )
        with self.texts.open("a", encoding="utf-8") as file:
            file.write("미등록단서: 단서\n미등록복귀점: 다리\n")
        differences = compare([self.manuscript], self.mapping, [self.texts], characters)
        self.assertEqual(len(differences), 2)
        self.assertIn("추가 원고 위치 없음 · 글 키 '미등록단서'", differences[0])
        self.assertIn("추가 원고 위치 없음 · 글 키 '미등록복귀점'", differences[1])

    def test_mapping_rejects_reused_text_key(self):
        mapping = self.mapping.read_text(encoding="utf-8")
        self.mapping.write_text(mapping + "  13: 객잔_대사\n", encoding="utf-8")
        with self.assertRaises(DialogueError) as caught:
            compare([self.manuscript], self.mapping, [self.texts])
        self.assertEqual(caught.exception.location.file, self.mapping)
        self.assertEqual(caught.exception.location.line, 6)
        self.assertIn("글 키 '객잔_대사'", str(caught.exception))
