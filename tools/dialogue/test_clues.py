import json
import tempfile
import unittest
from pathlib import Path

from .compiler import compile_dialogue
from .loader import DialogueError
from .schema import load_definitions

TEMP = Path(__file__).resolve().parents[2] / "build" / "tmp"
CLUES = "정의/전역단서.yml"
STATES = "정의/상태.yml"
ENTRY = "장면/시작.yml"
MARK = "시험표식: {타입: 논리, 기본값: false}\n"


class ClueTests(unittest.TestCase):
    def setUp(self):
        TEMP.mkdir(parents=True, exist_ok=True)
        directory = tempfile.TemporaryDirectory(dir=TEMP)
        self.addCleanup(directory.cleanup)
        self.game = Path(directory.name)
        self.script = self.game / "대본"
        for file in ("정의/인물.yml", STATES, "정의/자원.yml", "글/ko/첫장.yml"):
            self._write(file, "{}\n")
        self._write(ENTRY, "- 엔딩: 마침\n")

    def _write(self, path, source):
        file = self.script / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(source, encoding="utf-8", newline="\n")

    def _fails(self, file, field, message):
        with self.assertRaisesRegex(DialogueError, message) as caught:
            compile_dialogue(self.game)
        location = caught.exception.location
        self.assertEqual(location.file, self.script / file)
        self.assertEqual(location.field, field)
        return location

    def test_even_unused_clues_need_display_names(self):
        self._write(CLUES, MARK)
        self._fails(CLUES, ("시험표식",), "원문 키 '시험표식'가 없습니다")

    def test_compiles_acquisition_and_clue_reads_separately_from_variables(self):
        self._write(CLUES, MARK)
        self._write(STATES, MARK)  # 같은 이름도 단서.가 없으면 일반 상태다.
        self._write("글/ko/첫장.yml", "시험표식: 표식\n표식보기: 표식을 살펴본다.\n")
        self._write(
            ENTRY,
            "- 선택:\n"
            "    - {글: 표식보기, 조건: 단서.시험표식 != true and 시험표식 == false, 이동: 표식발견}\n",
        )
        self._write("장면/표식발견.yml", "- 단서획득: 시험표식\n- 이동: 갈림길\n")
        self._write(
            "장면/갈림길.yml",
            "- 분기:\n"
            "    - {조건: 단서.시험표식 == true, 이동: 기억길}\n"
            "    - {이동: 초행길}\n",
        )
        for scene in ("기억길", "초행길"):
            self._write(f"장면/{scene}.yml", f"- 엔딩: {scene}\n")

        bundle = json.loads(compile_dialogue(self.game))
        record = {"시험표식": {"타입": "논리", "기본값": False}}
        self.assertEqual(bundle["clues"], record)
        self.assertIs(bundle["clues"]["시험표식"]["기본값"], False)
        self.assertEqual(bundle["variables"], record)
        self.assertEqual(load_definitions(self.game).clues, record)
        self.assertEqual(
            bundle["scenes"]["표식발견"],
            [{"op": "단서획득", "값": "시험표식"}, {"op": "이동", "값": "갈림길"}],
        )
        self.assertEqual(
            bundle["scenes"]["갈림길"][0]["값"],
            [
                {"조건": ["==", "단서.시험표식", True], "이동": "기억길"},
                {"이동": "초행길"},
            ],
        )
        self.assertEqual(
            bundle["scenes"]["시작"][0]["값"][0]["조건"],
            ["and", ["!=", "단서.시험표식", True], ["==", "시험표식", False]],
        )

    def test_run_variables_use_the_existing_assignment_and_condition_syntax(self):
        self._write(
            STATES,
            "사망: {타입: 논리, 기본값: false, 범위: 회차}\n"
            "횟수: {타입: 정수, 기본값: 0, 최소: 0, 최대: 2, 범위: 회차}\n"
            "경로: {타입: 문자열열거, 기본값: 처음, 허용값: [처음, 복귀], 범위: 회차}\n",
        )
        self._write("글/ko/첫장.yml", "돌아가기: 다시 간다.\n")
        self._write(
            ENTRY,
            "- 설정: {사망: true, 경로: 복귀}\n"
            "- 선택: [{글: 돌아가기, 조건: 사망 == true, 더함: {횟수: 1}}]\n"
            '- 분기: [{조건: 횟수 >= 1 and 경로 == "복귀", 이동: 끝}, {이동: 시작}]\n',
        )
        self._write("장면/끝.yml", "- 엔딩: 끝\n")
        program = json.loads(compile_dialogue(self.game))
        self.assertEqual(program["variables"], load_definitions(self.game).variables)
        for name in ("사망", "횟수", "경로"):
            self.assertEqual(program["variables"][name]["범위"], "회차")
        commands = program["scenes"]["시작"]
        self.assertEqual(commands[0]["값"], {"사망": True, "경로": "복귀"})
        self.assertEqual(commands[1]["값"][0]["더함"], {"횟수": 1})
        self.assertEqual(
            commands[2]["값"][0]["조건"],
            ["and", [">=", "횟수", 1], ["==", "경로", "복귀"]],
        )

    def test_rejects_invalid_scope_and_run_clue_collisions(self):
        self._write(CLUES, MARK)
        run = "시험표식: {타입: 논리, 기본값: false, 범위: 회차}\n"
        self._write(STATES, run)
        self._fails(STATES, ("시험표식",), "전역 단서와 겹칩니다")
        with self.assertRaisesRegex(DialogueError, "전역 단서와 겹칩니다"):
            load_definitions(self.game)
        self._write(STATES, run.replace("시험표식", "단서.시험표식"))
        self._fails(STATES, ("단서.시험표식",), "예약 접두어")
        for scope in ("일반", "전역", "true", "[]", ""):
            with self.subTest(scope=scope):
                self._write(
                    STATES, run.replace("시험표식", "사망").replace("회차", scope)
                )
                self._fails(STATES, ("사망", "범위"), "회차만|스칼라")

    def test_rejects_bad_declarations_at_the_clue_field(self):
        cases = [
            (MARK * 2, ("시험표식",), "중복 키"),
            (MARK.replace("시험표식", "시험.표식"), ("시험.표식",), "ID"),
            (MARK.replace("논리", "정수"), ("시험표식", "타입"), "논리만"),
            (MARK.replace("논리", "[]"), ("시험표식", "타입"), "스칼라"),
            (MARK.replace("false", "true"), ("시험표식", "기본값"), "false만"),
            (MARK.replace("false", "0"), ("시험표식", "기본값"), "false만"),
            (MARK.replace(", 기본값: false", ""), ("시험표식",), "필수 필드 '기본값'"),
        ]
        for source, field, message in cases:
            with self.subTest(source=source):
                self._write(CLUES, source)
                self._fails(CLUES, field, message)

    def test_five_clues_are_allowed_but_sixth_is_located(self):
        first_five = "".join(MARK.replace("시험표식", f"표식{i}") for i in range(5))
        self._write(CLUES, first_five)
        self._write("글/ko/첫장.yml", "".join(f"표식{i}: 표식 {i}\n" for i in range(5)))
        bundle = json.loads(compile_dialogue(self.game))
        self.assertEqual(set(bundle["clues"]), {f"표식{i}" for i in range(5)})
        self.assertEqual(bundle["variables"], {})
        self._write(CLUES, first_five + MARK)
        location = self._fails(CLUES, ("시험표식",), "최대 5개")
        self.assertEqual((location.line, location.column), (6, 1))

    def test_rejects_acquisition_of_an_undeclared_or_malformed_id(self):
        self._write(STATES, MARK)
        self._write(ENTRY, "- 단서획득: 시험표식\n")
        self._fails(ENTRY, (0, "단서획득"), "전역 단서 .* 선언되지")
        self._write(CLUES, MARK)
        self._write(ENTRY, "- 단서획득: 단서.시험표식\n")
        self._fails(ENTRY, (0, "단서획득"), "ID")

    def test_rejects_undeclared_and_non_boolean_comparisons(self):
        self._write(CLUES, MARK)
        cases = [
            ("단서.누락 == true", "전역 단서 .* 선언되지"),
            ("단서.시험표식.하위 == false", "전역 단서 .* 선언되지"),
            ("단서.시험표식 == 0", "타입은 논리"),
            ("단서.시험표식 > false", "순서 비교"),
        ]
        for expression, message in cases:
            with self.subTest(expression=expression):
                self._write(
                    ENTRY,
                    f"- 분기: [{{조건: {expression}, 이동: 시작}}, {{이동: 시작}}]\n",
                )
                self._fails(ENTRY, (0, "분기", 0, "조건"), message)

    def test_rejects_the_reserved_prefix_in_variables_and_assignments(self):
        self._write(CLUES, MARK)
        self._write(STATES, MARK.replace("시험표식", "단서.시험표식"))
        self._fails(STATES, ("단서.시험표식",), "예약 접두어")
        self._write(STATES, "{}\n")
        self._write("글/ko/첫장.yml", "표식보기: 표식을 살펴본다.\n")
        for op, value in (("설정", "true"), ("더함", "1")):
            with self.subTest(op=op):
                change = f"{op}: {{단서.시험표식: {value}}}"
                self._write(ENTRY, f"- {change}\n")
                self._fails(ENTRY, (0, op, "단서.시험표식"), "일반 대입")
                self._write(ENTRY, f"- 선택: [{{글: 표식보기, {change}}}]\n")
                self._fails(ENTRY, (0, "선택", 0, op, "단서.시험표식"), "일반 대입")

    def test_rejects_character_id_that_shadows_acquisition(self):
        file = "정의/인물.yml"
        self._write(file, "단서획득: {이름: 이름, 표정: [], 설명: 인물}\n")
        self._fails(file, ("단서획득",), "명령 예약어")
