import json
import shutil
import tempfile
import unittest
from pathlib import Path

from .compiler import compile_dialogue, compile_with_texts
from .loader import DialogueError

VALID = Path(__file__).parent / "fixtures" / "compile" / "valid"
TEMP = Path(__file__).resolve().parents[2] / "build" / "tmp"
ENTRY = "장면/시작.yml"
TEXT = "글/ko/첫장.yml"


class CompileTests(unittest.TestCase):
    def setUp(self):
        TEMP.mkdir(parents=True, exist_ok=True)
        directory = tempfile.TemporaryDirectory(dir=TEMP)
        self.addCleanup(directory.cleanup)
        self.game = Path(directory.name) / "game"
        self.script = self.game / "대본"
        shutil.copytree(VALID, self.game)

    def _write(self, path, source):
        file = self.script / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(source, encoding="utf-8", newline="\n")
        return file

    def _fails(self, file, field, message):
        with self.assertRaisesRegex(DialogueError, message) as caught:
            compile_dialogue(self.game)
        self.assertEqual(caught.exception.location.file, self.script / file)
        self.assertEqual(caught.exception.location.field, field)
        return str(caught.exception)

    def test_ending_title_only_changes_translations(self):
        before, _ = compile_with_texts(self.game)
        self._write("글/ko/엔딩.yml", "엔딩제목_여정: 먼 길\n")
        after, texts = compile_with_texts(self.game)
        self.assertEqual(before, after)
        self.assertEqual(texts["엔딩제목_여정"].value, "먼 길")

    def test_emits_the_v0_contract_and_preserves_order(self):
        actual = json.loads(compile_dialogue(self.game))
        self.assertEqual(
            actual,
            {
                "format": 0,
                "entry": "시작",
                "characters": {
                    "설화": {
                        "이름": "인물_공용",
                        "표정": ["기본", "웃음"],
                        "설명": "객잔 손님",
                    },
                    "채운": {
                        "이름": "인물_공용",
                        "표정": ["기본"],
                        "설명": "객잔 주인",
                    },
                },
                "variables": {
                    "호감.설화": {"타입": "정수", "기본값": 1, "최소": 0, "최대": 4},
                    "동행.설화": {"타입": "논리", "기본값": False},
                },
                "assets": {
                    asset: {"종류": op, "경로": "res://자원.txt"}
                    for op, asset in (
                        ("배경", "객잔"),
                        ("음악", "평온"),
                        ("효과음", "종소리"),
                    )
                },
                "scenes": {
                    "가_결말": [{"op": "엔딩", "값": "재회"}],
                    "나_결말": [{"op": "엔딩", "값": "여정"}],
                    "기본길": [{"op": "이동", "값": "가_결말"}],
                    "시작": [
                        {"op": "배경", "값": "객잔"},
                        {"op": "음악", "값": "평온"},
                        {"op": "효과음", "값": "종소리"},
                        {"op": "등장", "값": {"인물": "설화", "표정": "웃음"}},
                        {"op": "대사", "인물": "설화", "글": "첫인사"},
                        {"op": "대사", "인물": None, "글": "속마음"},
                        {"op": "설정", "값": {"호감.설화": 2, "동행.설화": True}},
                        {"op": "더함", "값": {"호감.설화": -1}},
                        {
                            "op": "선택",
                            "값": [
                                {"글": "조금더", "더함": {"호감.설화": 1}},
                                {
                                    "글": "함께가기",
                                    "조건": [
                                        "and",
                                        [">=", "호감.설화", 2],
                                        ["not", ["==", "동행.설화", False]],
                                    ],
                                    "설정": {"동행.설화": False},
                                    "이동": "가_결말",
                                },
                            ],
                        },
                        {"op": "퇴장", "값": "설화"},
                        {
                            "op": "분기",
                            "값": [
                                {"조건": [">=", "호감.설화", 2], "이동": "나_결말"},
                                {"조건": ["==", "동행.설화", True], "이동": "가_결말"},
                                {"이동": "기본길"},
                            ],
                        },
                    ],
                },
            },
        )
        self.assertIs(type(actual["format"]), int)
        self.assertIs(type(actual["scenes"]["시작"][6]["값"]["호감.설화"]), int)
        self.assertIs(actual["scenes"]["시작"][6]["값"]["동행.설화"], True)

    def test_bytes_are_stable_across_paths_key_order_and_text_edits(self):
        expected = compile_dialogue(VALID)
        states = self.script / "정의/상태.yml"
        self._write(
            "정의/상태.yml",
            "\n".join(reversed(states.read_text(encoding="utf-8").splitlines())),
        )
        text = self.script / TEXT
        self._write(
            TEXT,
            text.read_text(encoding="utf-8").replace("어서 오세요.", "잘 오셨습니다."),
        )
        self.assertEqual(compile_dialogue(self.game), expected)
        self.assertEqual(compile_dialogue(self.game), expected)
        self.assertTrue(expected.startswith('{"assets":'.encode("utf-8")))
        self.assertIn('"entry":"시작"'.encode("utf-8"), expected)
        self.assertEqual(expected.splitlines(keepends=True), [expected])
        self.assertTrue(expected.endswith(b"\n"))

    def test_rejects_bad_commands_and_references_at_the_source(self):
        cases = [
            ("엔딩: 마침", (), "배열"),
            ("- [엔딩, 마침]", (0,), "매핑"),
            ("- {이동: 가_결말, 엔딩: 마침}", (0,), "키가 하나"),
            ("- 철수: 첫인사", (0, "철수"), "정의된 인물 ID"),
            ("- 배경: 평온", (0, "배경"), "배경 ID"),
            ("- 음악: 누락", (0, "음악"), "음악 ID"),
            ("- 등장: {인물: 누락, 표정: 기본}", (0, "등장", "인물"), "인물.yml"),
            ("- 등장: {인물: 설화, 표정: 누락}", (0, "등장", "표정"), "표정 ID"),
            ("- 등장: {인물: 설화}", (0, "등장", "표정"), "필수 필드"),
            ("- 퇴장: 누락", (0, "퇴장"), "인물.yml"),
            ("- 설정: {}", (0, "설정"), "하나 이상"),
            ("- 설정: {없는상태: 1}", (0, "설정", "없는상태"), "상태.yml"),
            ("- 설정: {호감.설화: 5}", (0, "설정", "호감.설화"), "범위를 벗어났습니다"),
            ("- 설정: {동행.설화: no}", (0, "설정", "동행.설화"), "true 또는 false"),
            ("- 더함: {동행.설화: 1}", (0, "더함", "동행.설화"), "논리 상태"),
            ("- 선택: []", (0, "선택"), "항목 1개 이상"),
            ("- 선택: [{이동: 기본길}]", (0, "선택", 0, "글"), "필수 필드"),
            (
                "- 선택: [{글: 조금더, 이동처: 가_결말}]",
                (0, "선택", 0, "이동처"),
                "허용되지 않는",
            ),
            (
                "- 선택: [{글: 조금더, 설정: {}, 더함: {}}]",
                (0, "선택", 0, "더함"),
                "중 하나만",
            ),
            ("- 선택: [{글: 조금더, 이동: 누락}]", (0, "선택", 0, "이동"), "장면 파일"),
            (
                "- 선택: [{글: 조금더, 조건: 동행.설화 < false}]",
                (0, "선택", 0, "조건"),
                "순서 비교",
            ),
            ("- 이동: 없는장면", (0, "이동"), "장면 파일"),
            ("- 엔딩: 잘못.된ID", (0, "엔딩"), "형식이 잘못"),
        ]
        for source, field, message in cases:
            with self.subTest(source=source):
                self._write(ENTRY, source)
                self._fails(ENTRY, field, message)

    def test_rejects_bad_branch_items_and_destinations(self):
        condition = "{조건: 호감.설화 >= 2, 이동: 가_결말}"
        default = "{이동: 기본길}"
        cases = [
            ([default], (), "조건 항목이 하나 이상"),
            ([condition, condition], (1, "조건"), "기본 항목이 빠졌습니다"),
            ([default, condition, default], (0,), "마지막에 한 번만"),
            ([condition, default, default], (1,), "마지막에 한 번만"),
            ([condition, "{}"], (1, "이동"), "필수 필드"),
            ([condition, "{이동: 누락}"], (1, "이동"), "장면 파일"),
            ([condition.replace("가_결말", "누락"), default], (0, "이동"), "장면 파일"),
        ]
        for items, field, message in cases:
            with self.subTest(items=items):
                self._write(ENTRY, "- 분기: [" + ", ".join(items) + "]")
                self._fails(ENTRY, (0, "분기", *field), message)

    def test_rejects_duplicate_and_missing_scene_ids(self):
        duplicate = "장면/후속/시작.yaml"
        self._write(duplicate, "- 엔딩: 마침")
        self._fails(duplicate, (), "이미 있습니다")
        (self.script / duplicate).unlink()
        (self.script / ENTRY).unlink()
        self._fails(ENTRY, (), "시작 장면이 없습니다")
        invalid = "장면/2장.yml"
        self._write(invalid, "- 엔딩: 마침")
        self._fails(invalid, (), "파일명을 바꾸세요")

    def test_rejects_duplicate_uses_and_missing_text_at_the_use(self):
        self._write(ENTRY, "- 설화: 첫인사\n- 선택: [{글: 첫인사}]")
        message = self._fails(ENTRY, (1, "선택", 0, "글"), "별도 키와 원문")
        self.assertIn("($[2].선택[1].글)", message)
        self.assertIn("($[1].설화)", message)
        self._write(ENTRY, "- 서술: 인물_공용")
        self._fails(ENTRY, (0, "서술"), "별도 키와 원문")
        self._write(ENTRY, "- 설화: 없는키")
        self._fails(ENTRY, (0, "설화"), "글/ko/")
        self._write("정의/인물.yml", "설화: {이름: 없는이름, 표정: [], 설명: 손님}")
        self._fails("정의/인물.yml", ("설화", "이름"), "글/ko/")

    def test_rejects_duplicate_definitions_and_orphans_at_the_definition(self):
        extra = "글/ko/후속/가.yml"
        self._write(extra, "첫인사: 중복입니다.")
        message = self._fails(extra, ("첫인사",), "이미 정의됐습니다")
        self.assertIn("첫장.yml", message)
        self._write(extra, "미사용: 읽지 않는 문구입니다.")
        self._fails(extra, ("미사용",), "원문에서 지우세요")
        (self.script / extra).unlink()
        self._write(TEXT, "첫인사: 안녕하세요.\n첫인사: 중복입니다.")
        self._fails(TEXT, ("첫인사",), "중복 키를 지우거나")

    def test_accepts_name_and_particle_placeholders_without_changing_program_bytes(
        self,
    ):
        text = (self.script / TEXT).read_text(encoding="utf-8")
        pairs = "이/가 은/는 을/를 과/와 으로/로 이나/나 이랑/랑 아/야".split()
        placeholders = " ".join(f"{{설화:{pair}}}" for pair in pairs)
        self._write(
            TEXT,
            text.replace("어서 오세요.", f'"{placeholders}"').replace(
                "함께 떠난다.", '"{채운}과 함께 떠난다."'
            ),
        )
        self.assertEqual(compile_dialogue(self.game), compile_dialogue(VALID))

    def test_rejects_bad_placeholders_at_the_text_key_and_character_offset(self):
        text = (self.script / TEXT).read_text(encoding="utf-8")
        cases = [
            ("어서 오세요.", "첫인사", "{미등록}", "정의되지 않은 인물 ID"),
            ("함께 떠난다.", "함께가기", "{설화:이/는}", "지원하지 않는 조사 쌍"),
            ("어서 오세요.", "첫인사", "{설화", "짝이 없는 중괄호"),
            ("어서 오세요.", "첫인사", "}", "짝이 없는 중괄호"),
            ("어서 오세요.", "첫인사", "{{설화}}", "짝이 없는 중괄호"),
        ]
        for original, key, token, reason in cases:
            with self.subTest(token=token):
                self._write(TEXT, text.replace(original, f'"앞 {token}"'))
                self.assertIn("글 안 3번째 문자", self._fails(TEXT, (key,), reason))

    def test_requires_a_hangul_final_syllable_only_for_particles(self):
        name_file = "글/ko/인물.yml"
        self._write(name_file, "인물_공용: Alex")
        text = (self.script / TEXT).read_text(encoding="utf-8")
        self._write(TEXT, text.replace("어서 오세요.", '"{설화} 님"'))
        self.assertEqual(compile_dialogue(self.game), compile_dialogue(VALID))
        self._write(TEXT, text.replace("어서 오세요.", '"{설화:이/가} 왔다."'))
        message = self._fails(TEXT, ("첫인사",), "받침을 판단할 수 없습니다")
        self.assertIn("인물.yml:1:", message)
        self.assertIn("$.인물_공용", message)
