"""대본을 검사하고 실행용 v0 JSON 바이트를 생성한다."""

import json
import re
from dataclasses import replace
from pathlib import Path
from typing import cast

from .board_schema import Card, load_cards
from .condition import Condition, parse_condition
from .investigation_schema import load_investigations
from .keys import SourceText, TextKeys, section_title_key, yaml_files
from .loader import (
    DialogueError,
    FieldPath,
    SourceLocation,
    YamlDocument,
    YamlValue,
    load_yaml,
)
from .module_schema import Module, compile_play, load_modules
from .schema import (
    _ASSET_COMMANDS,
    _CLUE_PREFIX,
    _ID,
    Definitions,
    Literal,
    _check_assignment,
    _id,
    _literal,
    _mapping,
    _record,
    _string,
    load_clue_document,
    validate_assets,
    validate_characters,
    validate_clues,
    validate_variables,
)
from .stage_effect import (
    DEFAULTS_FILE,
    OPTIONAL_FIELDS,
    REQUIRED_FIELDS,
    StageDefaults,
    load_stage_defaults,
    stage_literal,
)

_ENTRY = "시작"
_CHANGES = ("설정", "더함")
_BRACES = re.compile(r"\{[^{}]*\}|[{}]")
_PARTICLES = frozenset("이/가 은/는 을/를 과/와 으로/로 이나/나 이랑/랑 아/야".split())


def _check_placeholders(
    texts: dict[str, SourceText], name_keys: dict[str, str]
) -> None:
    names = set(name_keys.values())
    for key, source in texts.items():
        if key in names:
            continue
        location = source.value_location
        for match in _BRACES.finditer(source.value):
            token = match[0]
            position = f"글 안 {match.start() + 1}번째 문자"
            if token in ("{", "}"):
                raise DialogueError(
                    location, f"{position}에 짝이 없는 중괄호 {token!r}가 있습니다."
                )
            actor, colon, pair = token[1:-1].partition(":")
            if actor not in name_keys:
                raise DialogueError(
                    location,
                    f"{position}의 치환 자리 {token!r}에 정의되지 않은 인물 ID {actor!r}가 있습니다.",
                )
            if not colon:
                continue
            if pair not in _PARTICLES:
                raise DialogueError(
                    location,
                    f"{position}의 치환 자리 {token!r}에 지원하지 않는 조사 쌍 {pair!r}가 있습니다.",
                )
            name = texts[name_keys[actor]]
            if not "가" <= name.value[-1] <= "힣":
                raise DialogueError(
                    location,
                    f"{position}의 치환 자리 {token!r}에서 받침을 판단할 수 없습니다. "
                    f"{name.value_location}의 이름 {name.value!r}은 한글 음절로 끝나야 합니다.",
                )


def _scene_files(directory: Path) -> dict[str, Path]:
    scenes: dict[str, Path] = {}
    for file in yaml_files(directory):
        scene = file.stem
        if not _ID.fullmatch(scene):
            raise DialogueError(
                SourceLocation(file),
                "장면 파일명은 한글 음절이나 영문자로 시작하고 이후에는 숫자와 밑줄도 쓸 수 있습니다. 파일명을 바꾸세요.",
            )
        if scene in scenes:
            raise DialogueError(
                SourceLocation(file),
                f"장면 ID {scene!r}가 {scenes[scene]}에 이미 있습니다. 장면 파일명을 바꾸세요.",
            )
        scenes[scene] = file
    if _ENTRY not in scenes:
        raise DialogueError(
            SourceLocation(directory / "시작.yml"),
            "시작 장면이 없습니다. 장면/에 시작.yml을 추가하세요.",
        )
    return scenes


class _Checkpoints:
    def __init__(self) -> None:
        self.declarations: dict[str, SourceLocation] = {}
        self.references: list[tuple[str, SourceLocation]] = []

    def declare(self, checkpoint: str, location: SourceLocation) -> None:
        if checkpoint in self.declarations:
            raise DialogueError(
                location,
                f"복귀점 ID {checkpoint!r}가 {self.declarations[checkpoint]}에 이미 선언됐습니다. 다른 ID를 쓰세요.",
            )
        self.declarations[checkpoint] = location

    def check_references(self) -> None:
        for checkpoint, location in self.references:
            if checkpoint not in self.declarations:
                raise DialogueError(
                    location,
                    f"강제회귀의 대상 {checkpoint!r}이 선언되지 않았습니다. 복귀점에 선언된 ID를 쓰세요.",
                )


