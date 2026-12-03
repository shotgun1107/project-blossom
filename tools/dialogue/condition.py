"""대본 조건식을 검사하고 실행용 JSON에 넣을 배열 트리를 만든다."""

import re
from collections.abc import Collection, Mapping
from dataclasses import dataclass
from typing import cast

from .loader import DialogueError, SourceLocation, YamlValue
from .schema import _CLUE_PREFIX, _DECIMAL, _ID, _LOGICAL, _STATE_ID, Literal

Condition = list["str | int | bool | Condition"]

_COMPARISONS = {"==", "!=", "<", "<=", ">", ">="}
_EQUALITY = {"==", "!="}
_PRECEDENCE = {"(": 0, "or": 1, "and": 2, "not": 3}
_BINARY = {"and", "or"}
_QUOTED_ID = rf'"{_ID.pattern}"'
_TOKEN = re.compile(
    rf"{_QUOTED_ID}|{_STATE_ID.pattern}|{_DECIMAL.pattern}|==|!=|<=|>=|\S"
)


@dataclass(frozen=True)
class _Token:
    text: str
    offset: int


def parse_condition(
    source: YamlValue,
    variables: Mapping[str, Mapping[str, Literal | list[Literal]]],
    location: SourceLocation,
    *,
    clues: Collection[str] = (),
) -> Condition:
    """검사된 상태 정의·전역 단서 ID와 YAML 값의 위치를 받아 조건을 변환한다."""
    if not isinstance(source, str):
        raise DialogueError(
            location, "조건은 문자열이어야 합니다. 비교식을 문자열 하나로 작성하세요."
        )
    return _Parser(source, variables, location, clues).parse()


class _Parser:
    def __init__(
        self,
        source: str,
        variables: Mapping[str, Mapping[str, Literal | list[Literal]]],
        location: SourceLocation,
        clues: Collection[str],
    ) -> None:
        self.source = source
        self.variables = variables
        self.location = location
        self.clues = clues
        self.tokens = [
            _Token(match[0], match.start()) for match in _TOKEN.finditer(source)
        ]
        self.tokens.append(_Token("", len(source)))
        self.index = 0

    @property
    def token(self) -> _Token:
        return self.tokens[self.index]

    def _take(self) -> _Token:
        token = self.token
        self.index += 1
        return token

    def _error(self, message: str, token: _Token | None = None) -> DialogueError:
        # 인용과 줄 접기가 적용된 YAML은 스칼라 내 위치와 파일 위치가 다를 수 있다.
        offset = (token if token is not None else self.token).offset
        line = self.source.count("\n", 0, offset) + 1
        column = offset - self.source.rfind("\n", 0, offset)
        return DialogueError(self.location, f"조건식 {line}행 {column}열: {message}")

    def parse(self) -> Condition:
        nodes: list[Condition] = []
        operators: list[str] = []
        expect_operand = True

        while self.token.text:
            text = self.token.text
            if expect_operand:
                if text == "(":
                    operators.append(self._take().text)
                elif (
                    text == "not"
                    and self.tokens[self.index + 1].text not in _COMPARISONS
                ):
                    # 비교 연산자가 바로 오면 상태 ID 'not'을 참조한 것이다.
                    operators.append(self._take().text)
                else:
                    nodes.append(self._comparison())
                    expect_operand = False
            elif text in _BINARY:
                while operators and _PRECEDENCE[operators[-1]] >= _PRECEDENCE[text]:
                    self._reduce(nodes, operators.pop())
                operators.append(self._take().text)
                expect_operand = True
            elif text == ")":
                while operators and operators[-1] != "(":
                    self._reduce(nodes, operators.pop())
                if not operators:
                    raise self._error(
                        "짝이 없는 닫는 괄호입니다. 여는 괄호를 추가하거나 이 괄호를 지우세요."
                    )
                operators.pop()
                self._take()
            else:
                raise self._error(
                    f"비교식 뒤에 {text!r}이 남았습니다. 지우거나 and 또는 or로 비교식을 연결하세요."
                )

        if expect_operand:
            raise self._error(
                "비교식이 빠졌습니다. 상태 ID, 비교 연산자, 리터럴을 쓰세요."
            )
        if "(" in operators:
            raise self._error(
                "닫는 괄호가 빠졌습니다. 괄호 안 비교식 뒤에 ')'를 추가하세요."
            )
        while operators:
            self._reduce(nodes, operators.pop())
        return nodes[0]

    @staticmethod
    def _reduce(nodes: list[Condition], operator: str) -> None:
        right = nodes.pop()
        if operator == "not":
            nodes.append([operator, right])
        else:
            nodes.append([operator, nodes.pop(), right])

    def _comparison(self) -> Condition:
        if not _STATE_ID.fullmatch(self.token.text):
            raise self._error(
                "상태 ID가 필요합니다. 선언된 상태 ID로 비교식을 시작하세요."
            )
        state = self._take()
        if self.token.text not in _COMPARISONS:
            raise self._error(
                "비교 연산자가 필요합니다. ==, !=, <, <=, >, >= 중 하나를 쓰세요."
            )
        operator = self._take()
        literal = self.token
        if literal.text in _LOGICAL:
            kind = "논리"
            value: Literal = _LOGICAL[literal.text]
        elif _DECIMAL.fullmatch(literal.text):
            kind = "정수"
            value = self._integer(literal)
        elif re.fullmatch(_QUOTED_ID, literal.text):
            kind = "문자열열거"
            value = literal.text[1:-1]
        else:
            raise self._error(
                "리터럴이 올 자리입니다. 부호 있는 십진 정수, 소문자 true, false 또는 큰따옴표로 감싼 열거 ID를 쓰세요."
            )
        self._take()

        expected = self._state_kind(state)
        if kind != expected:
            raise self._error(
                f"{state.text!r}의 타입은 {expected}입니다. 같은 타입의 리터럴을 쓰세요.",
                literal,
            )
        if kind != "정수" and operator.text not in _EQUALITY:
            raise self._error(
                f"{kind}값은 순서 비교를 할 수 없습니다. == 또는 !=를 쓰세요.", operator
            )
        if kind == "문자열열거" and value not in cast(
            list[Literal], self.variables[state.text]["허용값"]
        ):
            raise self._error(
                f"{value!r}이 {state.text!r}의 허용값에 없습니다.", literal
            )
        return [operator.text, state.text, value]

    def _state_kind(self, state: _Token) -> str:
        if state.text.startswith(_CLUE_PREFIX):
            if state.text.removeprefix(_CLUE_PREFIX) not in self.clues:
                raise self._error(
                    f"전역 단서 {state.text!r}가 선언되지 않았습니다. 전역단서.yml에 선언된 ID를 쓰세요.",
                    state,
                )
            return "논리"
        if state.text not in self.variables:
            raise self._error(
                f"상태 ID {state.text!r}가 선언되지 않았습니다. 정의 파일에 있는 ID를 쓰세요.",
                state,
            )
        return cast(str, self.variables[state.text]["타입"])

    def _integer(self, token: _Token) -> int:
        digits = token.text.lstrip("+-").lstrip("0") or "0"
        if len(digits) <= 10:
            value = int(("-" if token.text.startswith("-") else "") + digits)
            if -(2**31) <= value < 2**31:
                return value
        raise self._error(
            "32비트 정수 범위를 벗어났습니다. -2147483648~2147483647 사이 값을 쓰세요.",
            token,
        )
