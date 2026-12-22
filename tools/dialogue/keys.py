"""한국어 원문 키의 정의와 사용 위치를 대조한다."""

from dataclasses import dataclass
from os import walk
from pathlib import Path

from .loader import DialogueError, SourceLocation, load_yaml
from .schema import validate_texts


def section_title_key(scene: str) -> str | None:
    parts = scene.split("_")
    if len(parts) == 3 and parts[0] == "제0장" and parts[1] and parts[2] == "시작":
        return f"{scene}_편제목"
    return None


def yaml_files(directory: Path) -> list[Path]:
    def report_error(error: OSError) -> None:
        path = Path(error.filename) if error.filename else directory
        if isinstance(error, FileNotFoundError) and path == directory:
            return
        raise DialogueError(
            SourceLocation(path),
            "폴더를 읽을 수 없습니다. 위치와 읽기 권한을 확인하세요.",
        ) from error

    return sorted(
        (
            Path(root) / name
            for root, _, names in walk(directory, onerror=report_error)
            for name in names
            if Path(name).suffix.lower() in {".yml", ".yaml"}
        ),
        key=lambda path: path.relative_to(directory).as_posix(),
    )


@dataclass(frozen=True)
class SourceText:
    value: str
    key_location: SourceLocation
    value_location: SourceLocation


class TextKeys:
    def __init__(self, directory: Path):
        self.texts: dict[str, SourceText] = {}
        self._uses: dict[str, tuple[SourceLocation, bool]] = {}
        for file in yaml_files(directory):
            doc = load_yaml(file)
            for key, value in validate_texts(doc).items():
                location = doc.location((key,), key=True)
                if key in self.texts:
                    first = self.texts[key].key_location
                    raise DialogueError(
                        location,
                        f"원문 키 {key!r}가 {first}에 이미 정의됐습니다. 중복 정의를 지우거나 키를 바꾸세요.",
                    )
                self.texts[key] = SourceText(value, location, doc.location((key,)))

    def require(
        self, key: str, location: SourceLocation, *, name: bool = False
    ) -> None:
        if key not in self.texts:
            raise DialogueError(
                location,
                f"원문 키 {key!r}가 없습니다. 글/ko/에 키를 추가하거나 기존 키를 쓰세요.",
            )
        if key in self._uses:
            first, first_is_name = self._uses[key]
            if name and first_is_name:
                return
            raise DialogueError(
                location,
                f"글 키 {key!r}를 {first}에서 이미 씁니다. 이 대사나 선택지에 별도 키와 원문을 만드세요.",
            )
        self._uses[key] = (location, name)

    def check_orphans(self) -> None:
        for key, source in self.texts.items():
            if key not in self._uses:
                raise DialogueError(
                    source.key_location,
                    f"원문 키 {key!r}를 쓰는 곳이 없습니다. 대사, 선택지, 인물 이름에서 쓰거나 원문에서 지우세요.",
                )
