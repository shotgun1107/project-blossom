"""YAML 값을 문자열로 유지하고 오류에 필요한 원본 위치를 기록한다."""

from dataclasses import dataclass
from pathlib import Path
from typing import Union

import yaml
from yaml.error import Mark, MarkedYAMLError
from yaml.events import (
    AliasEvent,
    DocumentStartEvent,
    Event,
    MappingEndEvent,
    MappingStartEvent,
    ScalarEvent,
    SequenceEndEvent,
    SequenceStartEvent,
    StreamEndEvent,
)
from yaml.reader import ReaderError

FieldPath = tuple[str | int, ...]
YamlValue = Union[str, list["YamlValue"], dict[str, "YamlValue"]]
NodeEvent = AliasEvent | ScalarEvent | MappingStartEvent | SequenceStartEvent

_YAML_TAG = "tag:yaml.org,2002:"
_TAGS = {
    ScalarEvent: {"str", "bool", "int", "float", "null", "timestamp", "binary"},
    MappingStartEvent: {"map"},
    SequenceStartEvent: {"seq"},
}


@dataclass(frozen=True)
class SourceLocation:
    file: Path
    line: int = 1
    column: int = 1
    field: FieldPath = ()

    def __str__(self) -> str:
        path = "$"
        for part in self.field:
            if isinstance(part, int):
                path += f"[{part + 1}]"
            elif part.isidentifier():
                path += f".{part}"
            else:
                path += f"[{part!r}]"
        return f"{self.file}:{self.line}:{self.column} ({path})"


class DialogueError(ValueError):
    def __init__(self, location: SourceLocation, message: str):
        self.location = location
        super().__init__(f"{location} {message}")


@dataclass
class YamlDocument:
    data: YamlValue
    _values: dict[FieldPath, SourceLocation]
    _keys: dict[FieldPath, SourceLocation]

    def location(self, field: FieldPath = (), *, key: bool = False) -> SourceLocation:
        return (self._keys if key else self._values)[field]


def _location(file: Path, mark: Mark | None, field: FieldPath = ()) -> SourceLocation:
    if mark is None:
        return SourceLocation(file, field=field)
    return SourceLocation(file, mark.line + 1, mark.column + 1, field)


def _check_tag(event: NodeEvent, location: SourceLocation) -> None:
    if isinstance(event, AliasEvent):
        raise DialogueError(
            location,
            "YAML 별칭은 사용할 수 없습니다. 참조할 값을 여기에 직접 작성하세요.",
        )
    tag = event.tag
    if tag == _YAML_TAG + "merge":
        raise DialogueError(
            location, "YAML 병합은 사용할 수 없습니다. 합칠 키와 값을 직접 작성하세요."
        )
    if tag not in (None, "!") and (
        not tag.startswith(_YAML_TAG) or tag[len(_YAML_TAG) :] not in _TAGS[type(event)]
    ):
        raise DialogueError(
            location,
            f"태그 {tag!r}은 이 값에 쓸 수 없습니다. 태그를 빼고 매핑, 배열 또는 스칼라로 작성하세요.",
        )


def _scalar(event: ScalarEvent, location: SourceLocation) -> str:
    try:
        event.value.encode("utf-8")
    except UnicodeEncodeError as exc:
        raise DialogueError(
            location,
            "유효하지 않은 유니코드 문자입니다. 완전한 문자나 올바른 이스케이프를 쓰세요.",
        ) from exc
    return event.value


