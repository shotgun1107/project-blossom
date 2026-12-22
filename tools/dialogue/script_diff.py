"""확정 원고의 표시 문구와 한국어 글 YAML을 양방향으로 대조한다."""

import argparse
import re
import sys
from pathlib import Path

from .keys import yaml_files
from .loader import DialogueError, SourceLocation, load_yaml
from .schema import _id, _string, load_clues, validate_characters, validate_texts

Position = tuple[Path, int]

_SEPARATOR = re.compile("[｜|]")
_HEADING = re.compile(r"#{1,6}[ \t]+\S.*")
_NUMBER = r"(?:[0-9]+|[①-⑳㉑-㉟㊱-㊿])"
_BRANCH = re.compile(rf"(?:{_NUMBER}를 고르면|.+이면|그 밖에는)")
_CHOICE = re.compile(r"(선택지|선택 조건)(?:[ \t].*)?")
_DIRECTIONS = {
    "배경": 1,
    "음악": 1,
    "효과음": 1,
    "등장": 2,
    "퇴장": 1,
    "상태": 3,
    "엔딩": 1,
}


def _display_text(line: str, location: SourceLocation) -> str | None:
    if not line.strip() or _HEADING.fullmatch(line):
        return None
    fields = _SEPARATOR.split(line, maxsplit=1)
    if len(fields) == 1:
        condition, arrow, destination = line.partition("→")
        if arrow and _BRANCH.fullmatch(condition.strip()) and destination.strip():
            return None
        raise DialogueError(
            location, "원고 표기 오류. 구분 기호 또는 갈래 표기를 확인하세요."
        )

    label, text = fields
    if not label or label != label.strip() or not text:
        raise DialogueError(
            location, "원고 표기 오류. 구분 기호 양쪽의 표기를 확인하세요."
        )
    if label == "메모":
        return None
    if label in _DIRECTIONS:
        values = _SEPARATOR.split(text)
        if len(values) != _DIRECTIONS[label] or any(
            not value.strip() for value in values
        ):
            raise DialogueError(
                location, f"원고 표기 오류. {label}의 항목을 확인하세요."
            )
        return None

    choice = _CHOICE.fullmatch(label)
    if choice:
        kind = choice[1]
        if not re.fullmatch(rf"{kind} {_NUMBER}", label):
            raise DialogueError(location, f"원고 표기 오류. {kind} 번호를 확인하세요.")
        if kind == "선택 조건":
            if not text.strip():
                raise DialogueError(
                    location, "원고 표기 오류. 선택 조건이 비어 있습니다."
                )
            return None
    return text


def _read_manuscript(file: Path) -> dict[Position, str]:
    try:
        source = file.read_text(encoding="utf-8")
    except UnicodeDecodeError as error:
        prefix = error.object[: error.start].decode("utf-8")
        line = prefix.replace("\r\n", "\n").replace("\r", "\n").count("\n") + 1
        raise DialogueError(
            SourceLocation(file, line), "원고를 UTF-8로 저장하세요."
        ) from error
    except OSError as error:
        raise DialogueError(
            SourceLocation(file), "원고 파일을 읽을 수 없습니다."
        ) from error

    texts: dict[Position, str] = {}
    for line_number, line in enumerate(source.split("\n"), start=1):
        text = _display_text(line, SourceLocation(file, line_number))
        if text is not None:
            texts[file, line_number] = text
    return texts


def _read_mapping(
    file: Path, sources: dict[Path, Path], name_keys: set[str]
) -> dict[Position, str]:
    doc = load_yaml(file)
    if not isinstance(doc.data, dict):
        raise DialogueError(
            doc.location(), "대응표는 원고 파일 → 줄 번호 → 글 키 매핑입니다."
        )

    references: dict[Position, str] = {}
    key_locations: dict[str, SourceLocation] = {}
    for filename, rows in doc.data.items():
        source = sources.get((file.parent / filename).resolve()) if filename else None
        if source is None:
            raise DialogueError(
                doc.location((filename,), key=True),
                "대응표의 원고 파일을 --manuscript에 지정하세요. 경로는 대응표 파일 기준입니다.",
            )
        if not isinstance(rows, dict):
            raise DialogueError(
                doc.location((filename,)), "줄 번호 → 글 키 매핑이 필요합니다."
            )
        for line, key in rows.items():
            location = doc.location((filename, line))
            try:
                number = int(line)
            except ValueError:
                number = 0
            if number < 1 or str(number) != line:
                raise DialogueError(
                    doc.location((filename, line), key=True),
                    "줄 번호는 1부터 시작하는 정수입니다.",
                )
            if not isinstance(key, str) or not key or key != key.strip():
                raise DialogueError(
                    location, "대응표에 글 키 하나를 문자열로 지정하세요."
                )
            if key in name_keys:
                raise DialogueError(
                    location, f"표시 이름 키 {key!r}는 표시 문구에 대응할 수 없습니다."
                )
            if (source, number) in references:
                raise DialogueError(
                    location, f"원고 위치 {source}:{number}가 이미 대응표에 있습니다."
                )
            if key in key_locations:
                raise DialogueError(
                    location, f"글 키 {key!r}가 {key_locations[key]}에 이미 대응됩니다."
                )
            references[source, number] = key
            key_locations[key] = location
    return references


