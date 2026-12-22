import tempfile
import unittest
from pathlib import Path

from .loader import DialogueError, SourceLocation, load_yaml
from .schema import (
    load_definitions,
    validate_assets,
    validate_characters,
    validate_texts,
    validate_variables,
)

FIXTURES = Path(__file__).parent / "fixtures" / "schema"
VALID = FIXTURES / "valid"
TEMP = Path(__file__).resolve().parents[2] / "build" / "tmp"


class SchemaTests(unittest.TestCase):
    def _temp_file(self):
        TEMP.mkdir(parents=True, exist_ok=True)
        directory = tempfile.TemporaryDirectory(dir=TEMP)
        self.addCleanup(directory.cleanup)
        return Path(directory.name) / "입력.yml"

    def test_definition_bundle(self):
        defs = load_definitions(VALID)
        self.assertEqual(
            defs.characters,
            {
                "설화": {"이름": "인물_설화", "표정": ["기본", "웃음"], "설명": "no"},
            },
        )
        self.assertEqual(
            defs.variables["호감.설화"],
            {
                "타입": "정수",
                "기본값": 1,
                "최소": -2147483648,
                "최대": 2147483647,
            },
        )
        self.assertIs(defs.variables["동행.설화"]["기본값"], False)
        self.assertEqual(
            defs.assets["평온"], {"종류": "음악", "경로": "res://소리/시험 파일.txt"}
        )

    def test_expression_pictures(self):
        file = self._temp_file()
        path = "res://소리/시험 파일.txt"

        def validate(pictures):
            file.write_text(
                "설화: {이름: 이름, 표정: [기본, 웃음], 설명: 설명, 그림: "
                + pictures
                + "}",
                encoding="utf-8",
            )
            return validate_characters(load_yaml(file), VALID)

        result = validate("{기본: '" + path + "'}")
        self.assertEqual(result["설화"]["그림"], {"기본": path})
        for pictures, reason in [
            ("[]", "매핑"),
            ("{울음: '" + path + "'}", "표정 목록"),
            ("{기본: res://없는.png}", "찾을 수 없"),
            ("{기본: res://../밖.png}", "경로 형식"),
            ("{기본: []}", "스칼라"),
        ]:
            with self.subTest(pictures=pictures):
                with self.assertRaisesRegex(DialogueError, reason):
                    validate(pictures)

    def test_text_keeps_strings_and_line_breaks(self):
        doc = load_yaml(VALID / "글.yml")
        texts = validate_texts(doc)
        self.assertEqual(
            texts,
            {
                "인물_설화": "설화",
                "객잔_인사": "no",
                "객잔_응답": "예",
                "객잔_날짜": "2026-12-01",
                "객잔_수치": "001",
                "객잔_줄바꿈": "한 줄\n두 줄\n",
            },
        )
        self.assertEqual(doc.location(("객잔_인사",), key=True).column, 1)
        self.assertEqual(doc.location(("객잔_인사",)).column, 8)

    def test_asset_path_requires_exact_case_in_filenames_and_directories(self):
        file = self._temp_file()
        paths = [
            "valid/소리/시험 파일.TXT",
            "VALID/소리/시험 파일.txt",
            "VALID/소리/시험 파일.TXT",
        ]
        for path in paths:
            with self.subTest(path=path):
                file.write_text(
                    f"평온:\n  종류: 음악\n  경로: res://{path}\n", encoding="utf-8"
                )
                with self.assertRaisesRegex(DialogueError, "대소문자") as caught:
                    validate_assets(load_yaml(file), FIXTURES)
                self.assertIn("res://valid/소리/시험 파일.txt", str(caught.exception))
                self.assertEqual(
                    caught.exception.location,
                    SourceLocation(file, 3, 7, ("평온", "경로")),
                )

    def test_rejected_fixtures_report_file_line_column_and_field(self):
        cases = [
            ("duplicate.yml", load_yaml, 3, 7, (0, "선택", 0, "글"), "이미 있습니다"),
            ("alias.yml", load_yaml, 2, 6, (1, "값"), "별칭"),
            ("merge.yml", load_yaml, 2, 5, (0, "값", "<<"), "병합"),
            ("tag.yml", load_yaml, 1, 6, (0, "값"), "태그"),
            (
                "wrong-type.yml",
                lambda p: validate_variables(load_yaml(p)),
                3,
                8,
                ("동행.설화", "기본값"),
                "스칼라",
            ),
            (
                "wrong-path.yml",
                lambda p: validate_assets(load_yaml(p), VALID),
                3,
                7,
                ("평온", "경로"),
                "경로 형식",
            ),
        ]
        for name, run, line, column, field, message in cases:
            file = FIXTURES / name
            with self.subTest(name=name):
                with self.assertRaisesRegex(DialogueError, message) as caught:
                    run(file)
                self.assertEqual(
                    caught.exception.location, SourceLocation(file, line, column, field)
                )
                if name == "duplicate.yml":
                    self.assertIn("($[1].선택[1].글)", str(caught.exception))

    def test_rejected_schema_values(self):
        def check_asset(doc):
            return validate_assets(doc, VALID)

        cases = [
            (validate_characters, "서술: {이름: 이름, 표정: [], 설명: 설명}", "예약어"),
            (
                validate_characters,
                "설화: {이름: 이름, 표정: [0기본], 설명: 설명}",
                "ID",
            ),
            (validate_characters, "설화: {이름: 이름, 표정: 기본, 설명: 설명}", "배열"),
            (validate_characters, "설화: {이름: 이름, 표정: []}", "필수 필드"),
            (
                validate_characters,
                "설화: {이름: 이름, 표정: [], 설명: 설명, 기타: 값}",
                "허용되지 않는 필드",
            ),
            (validate_variables, "호감..설화: {타입: 논리, 기본값: true}", "ID"),
            (
                validate_variables,
                "호감: {타입: 정수, 기본값: 2, 최소: 3, 최대: 1}",
                "최소가 최대",
            ),
            (
                validate_variables,
                "호감: {타입: 정수, 기본값: 4, 최소: 0, 최대: 3}",
                "기본값이 범위",
            ),
            (
                validate_variables,
                "호감: {타입: 정수, 기본값: 0x10, 최소: 0, 최대: 20}",
                "십진 정수",
            ),
            (
                validate_variables,
                "호감: {타입: 정수, 기본값: 0, 최소: 0, 최대: 2147483648}",
                "32비트",
            ),
            (
                validate_variables,
                "동행: {타입: 논리, 기본값: no}",
                "소문자 true 또는 false",
            ),
            (
                validate_variables,
                "동행: {타입: 논리, 기본값: true, 최소: 0}",
                "허용되지 않는 필드",
            ),
            (
                check_asset,
                "평온: {종류: 음악, 경로: res://누락.txt}",
                "찾을 수 없습니다",
            ),
            (check_asset, "평온: {종류: 음악, 경로: res://소리}", "찾을 수 없습니다"),
            (
                check_asset,
                "평온: {종류: 음악, 경로: 'res://C:/example.txt'}",
                "경로 형식",
            ),
            (
                check_asset,
                "평온: {종류: 음악, 경로: 'user://example.txt'}",
                "경로 형식",
            ),
            (
                check_asset,
                "평온: {종류: 영상, 경로: res://소리/시험 파일.txt}",
                "자원 종류",
            ),
            (validate_texts, '인사: ""', "비어 있습니다"),
            (validate_texts, "인사: [안녕]", "스칼라"),
            (validate_texts, "- 안녕", "매핑"),
        ]
        file = self._temp_file()
        for validate, source, message in cases:
            with self.subTest(source=source):
                file.write_text(source, encoding="utf-8")
                with self.assertRaisesRegex(DialogueError, message):
                    validate(load_yaml(file))

    def test_loader_rejects_invalid_input_with_korean_diagnostic(self):
        cases = [
            (b"first: ok\nsecond: \xff", "UTF-8", 2),
            (b"key: [unclosed", "YAML 구문", 1),
            (b"one\n---\ntwo", "문서가 여러 개", 2),
            (b"? [key]\n: value", "매핑 키는 스칼라", 1),
            (b"key: !!python/name:builtins.str ''", "태그", 1),
            (b"key: \x00", "쓸 수 없는 문자", 1),
            (rb'key: "\ud800"', "유효하지 않은 유니코드", 1),
            (rb'key: "\U00110000"', "유니코드 이스케이프가 범위를", 1),
        ]
        file = self._temp_file()
        for source, message, line in cases:
            with self.subTest(source=source):
                file.write_bytes(source)
                with self.assertRaisesRegex(DialogueError, message) as caught:
                    load_yaml(file)
                self.assertEqual(caught.exception.location.line, line)

    def test_literal_merge_spelling_and_core_tags(self):
        source = b'"<<": !!int 012\n!!str no: !!bool false\n'
        file = self._temp_file()
        file.write_bytes(source)
        self.assertEqual(load_yaml(file).data, {"<<": "012", "no": "false"})