class _SceneCompiler:
    def __init__(
        self,
        doc: YamlDocument,
        definitions: Definitions,
        destinations: set[str],
        keys: TextKeys,
        *,
        cards: dict[str, Card],
        modules: dict[str, Module],
        investigation_numbers: dict[str, int | None],
        stage_defaults: StageDefaults | None,
        checkpoints: _Checkpoints,
        fragment: bool,
    ):
        self.doc = doc
        self.definitions = definitions
        self.destinations = destinations
        self.keys = keys
        self.cards = cards
        self.modules = modules
        self.investigation_numbers = investigation_numbers
        self.stage_defaults = stage_defaults
        self.checkpoints = checkpoints
        self.fragment = fragment

    def compile(self) -> list[dict[str, object]]:
        commands = self._array((), self.doc.data, minimum=1 if self.fragment else 0)
        compiled = [
            self._command((index,), value) for index, value in enumerate(commands)
        ]
        for index, command in enumerate(compiled):
            if command["op"] == "복귀점" and (
                index + 1 == len(compiled)
                or compiled[index + 1]["op"] not in ("대사", "선택")
            ):
                raise DialogueError(
                    self.doc.location((index, "복귀점"), key=True),
                    "복귀점 바로 다음에 같은 장면의 대사(서술 포함)나 선택을 쓰세요.",
                )
        return compiled

    def _array(
        self, field: FieldPath, value: YamlValue, *, minimum: int = 0
    ) -> list[YamlValue]:
        if not isinstance(value, list) or len(value) < minimum:
            count = f"항목 {minimum}개 이상을 담은 " if minimum else ""
            raise DialogueError(
                self.doc.location(field),
                f"{count}배열이 필요합니다. 항목들을 배열로 작성하세요.",
            )
        return value

    def _command(self, field: FieldPath, value: YamlValue) -> dict[str, object]:
        command = _mapping(self.doc, field, value)
        if len(command) != 1:
            raise DialogueError(
                self.doc.location(field),
                "명령마다 키가 하나 필요합니다. 명령을 항목 하나씩 쓰세요.",
            )
        op, argument = next(iter(command.items()))
        field = (*field, op)
        if op == "서술" or op in self.definitions.characters:
            return {
                "op": "대사",
                "인물": None if op == "서술" else op,
                "글": self._text(field, argument),
            }
        if self.fragment:
            raise DialogueError(
                self.doc.location(field, key=True),
                "대사 조각에는 정의된 인물의 대사와 서술만 쓸 수 있습니다.",
            )
        if op in _ASSET_COMMANDS:
            compiled: object = self._asset(field, argument, op)
        elif op == "등장":
            compiled = self._appearance(field, argument)
        elif op == "퇴장":
            compiled = self._actor(field, argument)
        elif op == "무대 연출":
            compiled = self._stage_effect(field, argument)
        elif op in _CHANGES:
            compiled = self._change(field, argument, op)
        elif op == "카드획득":
            compiled = _id(self.doc, field, _string(self.doc, field, argument))
            if compiled not in self.cards:
                raise DialogueError(
                    self.doc.location(field),
                    f"카드 {compiled!r}가 선언되지 않았습니다. 카드.yml에 선언된 ID를 쓰세요.",
                )
        elif op == "단서획득":
            compiled = self._clue(field, argument)
        elif op == "복귀점":
            compiled = _id(self.doc, field, _string(self.doc, field, argument))
            self.checkpoints.declare(compiled, self.doc.location(field))
        elif op == "강제회귀":
            compiled = self._regression(field, argument)
        elif op == "분기":
            compiled = self._branch(field, argument)
        elif op == "이동":
            compiled = self._destination(field, argument)
        elif op == "선택":
            compiled = [
                self._choice((*field, index), item)
                for index, item in enumerate(self._array(field, argument, minimum=1))
            ]
        elif op == "플레이":
            compiled = compile_play(
                self.doc,
                field,
                argument,
                self.modules,
                self.definitions.variables,
                investigation_numbers=self.investigation_numbers,
            )
        elif op == "엔딩":
            compiled = _id(self.doc, field, _string(self.doc, field, argument))
            title = f"엔딩제목_{compiled}"
            if title in self.keys.texts:
                self.keys.require(title, self.doc.location(field), name=True)
        else:
            raise DialogueError(
                self.doc.location(field, key=True),
                f"명령 또는 인물 ID {op!r}를 알 수 없습니다. 문법에 있는 명령이나 정의된 인물 ID를 쓰세요.",
            )
        return {"op": op, "값": compiled}

    def _text(self, field: FieldPath, value: YamlValue) -> str:
        key = _id(self.doc, field, _string(self.doc, field, value))
        self.keys.require(key, self.doc.location(field))
        return key

    def _asset(self, field: FieldPath, value: YamlValue, kind: str) -> str:
        asset = _string(self.doc, field, value)
        definition = self.definitions.assets.get(asset)
        if definition is None or definition["종류"] != kind:
            raise DialogueError(
                self.doc.location(field),
                f"{asset!r}을 {kind} 자원으로 쓸 수 없습니다. 자원.yml의 {kind} ID를 쓰세요.",
            )
        return asset

    def _actor(self, field: FieldPath, value: YamlValue) -> str:
        actor = _string(self.doc, field, value)
        if actor not in self.definitions.characters:
            raise DialogueError(
                self.doc.location(field),
                f"인물 {actor!r}이 없습니다. 인물.yml에 선언된 ID를 쓰세요.",
            )
        return actor

    def _appearance(self, field: FieldPath, value: YamlValue) -> dict[str, str]:
        record = _record(self.doc, field, value, ("인물", "표정"))
        actor = self._actor((*field, "인물"), record["인물"])
        pose = self._pose((*field, "표정"), record["표정"], actor)
        return {"인물": actor, "표정": pose}

    def _pose(self, field: FieldPath, value: YamlValue, actor: str) -> str:
        pose = _string(self.doc, field, value)
        if pose not in self.definitions.characters[actor]["표정"]:
            raise DialogueError(
                self.doc.location(field),
                f"{actor!r}에 표정 {pose!r}이 없습니다. 이 인물의 표정 ID를 쓰세요.",
            )
        return pose

    def _stage_effect(self, field: FieldPath, value: YamlValue) -> dict[str, object]:
        record = _mapping(self.doc, field, value)
        kind_field = (*field, "종류")
        if "종류" not in record:
            raise DialogueError(
                replace(self.doc.location(field), field=kind_field),
                "필수 필드 '종류'가 빠졌습니다. 연출 종류를 지정하세요.",
            )
        kind = _string(self.doc, kind_field, record["종류"])
        if kind not in REQUIRED_FIELDS:
            raise DialogueError(
                self.doc.location(kind_field),
                f"무대 연출 종류 {kind!r}을 알 수 없습니다.",
            )
        required = REQUIRED_FIELDS[kind]
        optional = OPTIONAL_FIELDS.get(kind, ())
        if kind != "팝업":
            if "시간" not in optional:
                required += ("시간",)
            if kind != "대기":
                optional += ("기다림",)
        _record(self.doc, field, value, ("종류", *required), optional)
        if kind == "팝업":
            return {
                "종류": kind,
                "소품": self._asset((*field, "소품"), record["소품"], "소품"),
            }
        if self.stage_defaults is None:
            raise DialogueError(
                self.doc.location(field),
                f"무대 연출을 쓰려면 정의/{DEFAULTS_FILE}을 추가하세요.",
            )
        if kind == "필터" and kind not in self.stage_defaults:
            raise DialogueError(
                self.doc.location(kind_field),
                f"필터를 쓰려면 정의/{DEFAULTS_FILE}에 필터.농도를 추가하세요.",
            )

        result: dict[str, object] = {"종류": kind}
        for name in (*required, *optional):
            path = (*field, name)
            if name not in record:
                group = "공통" if name == "기다림" else kind
                result[name] = self.stage_defaults[group][name]
            elif name in ("배경", "음악"):
                result[name] = self._asset(path, record[name], name)
            elif name == "인물":
                result[name] = self._actor(path, record[name])
            elif name == "표정":
                result[name] = self._pose(path, record[name], cast(str, result["인물"]))
            else:
                result[name] = stage_literal(self.doc, path, record[name])
        return result

    def _clue(self, field: FieldPath, value: YamlValue) -> str:
        clue = _id(self.doc, field, _string(self.doc, field, value))
        if clue not in self.definitions.clues:
            raise DialogueError(
                self.doc.location(field),
                f"전역 단서 {clue!r}가 선언되지 않았습니다. 전역단서.yml에 선언된 ID를 쓰세요.",
            )
        return clue

    def _regression(self, field: FieldPath, value: YamlValue) -> dict[str, str | bool]:
        target_field = field
        past = isinstance(value, dict)
        if past:
            record = _record(self.doc, field, value, ("구간", "과거"))
            past_field = (*field, "과거")
            if _string(self.doc, past_field, record["과거"]) != "true":
                raise DialogueError(
                    self.doc.location(past_field),
                    "명시형 강제회귀의 과거에는 소문자 true만 쓸 수 있습니다.",
                )
            target_field = (*field, "구간")
            value = record["구간"]
        checkpoint = _id(self.doc, target_field, _string(self.doc, target_field, value))
        self.checkpoints.references.append(
            (checkpoint, self.doc.location(target_field))
        )
        return {"구간": checkpoint, "과거": past}

    def _change(
        self, field: FieldPath, value: YamlValue, op: str
    ) -> dict[str, Literal]:
        record = _mapping(self.doc, field, value)
        if not record:
            raise DialogueError(
                self.doc.location(field),
                f"{op}에 바꿀 상태가 없습니다. 상태 ID와 값을 하나 이상 쓰세요.",
            )
        changes: dict[str, Literal] = {}
        for state, literal in record.items():
            item = (*field, state)
            if state.startswith(_CLUE_PREFIX):
                raise DialogueError(
                    self.doc.location(item, key=True),
                    "전역 단서는 일반 대입으로 바꿀 수 없습니다. 단서획득 명령을 쓰세요.",
                )
            definition = self.definitions.variables.get(state)
            if definition is None:
                raise DialogueError(
                    self.doc.location(item, key=True),
                    f"상태 {state!r}이 없습니다. 상태.yml에 선언된 ID를 쓰세요.",
                )
            kind = cast(str, definition["타입"])
            if op == "더함" and kind != "정수":
                raise DialogueError(
                    self.doc.location(item),
                    f"{kind} 상태에는 더할 수 없습니다. 설정으로 바꾸거나 정수 상태를 쓰세요.",
                )
            parsed = _literal(self.doc, item, literal, kind)
            if op == "설정":
                _check_assignment(self.doc, item, definition, parsed)
            changes[state] = parsed
        return changes

    def _destination(self, field: FieldPath, value: YamlValue) -> str:
        scene = _string(self.doc, field, value)
        if scene not in self.destinations:
            raise DialogueError(
                self.doc.location(field),
                f"본편 장면 {scene!r}이 없습니다. 이동에 조각이 아닌 장면 파일의 확장자를 뺀 이름을 쓰세요.",
            )
        return scene

    def _condition(self, field: FieldPath, value: YamlValue) -> Condition:
        return parse_condition(
            value,
            self.definitions.variables,
            self.doc.location(field),
            clues=self.definitions.clues,
        )

    def _branch(self, field: FieldPath, value: YamlValue) -> list[dict[str, object]]:
        items = self._array(field, value)
        if len(items) < 2:
            raise DialogueError(
                self.doc.location(field),
                "분기에는 조건 항목이 하나 이상 필요합니다. 이어서 이동만 있는 기본 항목을 하나 쓰세요.",
            )
        result: list[dict[str, object]] = []
        for index, item in enumerate(items):
            path = (*field, index)
            last = index == len(items) - 1
            record = _record(self.doc, path, item, ("이동",), ("조건",))
            entry: dict[str, object] = {}
            if last and "조건" in record:
                raise DialogueError(
                    self.doc.location((*path, "조건"), key=True),
                    "마지막 기본 항목이 빠졌습니다. 끝에 이동만 있는 항목을 추가하세요.",
                )
            if not last:
                if "조건" not in record:
                    raise DialogueError(
                        self.doc.location(path),
                        "기본 항목은 마지막에 한 번만 둡니다. 조건을 추가하거나 기본 항목을 끝으로 옮기고 중복은 지우세요.",
                    )
                entry["조건"] = self._condition((*path, "조건"), record["조건"])
            entry["이동"] = self._destination((*path, "이동"), record["이동"])
            result.append(entry)
        return result

    def _choice(self, field: FieldPath, value: YamlValue) -> dict[str, object]:
        record = _record(self.doc, field, value, ("글",), ("조건", *_CHANGES, "이동"))
        if all(op in record for op in _CHANGES):
            raise DialogueError(
                self.doc.location((*field, "더함"), key=True),
                "한 선택지에는 설정과 더함 중 하나만 쓰세요.",
            )
        result: dict[str, object] = {"글": self._text((*field, "글"), record["글"])}
        if "조건" in record:
            result["조건"] = self._condition((*field, "조건"), record["조건"])
        for op in _CHANGES:
            if op in record:
                result[op] = self._change((*field, op), record[op], op)
        if "이동" in record:
            result["이동"] = self._destination((*field, "이동"), record["이동"])
        return result


