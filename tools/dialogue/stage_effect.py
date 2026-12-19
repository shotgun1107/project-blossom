"""무대 연출에서 쓰는 리터럴과 연출 기본값을 검사한다."""

import re
from pathlib import Path

from .loader import DialogueError, FieldPath, YamlDocument, YamlValue, load_yaml
from .schema import _LOGICAL, _id, _integer, _record, _string

DEFAULTS_FILE = "연출기본값.yml"
REQUIRED_FIELDS = {
    "전환": ("배경",),
    "대기": (),
    "흔들림": (),
    "번쩍임": (),
    "등장": ("인물", "표정", "방향"),
    "퇴장": ("인물", "방향"),
    "음악 시작": ("음악",),
    "음악 정지": (),
    "음량": ("목표",),
    "필터": ("층", "색"),
    "필터 해제": ("층",),
    "팝업": ("소품",),
}
OPTIONAL_FIELDS = {
    "전환": ("색",),
    "등장": ("시간",),
    "퇴장": ("시간",),
    "흔들림": ("폭",),
    "번쩍임": ("색", "밝기"),
    "필터": ("농도",),
}
_DEFAULT_GROUPS = {"공통": ("기다림",), **OPTIONAL_FIELDS, "음량": ("초기값",)}
_OPTIONAL_DEFAULT_GROUPS = ("필터",)
_REQUIRED_DEFAULT_GROUPS = tuple(
    group for group in _DEFAULT_GROUPS if group not in _OPTIONAL_DEFAULT_GROUPS
)
_COLOR = re.compile(r"#[0-9A-Fa-f]{6}")
_DIRECTIONS = {"왼쪽", "오른쪽"}
_MAXIMUM = {
    "시간": 2**31 - 1,
    "폭": 100,
    "밝기": 100,
    "목표": 100,
    "초기값": 100,
    "농도": 100,
}

StageLiteral = str | int | bool
StageDefaults = dict[str, dict[str, StageLiteral]]


def stage_literal(
    doc: YamlDocument, field: FieldPath, value: YamlValue
) -> StageLiteral:
    name = field[-1]
    if name == "층":
        return _id(doc, field, _string(doc, field, value))
    if name in ("기다림", "색", "방향"):
        literal = _string(doc, field, value)
        if name == "기다림":
            if literal in _LOGICAL:
                return _LOGICAL[literal]
            message = "기다림에는 소문자 true 또는 false를 쓰세요."
        elif name == "색":
            if _COLOR.fullmatch(literal):
                return literal
            message = '색은 "#RRGGBB" 형식의 16진수 문자열로 쓰세요.'
        else:
            if literal in _DIRECTIONS:
                return literal
            message = "방향은 왼쪽 또는 오른쪽을 쓰세요."
    else:
        number = _integer(doc, field, value)
        maximum = _MAXIMUM[name]
        if 0 <= number <= maximum:
            return number
        message = f"범위를 벗어났습니다. 0~{maximum} 사이 값을 쓰세요."
    raise DialogueError(doc.location(field), message)


def load_stage_defaults(directory: Path) -> StageDefaults | None:
    file = directory / DEFAULTS_FILE
    try:
        doc = load_yaml(file)
    except DialogueError as error:
        if isinstance(error.__cause__, FileNotFoundError):
            return None
        raise
    groups = _record(
        doc, (), doc.data, _REQUIRED_DEFAULT_GROUPS, _OPTIONAL_DEFAULT_GROUPS
    )
    result = {}
    for group, value in groups.items():
        record = _record(doc, (group,), value, _DEFAULT_GROUPS[group])
        result[group] = {
            name: stage_literal(doc, (group, name), value)
            for name, value in record.items()
        }
    return result
