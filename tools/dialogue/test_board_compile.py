import json
import tempfile
import unittest
from pathlib import Path

from .compiler import compile_dialogue
from .loader import DialogueError

ROOT = Path(__file__).resolve().parents[2]
PROGRAM = ROOT / "game/tests/dialogue/fixtures/board_compile/program.json"
CARDS = "정의/카드.yml"
ENTRY = "장면/시작.yml"
SOURCE = """A:
  이름: 먹물이름
  관찰: 흔적
  칸:
    범인: {종류: 인물, 선지: [{고정: 갑}, {고정: 을}, {참조: C.목격자}]}
B:
  이름: 신발이름
  관찰: 발자국
  칸:
    주인: {종류: 인물, 선지: [{참조: A.범인}, {고정: 갑}]}
C:
  이름: 목격담이름
  관찰: 증언
  칸:
    목격자: {종류: 인물, 선지: [{참조: B.주인}]}
"""


class BoardCompileTests(unittest.TestCase):
    def setUp(self):
        temp = ROOT / "build/tmp"
        temp.mkdir(parents=True, exist_ok=True)
        directory = tempfile.TemporaryDirectory(dir=temp)
        self.addCleanup(directory.cleanup)
        self.game = Path(directory.name)
        for file in ("정의/인물.yml", "정의/상태.yml", "정의/자원.yml"):
            self.write(file, "{}\n")
        self.write(
            "글/ko/첫장.yml",
            "먹물이름: 먹물\n신발이름: 신발\n목격담이름: 목격담\n"
            "흔적: 먹이 묻었다.\n발자국: 발자국이 있다.\n증언: 누군가 보았다.\n확인: 다시 살핀다.\n",
        )
        self.write(CARDS, SOURCE)
        defaults = Path(__file__).parent / "fixtures/stage_effect/연출기본값.yml"
        self.write("정의/연출기본값.yml", defaults.read_text(encoding="utf-8"))
        self.write(
            ENTRY,
            "- 무대 연출: {종류: 대기, 시간: 100000}\n"
            "- 카드획득: A\n- 카드획득: B\n- 카드획득: C\n"
            "- 서술: 확인\n- 카드획득: A\n- 엔딩: 끝\n",
        )

    def write(self, path, text):
        file = self.game / "대본" / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8", newline="\n")

    def fails(self, path, field, message):
        with self.assertRaisesRegex(DialogueError, message) as caught:
            compile_dialogue(self.game)
        location = caught.exception.location
        self.assertEqual(location.file, self.game / "대본" / path)
        self.assertEqual(location.field, field)
        self.assertGreater(location.line, 0)
        self.assertGreater(location.column, 0)

    def test_runner_fixture_includes_forward_and_mutual_candidates(self):
        self.assertEqual(
            json.loads(compile_dialogue(self.game)), json.loads(PROGRAM.read_bytes())
        )

    def test_rejects_bad_candidates_at_source(self):
        for address, message in [
            ("D.범인", "선언되지"),
            ("A.없음", "선언되지"),
            ("B.주인", "다른 카드"),
            ("A", "주소"),
            ("A.범인.추가", "주소"),
            ("A.", "ID"),
            ("1.범인", "ID"),
        ]:
            with self.subTest(address=address):
                self.write(CARDS, SOURCE.replace("A.범인", address))
                self.fails(CARDS, ("B", "칸", "주인", "선지", 0, "참조"), message)
        self.write(CARDS, SOURCE.replace("목격자: {종류: 인물", "목격자: {종류: 장소"))
        self.fails(CARDS, ("A", "칸", "범인", "선지", 2, "참조"), "종류")

    def test_rejects_duplicates_and_invalid_definitions(self):
        slot = ("A", "칸", "범인")
        for old, new, field, message in [
            ("B:", "A:", ("A",), "중복 키"),
            ("    범인:", "    범인: {}\n    범인:", slot, "중복 키"),
            ("먹물이름", "없는글", ("A", "이름"), "원문 키"),
            ("흔적", "없는글", ("A", "관찰"), "원문 키"),
            ("고정: 을", "고정: 갑", (*slot, "선지", 1, "고정"), "중복"),
            ("고정: 을", "고정: A.범인", (*slot, "선지", 1, "고정"), "ID"),
            ("고정: 을", "고정: 을, 참조: B.주인", (*slot, "선지", 1), "한 가지"),
        ]:
            with self.subTest(new=new):
                self.write(CARDS, SOURCE.replace(old, new))
                self.fails(CARDS, field, message)

    def test_command_requires_registered_card_and_is_reserved(self):
        self.write(ENTRY, "- 카드획득: D\n")
        self.fails(ENTRY, (0, "카드획득"), "선언되지")
        self.write("정의/인물.yml", "카드획득: {}\n")
        self.fails("정의/인물.yml", ("카드획득",), "예약어")