def _section_titles(files: list[Path]) -> set[str]:
    from .keys import section_title_key, yaml_files

    roots = {
        file.parent.parent.parent
        for file in files
        if file.parent.name == "ko" and file.parent.parent.name == "글"
    }
    return {
        title
        for root in roots
        for scene in yaml_files(root / "장면")
        if (title := section_title_key(scene.stem)) is not None
    }


def _read_texts(files: list[Path]) -> dict[str, tuple[str, SourceLocation]]:
    texts: dict[str, tuple[str, SourceLocation]] = {}
    for file in files:
        doc = load_yaml(file)
        for key, text in validate_texts(doc).items():
            location = doc.location((key,), key=True)
            if key in texts:
                raise DialogueError(
                    location, f"글 키 {key!r}가 {texts[key][1]}에 이미 정의됐습니다."
                )
            texts[key] = (text, location)
    return texts


def _notice_keys(definitions: Path) -> set[str]:
    keys = set(load_clues(definitions))
    for file in yaml_files(definitions.parent / "장면"):
        doc = load_yaml(file)
        if not isinstance(doc.data, list):
            raise DialogueError(doc.location(), "장면은 명령 배열이어야 합니다.")
        for index, command in enumerate(doc.data):
            if isinstance(command, dict) and set(command) == {"복귀점"}:
                field = (index, "복귀점")
                keys.add(_id(doc, field, _string(doc, field, command["복귀점"])))
    return keys


def compare(
    manuscripts: list[Path],
    mapping: Path,
    text_files: list[Path],
    characters: Path | None = None,
) -> list[str]:
    """지정한 원고와 글 파일에서 누락·추가·변경 진단을 돌려준다."""
    sources = {file.resolve(): file for file in manuscripts}
    originals: dict[Position, str] = {}
    for file in sources.values():
        originals.update(_read_manuscript(file))

    name_keys = _section_titles(text_files)
    if characters is not None:
        name_keys |= {
            actor["이름"]
            for actor in validate_characters(load_yaml(characters)).values()
        }
        if characters.parent.name == "정의":
            name_keys.update(_notice_keys(characters.parent))
    references = _read_mapping(mapping, sources, name_keys)
    texts = _read_texts(text_files)

    differences: list[str] = []
    for position, expected in originals.items():
        file, line = position
        key = references.get(position)
        if key is None:
            differences.append(
                f"누락 {file}:{line} · 글 키 없음 · 대응표에 항목이 없습니다."
            )
        elif key not in texts:
            differences.append(
                f"누락 {file}:{line} · 글 키 {key!r} · 한국어 글에 키가 없습니다."
            )
        elif texts[key][0] != expected:
            actual, _ = texts[key]
            differences.append(
                f"변경 {file}:{line} · 글 키 {key!r} · 원고 {expected!r} / 한국어 글 {actual!r}"
            )

    for (file, line), key in references.items():
        if (file, line) not in originals:
            kind = "추가" if key in texts else "누락"
            location = texts[key][1] if key in texts else "한국어 글에도 키 없음"
            differences.append(
                f"{kind} 원고 표시 문구 없음 ({file}:{line}) · 글 키 {key!r} · {location}"
            )

    mapped_keys = set(references.values())
    for key, (_, location) in texts.items():
        if key not in mapped_keys and key not in name_keys:
            differences.append(f"추가 원고 위치 없음 · 글 키 {key!r} · {location}")
    return differences


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manuscript", action="append", type=Path, required=True)
    parser.add_argument("--mapping", type=Path, required=True, help="글 키 대응표 YAML")
    parser.add_argument("--texts", action="append", type=Path, required=True)
    parser.add_argument(
        "--characters",
        type=Path,
        help="인물·단서·복귀점 이름을 확인할 대본의 정의/인물.yml",
    )
    args = parser.parse_args()
    try:
        differences = compare(
            args.manuscript, args.mapping, args.texts, args.characters
        )
    except (OSError, ValueError) as error:
        sys.exit(str(error))
    if differences:
        sys.exit("\n".join(differences))
    print("원고와 한국어 글이 일치합니다.")


if __name__ == "__main__":
    main()
