"""검사된 대본을 변환하고 성공한 묶음을 게임의 생성 폴더에 배치한다."""

import argparse
import csv
import os
import shutil
import stat
import sys
from pathlib import Path
from tempfile import mkdtemp
from time import sleep

from .compiler import compile_with_texts
from .search import compile_search

ROOT = Path(__file__).resolve().parents[2]
PROGRAM = "program.json"
TEXTS = "texts.csv"
SEARCH = "search.json"
GENERATED = Path("generated/dialogue")


def build_dialogue(game_dir: Path, output: Path) -> Path:
    program, texts = compile_with_texts(game_dir)

    output.mkdir(parents=True, exist_ok=True)
    bundle = Path(mkdtemp(prefix="run-", dir=output))
    try:
        (bundle / PROGRAM).write_bytes(program)
        search = compile_search(program)
        if search is not None:
            (bundle / SEARCH).write_bytes(search)
        with (bundle / TEXTS).open("w", encoding="utf-8", newline="") as stream:
            stream.write("keys,ko\n")
            csv.writer(stream, lineterminator="\n", quoting=csv.QUOTE_ALL).writerows(
                (key, texts[key].value) for key in sorted(texts)
            )
    except OSError:
        shutil.rmtree(bundle)
        raise
    return bundle


def _rename_with_retry(source: Path, target: Path) -> None:
    for _ in range(3):
        try:
            source.rename(target)
        except PermissionError:
            sleep(0.05)
        else:
            return
    source.rename(target)


def _restore_previous(previous: Path, destination: Path) -> None:
    try:
        _rename_with_retry(previous, destination)
    except PermissionError as error:
        # 삭제 공유가 막힌 파일도 읽을 수 있으면 복사본을 배치한다.
        recovery = previous.with_name("recovery")
        try:
            shutil.copytree(previous, recovery, symlinks=True)
            _rename_with_retry(recovery, destination)
        except OSError as recovery_error:
            error.add_note(
                f"대본 복사본 복원 실패 · {recovery_error} · 백업: {previous}"
            )
        else:
            return
        raise


def _remove_work(work: Path) -> None:
    def remove_read_only(operation, path, exc_info):
        error = exc_info[1]
        if (
            os.name == "nt"
            and operation in (os.unlink, os.rmdir)
            and isinstance(error, PermissionError)
        ):
            entry = os.lstat(path)
            attrs = entry.st_file_attributes
            if (
                attrs & stat.FILE_ATTRIBUTE_READONLY
                and not attrs & stat.FILE_ATTRIBUTE_REPARSE_POINT
            ):
                os.chmod(path, entry.st_mode | stat.S_IWRITE)
                operation(path)
                return
        raise error

    shutil.rmtree(work, onerror=remove_read_only)


def place_dialogue(bundle: Path, game_dir: Path) -> Path:
    destination = game_dir / GENERATED
    destination.parent.mkdir(parents=True, exist_ok=True)
    work = Path(mkdtemp(prefix=".dialogue-", dir=destination.parent))
    staged = work / "dialogue"
    previous = work / "previous"
    needs_restore = False
    try:
        staged.mkdir()
        for name in (PROGRAM, TEXTS):
            shutil.copyfile(bundle / name, staged / name)
        if (bundle / SEARCH).is_file():
            shutil.copyfile(bundle / SEARCH, staged / SEARCH)
        if destination.exists():
            _rename_with_retry(destination, previous)
            needs_restore = True
        _rename_with_retry(staged, destination)
    except BaseException as error:
        if needs_restore:
            # 복원까지 실패하면 정리하지 않고 이전 묶음을 남긴다.
            _restore_previous(previous, destination)
        try:
            _remove_work(work)
        except OSError as cleanup_error:
            error.add_note(f"대본 임시 폴더 정리 실패 · {cleanup_error}")
        raise
    _remove_work(work)
    return destination


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game", type=Path, default=ROOT / "game")
    parser.add_argument("--output", type=Path, default=ROOT / "build" / "dialogue")
    args = parser.parse_args()
    try:
        bundle = build_dialogue(args.game, args.output)
        destination = place_dialogue(bundle, args.game)
    except (OSError, ValueError) as error:
        sys.exit("\n".join([str(error), *getattr(error, "__notes__", [])]))
    print(f"대본 산출물 · {bundle}")
    print(f"대본 배치 · {destination}")


if __name__ == "__main__":
    main()
