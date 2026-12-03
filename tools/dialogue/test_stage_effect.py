import hashlib
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from .compiler import compile_dialogue
from .loader import DialogueError
from .test_compile import ENTRY, TEMP, VALID

DEFINITION = "정의/연출기본값.yml"
FIXTURE_DEFAULTS = Path(__file__).parent / "fixtures/stage_effect/연출기본값.yml"
PROJECT_DEFAULTS = Path(__file__).resolve().parents[2] / "game" / "대본" / DEFINITION


class StageEffectTests(unittest.TestCase):
    def setUp(self):
        TEMP.mkdir(parents=True, exist_ok=True)
        directory = tempfile.TemporaryDirectory(dir=TEMP)
        self.addCleanup(directory.cleanup)
        self.game = Path(directory.name) / "game"
        shutil.copytree(VALID, self.game)
        self.script = self.game / "대본"
        self.entry = (self.script / ENTRY).read_text(encoding="utf-8")
        self.defaults = FIXTURE_DEFAULTS.read_text(encoding="utf-8")
        self._write(DEFINITION, self.defaults)

    def _write(self, relative, source):
        (self.script / relative).write_text(source, encoding="utf-8", newline="\n")

    def _compile(self):
        return json.loads(compile_dialogue(self.game))

    def _fails(self, relative, field, message):
        with self.assertRaisesRegex(DialogueError, message) as caught:
            compile_dialogue(self.game)
        location = caught.exception.location
        self.assertEqual(location.file, self.script / relative)
        self.assertEqual(location.field, field)
        return location

    def test_compiles_all_kinds_and_applies_defaults_only_to_omitted_fields(self):
        self._write(
            ENTRY,
            "- 무대 연출: {종류: 전환, 배경: 객잔, 시간: 400, 기다림: true}\n"
            "- 무대 연출: {종류: 대기, 시간: 2147483647}\n"
            "- 무대 연출: {종류: 흔들림, 시간: 0, 폭: 0, 기다림: false}\n"
            "- 무대 연출: {종류: 흔들림, 시간: 250}\n"
            "- 무대 연출: {종류: 번쩍임, 시간: 140}\n"
            "- 무대 연출: {종류: 등장, 인물: 설화, 표정: 웃음, 방향: 왼쪽}\n"
            "- 무대 연출: {종류: 퇴장, 인물: 설화, 방향: 오른쪽, 시간: 0}\n"
            "- 무대 연출: {종류: 음악 시작, 음악: 평온, 시간: 800}\n"
            "- 무대 연출: {종류: 음악 정지, 시간: 300}\n"
            "- 무대 연출: {종류: 음량, 목표: 50, 시간: 100}\n"
            '- 무대 연출: {종류: 번쩍임, 시간: 80, 색: "#aAbBcC", 밝기: 100}\n'
            + self.entry,
        )
        expected = [
            {
                "종류": "전환",
                "배경": "객잔",
                "시간": 400,
                "기다림": True,
                "색": "#000000",
            },
            {"종류": "대기", "시간": 2147483647},
            {"종류": "흔들림", "시간": 0, "폭": 0, "기다림": False},
            {"종류": "흔들림", "시간": 250, "폭": 2, "기다림": False},
            {
                "종류": "번쩍임",
                "시간": 140,
                "색": "#FFFFFF",
                "밝기": 70,
                "기다림": False,
            },
            {
                "종류": "등장",
                "인물": "설화",
                "표정": "웃음",
                "방향": "왼쪽",
                "시간": 300,
                "기다림": False,
            },
            {
                "종류": "퇴장",
                "인물": "설화",
                "방향": "오른쪽",
                "시간": 0,
                "기다림": False,
            },
            {"종류": "음악 시작", "음악": "평온", "시간": 800, "기다림": False},
            {"종류": "음악 정지", "시간": 300, "기다림": False},
            {"종류": "음량", "목표": 50, "시간": 100, "기다림": False},
            {
                "종류": "번쩍임",
                "시간": 80,
                "색": "#aAbBcC",
                "밝기": 100,
                "기다림": False,
            },
        ]
        bundle = self._compile()
        commands = bundle["scenes"]["시작"]
        self.assertEqual(
            commands[:11], [{"op": "무대 연출", "값": value} for value in expected]
        )
        self.assertEqual(
            commands[11:], json.loads(compile_dialogue(VALID))["scenes"]["시작"]
        )
        self.assertIs(type(commands[0]["값"]["시간"]), int)
        self.assertIs(commands[0]["값"]["기다림"], True)
        self.assertIs(commands[3]["값"]["기다림"], False)
        self.assertEqual(bundle["stage_defaults"], {"music_volume": 100})

        self._write(
            DEFINITION,
            self.defaults.replace("false", "true")
            .replace("#000000", "#112233")
            .replace("시간: 300", "시간: 425")
            .replace("폭: 2", "폭: 12")
            .replace("#FFFFFF", "#FFEEDD")
            .replace("밝기: 70", "밝기: 30")
            .replace("초기값: 100", "초기값: 45"),
        )
        edited = self._compile()
        self.assertEqual(edited["stage_defaults"], {"music_volume": 45})
        for index in (3, 4, 5, 6, 7, 8, 9, 10):
            expected[index]["기다림"] = True
        expected[0]["색"] = "#112233"
        expected[3]["폭"] = 12
        expected[4].update({"색": "#FFEEDD", "밝기": 30})
        expected[5]["시간"] = 425
        self.assertEqual(
            edited["scenes"]["시작"][:11],
            [{"op": "무대 연출", "값": value} for value in expected],
        )

    def test_emits_metadata_when_only_the_definition_file_is_added_to_v0(self):
        with_defaults = self._compile()
        (self.script / DEFINITION).unlink()
        legacy = compile_dialogue(self.game)
        # 이 기능을 추가하기 전 v0 컴파일러의 출력 바이트.
        self.assertEqual(
            hashlib.sha256(legacy).hexdigest(),
            "02d12a8f15b91120d1a3bb6d0aacc617eaaef0c0c9bab8108510b3a9dc3b6f85",
        )
        self.assertEqual(with_defaults.pop("stage_defaults"), {"music_volume": 100})
        self.assertEqual(with_defaults, json.loads(legacy))

    def test_accepts_editable_project_defaults(self):
        shutil.copyfile(PROJECT_DEFAULTS, self.script / DEFINITION)
        self._write(ENTRY, "- 무대 연출: {종류: 흔들림, 시간: 0}\n" + self.entry)
        self.assertIn("stage_defaults", self._compile())

    def test_requires_the_definition_file_for_stage_effects(self):
        (self.script / DEFINITION).unlink()
        self._write(ENTRY, "- 무대 연출: {종류: 대기, 시간: 0}\n" + self.entry)
        self._fails(ENTRY, (0, "무대 연출"), "정의/연출기본값.yml")

    def test_rejects_invalid_defaults_at_the_definition(self):
        for old, new, field, reason in (
            ("공통: {기다림: false}\n", "", ("공통",), "필수 필드"),
            ("공통: {기다림: false}", "공통: []", ("공통",), "매핑"),
            ("false", "False", ("공통", "기다림"), "true 또는 false"),
            ('색: "#000000"', "", ("전환", "색"), "필수 필드"),
            ("#000000", "#xyzxyz", ("전환", "색"), "#RRGGBB"),
            ("폭: 2", "폭: 101", ("흔들림", "폭"), "0~100"),
            ("밝기: 70", "밝기: []", ("번쩍임", "밝기"), "스칼라"),
            ("시간: 300", "시간: -1", ("등장", "시간"), "0~2147483647"),
            ("초기값: 100", "초기값: -1", ("음량", "초기값"), "0~100"),
            ("초기값: 100", "목표: 100", ("음량", "목표"), "허용되지 않는"),
            ("폭: 2", "폭: 2, 폭: 3", ("흔들림", "폭"), "중복 키"),
            ("음량: ", "바람: ", ("바람",), "허용되지 않는"),
        ):
            with self.subTest(new=new, field=field):
                self.assertIn(old, self.defaults)
                self._write(DEFINITION, self.defaults.replace(old, new))
                self._fails(DEFINITION, field, reason)

    def test_rejects_invalid_effects_at_the_command_field(self):
        for args, field, reason in (
            ("[]", (), "매핑"),
            ("{}", ("종류",), "필수 필드"),
            ("{종류: 바람}", ("종류",), "알 수 없습니다"),
            ("{종류: 전환, 시간: 1}", ("배경",), "필수 필드"),
            ("{종류: 전환, 배경: 평온, 시간: 1}", ("배경",), "배경 ID"),
            ("{종류: 음악 시작, 음악: 객잔, 시간: 1}", ("음악",), "음악 ID"),
            ("{종류: 대기}", ("시간",), "필수 필드"),
            ("{종류: 대기, 시간: 1, 기다림: false}", ("기다림",), "허용되지 않는"),
            ("{종류: 음악 정지, 시간: 1, 음악: 평온}", ("음악",), "허용되지 않는"),
            ("{종류: 대기, 시간: 2147483648}", ("시간",), "32비트 정수"),
            ("{종류: 대기, 시간: -1}", ("시간",), "0~2147483647"),
            ("{종류: 대기, 시간: 0x10}", ("시간",), "십진 정수"),
            ("{종류: 대기, 시간: 1, 시간: 2}", ("시간",), "중복 키"),
            ("{종류: 흔들림, 시간: 1, 폭: 101}", ("폭",), "0~100"),
            ('{종류: 번쩍임, 시간: 1, 색: "#FFFFFF00"}', ("색",), "#RRGGBB"),
            ("{종류: 번쩍임, 시간: 1, 밝기: 1.0}", ("밝기",), "십진 정수"),
            ("{종류: 음악 정지, 시간: 1, 기다림: yes}", ("기다림",), "true 또는 false"),
            ("{종류: 등장, 인물: 설화, 방향: 왼쪽}", ("표정",), "필수 필드"),
            ("{종류: 등장, 인물: 설화, 표정: 누락, 방향: 왼쪽}", ("표정",), "표정 ID"),
            ("{종류: 퇴장, 인물: 누락, 방향: 왼쪽}", ("인물",), "인물.yml"),
            ("{종류: 퇴장, 인물: 설화, 방향: 위}", ("방향",), "왼쪽 또는 오른쪽"),
            ("{종류: 음량, 시간: 0}", ("목표",), "필수 필드"),
            ("{종류: 음량, 목표: 101, 시간: 0}", ("목표",), "0~100"),
        ):
            with self.subTest(args=args):
                self._write(ENTRY, f"- 배경: 객잔\n- 무대 연출: {args}\n" + self.entry)
                location = self._fails(ENTRY, (1, "무대 연출", *field), reason)
                self.assertEqual(location.line, 2)
