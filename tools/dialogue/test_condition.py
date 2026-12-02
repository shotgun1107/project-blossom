import json
import unittest
from pathlib import Path

from .condition import parse_condition
from .loader import DialogueError, SourceLocation, load_yaml

FIXTURES = Path(__file__).parent / "fixtures" / "condition"
VARIABLES = {
    "부상.주인공": {"타입": "정수", "기본값": 0, "최소": 0, "최대": 10},
    "동행.설화": {"타입": "논리", "기본값": False},
}


class ConditionTests(unittest.TestCase):
    def setUp(self):
        self.location = SourceLocation(Path("시작.yml"), 5, 9, (0, "선택", 0, "조건"))

    def test_precedence_parentheses_and_left_associativity(self):
        a, b, c = "부상.주인공 > 1", "동행.설화 != false", "부상.주인공 <= 3"
        first, second, third = (
            [">", "부상.주인공", 1],
            ["!=", "동행.설화", False],
            ["<=", "부상.주인공", 3],
        )
        cases = [
            (f"{a} or not {b} and {c}", ["or", first, ["and", ["not", second], third]]),
            (f"({a} or {b}) and {c}", ["and", ["or", first, second], third]),
            (f"not ({a} and not {b})", ["not", ["and", first, ["not", second]]]),
            (f"{a} or {b} or {c}", ["or", ["or", first, second], third]),
            (f"{a} and {b} and {c}", ["and", ["and", first, second], third]),
            (f"not not {a}", ["not", ["not", first]]),
        ]
        for source, expected in cases:
            with self.subTest(source=source):
                self.assertEqual(
                    parse_condition(source, VARIABLES, self.location), expected
                )

    def test_comparisons_and_signed_decimal_values(self):
        for operator, literal, value in [
            ("==", "-2147483648", -2147483648),
            ("!=", "+2147483647", 2147483647),
            ("<", "-0012", -12),
            ("<=", "+0002", 2),
            (">", "-0", 0),
            (">=", "0" * 4500 + "2", 2),
        ]:
            with self.subTest(operator=operator):
                tree = parse_condition(
                    f"부상.주인공{operator}{literal}", VARIABLES, self.location
                )
                self.assertEqual(tree, [operator, "부상.주인공", value])
                self.assertIs(type(tree[2]), int)

    def test_keywords_can_also_be_declared_state_ids(self):
        variables = {
            state: VARIABLES["동행.설화"]
            for state in ("not", "and", "or", "true", "false", "not.A_2")
        }
        tree = parse_condition(
            "not not == false and and!=true or not.A_2==false", variables, self.location
        )
        self.assertEqual(
            tree,
            [
                "or",
                ["and", ["not", ["==", "not", False]], ["!=", "and", True]],
                ["==", "not.A_2", False],
            ],
        )
        for state in ("or", "true", "false"):
            with self.subTest(state=state):
                node = parse_condition(f"{state} == true", variables, self.location)
                self.assertEqual(node[:2], ["==", state])
                self.assertIs(node[2], True)

    def test_yaml_and_json_integration_preserves_types_and_source_path(self):
        file = FIXTURES / "장면.yml"
        doc = load_yaml(file)
        pick = (0, "선택", 0, "조건")
        branch = (1, "분기", 0, "조건")
        tree = parse_condition(
            doc.data[0]["선택"][0]["조건"], VARIABLES, doc.location(pick)
        )
        encoded = json.dumps(tree, ensure_ascii=False, separators=(",", ":"))
        self.assertEqual(
            encoded, '["and",[">=","부상.주인공",2],["not",["==","동행.설화",true]]]'
        )
        with self.assertRaisesRegex(
            DialogueError, "조건식 2행 5열.*오타.*정의 파일에 있는 ID"
        ) as caught:
            parse_condition(
                doc.data[1]["분기"][0]["조건"], VARIABLES, doc.location(branch)
            )
        self.assertEqual(caught.exception.location, SourceLocation(file, 7, 11, branch))
        self.assertIn("($[2].분기[1].조건)", str(caught.exception))

    def test_rejects_unknown_reference_and_type_errors_at_the_token(self):
        cases = [
            ("   누락.설화 == 1", 4, "선언되지 않았습니다"),
            ("부상.주인공 == true", 11, "타입은 정수"),
            ("동행.설화 != 0", 10, "타입은 논리"),
            ("동행.설화 <= true", 7, "순서 비교"),
            ("부상.주인공 > 2147483648", 10, "32비트 정수"),
            ("부상.주인공 > -2147483649", 10, "32비트 정수"),
            ("부상.주인공 > " + "9" * 4500, 10, "32비트 정수"),
        ]
        for source, column, message in cases:
            with self.subTest(column=column, message=message):
                with self.assertRaisesRegex(
                    DialogueError, f"조건식 1행 {column}열.*{message}"
                ) as caught:
                    parse_condition(source, VARIABLES, self.location)
                self.assertEqual(caught.exception.location, self.location)

    def test_rejects_invalid_syntax_and_trailing_tokens(self):
        cases = [
            ("", "비교식이 빠졌습니다"),
            ("부상.주인공", "비교 연산자가 필요합니다"),
            ("부상.주인공 >=", "리터럴이 올 자리"),
            ("(부상.주인공 >= 2", "닫는 괄호가 빠졌습니다"),
            ("부상.주인공 >= 2)", "짝이 없는 닫는 괄호"),
            ("()", "상태 ID가 필요합니다"),
            ("부상.주인공 >= 2 and", "비교식이 빠졌습니다"),
            ("부상.주인공 >= 2 >=", "남았습니다"),
            ("부상.주인공 >= 2 동행.설화 == false", "남았습니다"),
            ("부상.주인공 >= 2; 실행()", "남았습니다"),
            ("부상.주인공 >= 2 # 지시", "남았습니다"),
            ("부상.주인공(2)", "비교 연산자가 필요합니다"),
            ("부상.주인공 == 부상.주인공", "리터럴이 올 자리"),
            ("부상..주인공 == 1", "비교 연산자가 필요합니다"),
            ("부상.주인공 == + 2", "리터럴이 올 자리"),
            ("부상.주인공 == 0x10", "남았습니다"),
            ("부상.주인공 == 1.0", "남았습니다"),
            ("부상.주인공 == 1_000", "남았습니다"),
            ('부상.주인공 == "2"', "리터럴이 올 자리"),
            ("동행.설화 == True", "소문자 true, false"),
        ]
        for source, message in cases:
            with self.subTest(source=source):
                with self.assertRaisesRegex(DialogueError, message):
                    parse_condition(source, VARIABLES, self.location)

    def test_rejects_non_string_yaml_values(self):
        for source in (["부상.주인공 == 1"], {"부상.주인공": "1"}):
            with self.subTest(source=source):
                with self.assertRaisesRegex(
                    DialogueError, "문자열이어야 합니다"
                ) as caught:
                    parse_condition(source, VARIABLES, self.location)
                self.assertEqual(caught.exception.location, self.location)
