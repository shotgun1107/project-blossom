"""AGENTS.md의 줄 수와 인라인 코드로 적은 저장소 경로를 검사한다."""

import re
import subprocess
import sys
from pathlib import Path, PurePosixPath

MAX_LINES = 200
INLINE_CODE = re.compile(r"`([^`]+)`")
PATH = re.compile(r"(?:[^\s/:][^/:]*/.*|[^\s/:][^/:]*\.[^\W\d_][\w.-]*|\.[\w.-]+)")
PLACEHOLDER = re.compile(r"[*?]|\[[^\]]+\]|<[^>]+>")
COMMAND = re.compile(
    r"^(?:gh|git|python(?:3(?:\.\d+)?)?)\s|\s--?[a-zA-Z0-9][\w-]*(?=$|[=\s])"
)


def repo_path(code):
    code = code.replace("\\", "/")
    if (
        not PATH.fullmatch(code)
        or PLACEHOLDER.search(code)
        or COMMAND.search(code)
        or code.startswith("..")
    ):
        return None
    return code.removeprefix("./")


def check(contents, files, ignored):
    lines = contents.splitlines()
    errors = []
    if len(lines) > MAX_LINES:
        errors.append(
            f"AGENTS.md가 {len(lines)}줄입니다. 자세한 설명을 주제별 문서로 옮겨 "
            f"{MAX_LINES}줄 이하로 줄여 주세요."
        )
    directories = {
        parent.as_posix() for file in files for parent in PurePosixPath(file).parents
    }
    paths = files | {f"{directory}/" for directory in directories}
    paths |= directories
    missing = []
    for line_number, line in enumerate(lines, 1):
        table = line.strip()
        folder = ""
        if table.startswith("|"):
            first_cell = INLINE_CODE.search(table.split("|", 2)[1])
            if first_cell and first_cell[1].endswith("/") and first_cell[1] in paths:
                folder = first_cell[1]
        for code in INLINE_CODE.findall(line):
            path = repo_path(code)
            if not path or path in paths:
                continue
            if folder and "/" not in path.rstrip("/") and folder + path in paths:
                continue
            missing.append((line_number, path))
    ignored_paths = ignored({path for _, path in missing}) if missing else set()
    for line_number, path in missing:
        if path not in ignored_paths:
            errors.append(
                f"AGENTS.md {line_number}행의 `{path}` 경로가 없습니다. "
                "저장소에 있는 경로로 고치거나 필요한 파일을 Git에 추가해 주세요."
            )
    return errors


def git_paths(root, command, *, inputs=None):
    result = subprocess.run(
        ["git", *command],
        cwd=root,
        input=inputs,
        capture_output=True,
        check=False,
    )
    if result.returncode and (inputs is None or result.returncode != 1):
        raise OSError(result.stderr.decode("utf-8", errors="replace").strip())
    return set(result.stdout.decode("utf-8").split("\0")) - {""}


def main():
    root = Path(__file__).resolve().parents[1]
    try:
        files = git_paths(root, ["ls-files", "-z"])
        contents = (root / "AGENTS.md").read_text(encoding="utf-8")
        errors = check(
            contents,
            files,
            lambda paths: git_paths(
                root,
                ["check-ignore", "-z", "--stdin"],
                inputs="\0".join(sorted(paths)).encode() + b"\0",
            ),
        )
    except (OSError, ValueError):
        errors = [
            "AGENTS.md 또는 Git 경로 목록을 읽지 못했습니다. 저장소 체크아웃을 확인해 주세요."
        ]
    for error in errors:
        print(error)
    if not errors:
        print("AGENTS.md의 줄 수와 저장소 경로를 확인했습니다.")
    return bool(errors)


if __name__ == "__main__":
    sys.exit(main())
