import json
import tempfile
import unittest
from pathlib import Path

from .compiler import compile_dialogue
from .loader import DialogueError

TEMP = Path(__file__).resolve().parents[2] / "build" / "tmp"
ENTRY = "장면/시작.yml"
TEXT = "글/ko/시험.yml"


class RegressionSchemaTests(unittest.TestCase):
    def setUp(self):
        TEMP.mkdir(parents=True, exist_ok=True)
        directory = tempfile.TemporaryDirectory(dir=TEMP)
        self.addCleanup(directory.cleanup)
        self.game = Path(directory.name)
        self.script = self.game / "대본"
        self.write("정의/인물.yml", "설화: {이름: 이름, 표정: [], 설명: 시험}")
        self.write("정의/상태.yml", "{}")
        self.write("정의/자원.yml", "{}")
        self.write(TEXT, "이름: 설화\n대사글: 안녕하세요.")

    def write(self, file, source):
        path = self.script / file
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(source, encoding="utf-8", newline="\n")

    def rejected(self, file, field, message):
        with self.assertRaisesRegex(DialogueError, message) as caught:
            compile_dialogue(self.game)
        location = caught.exception.location
        self.assertEqual((location.file, location.field), (self.script / file, field))
        return str(caught.exception)

    def test_checkpoint_needs_display_name(self):
        self.write(ENTRY, "- 복귀점: A\n- 설화: 대사글")
        self.rejected(ENTRY, (0, "복귀점"), "원문 키 'A'가 없습니다")

    def test_compiles_declarations_and_both_regression_forms(self):
        self.write(
            TEXT,
            "이름: 설화\n대사글: 안녕하세요.\n서술글: 조용하다.\n"
            "경매_A: 입구\n경매_B: 경매장\n경매_C: 출구\n"
            "재시도: 다시 시도한다.\n후퇴: 이전 구간으로 돌아간다.\n완주: 마무리한다.",
        )
        self.write(ENTRY, "- 복귀점: 경매_A\n- 설화: 대사글\n- 이동: 경매")
        self.write(
            "장면/경매.yml",
            "- 복귀점: 경매_B\n- 서술: 서술글\n- 복귀점: 경매_C\n"
            "- 선택: [{글: 재시도, 이동: A_실패}, {글: 후퇴, 이동: 실패}, {글: 완주}]\n"
            "- 엔딩: 마침",
        )
        # 아직 읽지 않은 장면의 선언도 참조할 수 있다.
        self.write("장면/A_실패.yml", "- 강제회귀: 경매_C")
        self.write("장면/실패.yml", "- 강제회귀: {구간: 경매_A, 과거: true}")
        program = json.loads(compile_dialogue(self.game))
        self.assertEqual(
            program["scenes"],
            {
                "시작": [
                    {"op": "복귀점", "값": "경매_A"},
                    {"op": "대사", "인물": "설화", "글": "대사글"},
                    {"op": "이동", "값": "경매"},
                ],
                "경매": [
                    {"op": "복귀점", "값": "경매_B"},
                    {"op": "대사", "인물": None, "글": "서술글"},
                    {"op": "복귀점", "값": "경매_C"},
                    {
                        "op": "선택",
                        "값": [
                            {"글": "재시도", "이동": "A_실패"},
                            {"글": "후퇴", "이동": "실패"},
                            {"글": "완주"},
                        ],
                    },
                    {"op": "엔딩", "값": "마침"},
                ],
                "A_실패": [{"op": "강제회귀", "값": {"구간": "경매_C", "과거": False}}],
                "실패": [{"op": "강제회귀", "값": {"구간": "경매_A", "과거": True}}],
            },
        )
        self.assertIs(program["scenes"]["A_실패"][0]["값"]["과거"], False)
        self.assertIs(program["scenes"]["실패"][0]["값"]["과거"], True)

    def test_rejects_missing_extra_and_wrong_past_options(self):
        for value, field, message in (
            ("{구간: A}", "과거", "필수 필드"),
            ("{과거: true}", "구간", "필수 필드"),
            ("{구간: A, 과거: true, 옵션: true}", "옵션", "허용되지 않는 필드"),
            ("{구간: A, 과거: false}", "과거", "true만"),
            ("{구간: A, 과거: True}", "과거", "true만"),
            ("{구간: A, 과거: yes}", "과거", "true만"),
            ("{구간: A, 과거: 1}", "과거", "true만"),
            ("{구간: A, 과거: [true]}", "과거", "스칼라 문자열"),
        ):
            with self.subTest(value=value):
                self.write(ENTRY, f"- 강제회귀: {value}")
                self.rejected(ENTRY, (0, "강제회귀", field), message)

    def test_rejects_invalid_id_shapes(self):
        for op, value, field, message in (
            ("복귀점", "A.B", (), "형식이 잘못"),
            ("복귀점", "[A]", (), "스칼라 문자열"),
            ("강제회귀", "2구간", (), "형식이 잘못"),
            ("강제회귀", "[A]", (), "스칼라 문자열"),
            ("강제회귀", "{구간: A.B, 과거: true}", ("구간",), "형식이 잘못"),
            ("강제회귀", "{구간: [A], 과거: true}", ("구간",), "스칼라 문자열"),
        ):
            with self.subTest(op=op, value=value):
                self.write(ENTRY, f"- {op}: {value}")
                self.rejected(ENTRY, (0, op, *field), message)

    def test_rejects_undeclared_targets_in_both_forms(self):
        for value, field in (("누락", ()), ("{구간: 누락, 과거: true}", ("구간",))):
            with self.subTest(value=value):
                self.write(ENTRY, f"- 복귀점: A\n- 설화: 대사글\n- 강제회귀: {value}")
                self.rejected(ENTRY, (2, "강제회귀", *field), "'누락'이 선언되지")

    def test_rejects_duplicate_declarations_across_scenes(self):
        self.write(ENTRY, "- 복귀점: A\n- 설화: 대사글")
        self.write(TEXT, "이름: 설화\n대사글: 안녕하세요.\n다음글: 다시 만났다.")
        other = "장면/후속/다음.yml"
        self.write(other, "- 복귀점: A\n- 서술: 다음글")
        message = self.rejected(other, (0, "복귀점"), "이미 선언됐습니다")
        self.assertIn("시작.yml:1:", message)
        self.assertIn("($[1].복귀점)", message)

    def test_rejects_declarations_not_immediately_followed_by_same_scene_input(self):
        self.write("장면/다음.yml", "- 서술: 대사글")
        for following in ("", "- 이동: 다음", "- 엔딩: 마침", "- 강제회귀: A"):
            with self.subTest(following=following):
                self.write(ENTRY, f"- 복귀점: A\n{following}")
                message = self.rejected(ENTRY, (0, "복귀점"), "바로 다음에 같은 장면")
                self.assertIn("시작.yml:1:3 ($[1].복귀점)", message)

    def test_rejects_both_commands_in_registered_fragments(self):
        self.write(ENTRY, "- 엔딩: 마침")
        (self.game / "module.tscn").write_text(
            '[gd_scene format=3]\n\n[node name="TestModule" type="Node"]\n',
            encoding="utf-8",
            newline="\n",
        )
        self.write(
            "정의/모듈.yml",
            "지도: {씬: res://module.tscn, 인자형: {}, 대사조각: [안내], "
            "결과형: {}, 결과: [{}], 저장판: 1}",
        )
        fragment = "장면/안내.yml"
        for op in ("복귀점", "강제회귀"):
            with self.subTest(op=op):
                self.write(fragment, f"- {op}: A\n- 설화: 대사글")
                self.rejected(fragment, (0, op), "대사 조각에는")

    def test_reserves_both_command_names(self):
        file = "정의/인물.yml"
        for op in ("복귀점", "강제회귀"):
            with self.subTest(op=op):
                self.write(file, f"{op}: {{이름: 이름, 표정: [], 설명: 시험}}")
                self.rejected(file, (op,), "명령 예약어")