def compile_dialogue(game_dir: Path | str) -> bytes:
    """game/의 정의·장면·한국어 원문을 검사하고 UTF-8 JSON 바이트를 반환한다."""
    program, _ = compile_with_texts(game_dir)
    return program


def compile_with_texts(game_dir: Path | str) -> tuple[bytes, dict[str, SourceText]]:
    """파일마다 처음 읽은 원문으로 검사하고, 같은 빌드의 CSV에 쓸 원문도 반환한다."""
    game_dir = Path(game_dir)
    script = game_dir / "대본"
    defs_dir = script / "정의"
    characters = load_yaml(defs_dir / "인물.yml")
    clue_doc = load_clue_document(defs_dir)
    clues = validate_clues(clue_doc) if clue_doc else {}
    definitions = Definitions(
        characters=validate_characters(characters, game_dir),
        variables=validate_variables(load_yaml(defs_dir / "상태.yml"), clues),
        assets=validate_assets(load_yaml(defs_dir / "자원.yml"), game_dir),
        clues=clues,
    )
    stage_defaults = load_stage_defaults(defs_dir)
    scene_files = _scene_files(script / "장면")
    modules = load_modules(game_dir, scene_files.keys())
    investigations = load_investigations(defs_dir, modules, definitions.assets)
    defined_numbers = {
        definition["모듈"]: number for number, definition in investigations.items()
    }
    investigation_scenes = {modules[name]["씬"] for name in defined_numbers}
    # 조사 씬을 공유하는 등록에서 정의가 빠져도 일반 모듈 호출로 넘기지 않는다.
    investigation_numbers = {
        name: defined_numbers.get(name)
        for name, module in modules.items()
        if module["씬"] in investigation_scenes
    }
    # 폴더가 아닌 등록된 장면 ID만 표시 전용 조각이 된다.
    fragments = {
        fragment for module in modules.values() for fragment in module["대사조각"]
    }
    if _ENTRY in fragments:
        raise DialogueError(
            SourceLocation(scene_files[_ENTRY]),
            "본편 시작 장면은 대사 조각으로 등록할 수 없습니다. 대사조각에서 시작을 빼세요.",
        )
    destinations = scene_files.keys() - fragments
    keys = TextKeys(script / "글" / "ko")
    name_keys = {
        actor: cast(str, record["이름"])
        for actor, record in definitions.characters.items()
    }
    for actor, name_key in name_keys.items():
        keys.require(name_key, characters.location((actor, "이름")), name=True)
    # 기록과 슬롯은 편의 시작 장면에 대응하는 선택적 표시 이름을 읽는다.
    for scene, file in scene_files.items():
        title = section_title_key(scene)
        if title is not None and title in keys.texts:
            keys.require(title, SourceLocation(file))
    cards = load_cards(defs_dir, keys)
    checkpoints = _Checkpoints()
    scenes = {
        scene: _SceneCompiler(
            load_yaml(file),
            definitions,
            destinations,
            keys,
            cards=cards,
            modules=modules,
            investigation_numbers=investigation_numbers,
            stage_defaults=stage_defaults,
            checkpoints=checkpoints,
            fragment=scene in fragments,
        ).compile()
        for scene, file in scene_files.items()
    }
    checkpoints.check_references()
    for checkpoint, location in checkpoints.declarations.items():
        keys.require(checkpoint, location, name=True)
    if clue_doc:
        for clue in clues:
            keys.require(clue, clue_doc.location((clue,), key=True), name=True)
    keys.check_orphans()
    _check_placeholders(keys.texts, name_keys)
    bundle: dict[str, object] = {
        "format": 0,
        "entry": _ENTRY,
        "characters": definitions.characters,
        "variables": definitions.variables,
        "assets": definitions.assets,
        "scenes": scenes,
    }
    # 확장 정의가 없는 기존 대본은 v0 JSON 바이트를 유지한다.
    if modules:
        bundle["modules"] = modules
    if investigations:
        bundle["investigations"] = investigations
    if cards:
        bundle["cards"] = cards
    if definitions.clues:
        bundle["clues"] = definitions.clues
    if stage_defaults is not None:
        bundle["stage_defaults"] = {"music_volume": stage_defaults["음량"]["초기값"]}
    program = (
        json.dumps(bundle, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
        + "\n"
    ).encode("utf-8")
    return program, keys.texts