class _YamlReader:
    def __init__(self, file: Path, source: str):
        self.file = file
        self.parser = yaml.BaseLoader(source)
        self.values: dict[FieldPath, SourceLocation] = {}
        self.keys: dict[FieldPath, SourceLocation] = {}
        self.last_location = SourceLocation(file)

    def _event(self, field: FieldPath = ()) -> Event:
        try:
            return self.parser.get_event()
        except MarkedYAMLError as exc:
            location = _location(self.file, exc.problem_mark or exc.context_mark, field)
            raise DialogueError(
                location,
                "YAML 구문이 올바르지 않습니다. 들여쓰기, 따옴표, 괄호 또는 콜론을 확인하세요.",
            ) from exc
        except ValueError as exc:
            location = _location(self.file, self.parser.get_mark(), field)
            raise DialogueError(
                location,
                "유니코드 이스케이프가 범위를 벗어났습니다. U+10FFFF 이하의 문자를 쓰세요.",
            ) from exc

    def read(self) -> YamlDocument:
        self._event()  # 스트림 시작
        first = self._event()
        if not isinstance(first, DocumentStartEvent):
            raise DialogueError(
                _location(self.file, first.start_mark),
                "YAML 문서가 비어 있습니다. 내용을 작성하세요.",
            )
        data = self._node(self._event(), ())
        self._event()  # 문서 끝
        end = self._event()
        if not isinstance(end, StreamEndEvent):
            raise DialogueError(
                _location(self.file, end.start_mark),
                "문서가 여러 개입니다. 파일마다 YAML 문서를 하나만 작성하세요.",
            )
        return YamlDocument(data, self.values, self.keys)

    def _node(self, event: NodeEvent, field: FieldPath) -> YamlValue:
        location = _location(self.file, event.start_mark, field)
        self.last_location = self.values[field] = location
        _check_tag(event, location)
        if isinstance(event, ScalarEvent):
            return _scalar(event, location)
        if isinstance(event, SequenceStartEvent):
            sequence: list[YamlValue] = []
            event = self._event((*field, 0))
            while not isinstance(event, SequenceEndEvent):
                sequence.append(self._node(event, (*field, len(sequence))))
                event = self._event((*field, len(sequence)))
            return sequence

        mapping: dict[str, YamlValue] = {}
        event = self._event(field)
        while not isinstance(event, MappingEndEvent):
            key_field = (
                (*field, event.value) if isinstance(event, ScalarEvent) else field
            )
            location = _location(self.file, event.start_mark, key_field)
            _check_tag(event, location)
            if not isinstance(event, ScalarEvent):
                raise DialogueError(
                    location,
                    "매핑 키는 스칼라여야 합니다. 배열이나 매핑 대신 문자열 키를 쓰세요.",
                )
            key = _scalar(event, location)
            if key == "<<" and event.style is None and event.tag is None:
                raise DialogueError(
                    location,
                    "YAML 병합 키는 사용할 수 없습니다. 키와 값을 직접 작성하세요.",
                )
            if key in mapping:
                first = self.keys[key_field]
                raise DialogueError(
                    location,
                    f"키 {key!r}가 {first.line}행 {first.column}열에 이미 있습니다. 중복 키를 지우거나 이름을 바꾸세요.",
                )
            self.keys[key_field] = location
            mapping[key] = self._node(self._event(key_field), key_field)
            event = self._event(field)
        return mapping


def _offset_location(file: Path, prefix: str) -> SourceLocation:
    return SourceLocation(
        file, prefix.count("\n") + 1, len(prefix.rsplit("\n", 1)[-1]) + 1
    )


def load_yaml(file: Path | str) -> YamlDocument:
    """UTF-8 YAML 문서 하나를 읽어 문자열 리프와 키·값의 위치를 돌려준다."""
    file = Path(file)
    try:
        source = file.read_bytes().decode("utf-8")
    except UnicodeDecodeError as exc:
        location = _offset_location(file, exc.object[: exc.start].decode("utf-8"))
        raise DialogueError(
            location,
            "UTF-8로 읽을 수 없는 바이트입니다. 파일을 UTF-8로 다시 저장하세요.",
        ) from exc
    except (OSError, ValueError) as exc:
        raise DialogueError(
            SourceLocation(file),
            "파일을 읽을 수 없습니다. 위치와 읽기 권한을 확인하세요.",
        ) from exc
    try:
        reader = _YamlReader(file, source)
    except ReaderError as exc:
        location = _offset_location(file, source[: exc.position])
        raise DialogueError(
            location,
            "YAML에서 쓸 수 없는 문자가 있습니다. 이 위치의 문자를 지우거나 이스케이프하세요.",
        ) from exc
    try:
        return reader.read()
    except RecursionError as exc:
        raise DialogueError(
            reader.last_location,
            "YAML 중첩이 너무 깊습니다. 매핑과 배열의 중첩을 줄이세요.",
        ) from exc
    finally:
        reader.parser.dispose()
