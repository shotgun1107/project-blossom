"""단일 스레드 Godot 출시판을 web/frontend/public/game/에 배치한다."""

import argparse
import json
import platform
import shutil
import tempfile
from pathlib import Path
from zipfile import ZipFile

from tools import check_game

DEST = Path(__file__).resolve().parent / "frontend" / "public" / "game"
WINDOWS = "ProjectBlossom.exe"


def game_files():
    manifest = DEST.parents[1] / "game-files.json"
    return set(json.loads(manifest.read_text(encoding="utf-8")))


def export(work, log):
    game, private, env = check_game.prepare_game(work, log)
    system = platform.system()
    editor = check_game.get_editor(work, system)
    name = f"{check_game.GODOT}_export_templates.tpz"
    archive = check_game.download(
        work,
        name,
        f"{check_game.GODOT_RELEASE}/{name}",
        check_game.EXPORT_TEMPLATES_SHA256,
    )
    version = check_game.GODOT_VERSION.replace("-", ".")
    templates = (
        private
        / ("Godot" if system == "Windows" else "godot")
        / "export_templates"
        / version
    )
    templates.mkdir(parents=True)
    with ZipFile(archive) as bundle:
        for mode in ("release", "debug"):
            name = f"web_nothreads_{mode}.zip"
            with (
                bundle.open(f"templates/{name}") as src,
                (templates / name).open("wb") as dst,
            ):
                shutil.copyfileobj(src, dst)

    out = work / "export"
    out.mkdir()
    index = out / "index.html"
    check_game.run("가져오기", [editor, "--headless", "--import"], game, env, log)
    check_game.run(
        "웹 출시판",
        [editor, "--headless", "--export-release", "Web", str(index)],
        game,
        env,
        log,
    )
    files = game_files() - {WINDOWS}
    if files != {path.name for path in out.iterdir()}:
        raise ValueError("웹 빌드 결과와 game-files.json의 파일 목록이 다릅니다.")
    for name in files:
        if not (out / name).stat().st_size:
            raise ValueError(f"빈 파일: {name}")
    if "const GODOT_THREADS_ENABLED = false;" not in index.read_text(encoding="utf-8"):
        raise ValueError("단일 스레드 웹 빌드만 배치할 수 있습니다.")
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--windows",
        type=Path,
        metavar="EXE",
        help="게임 페이지에서 내려받게 할 Windows 실행 파일",
    )
    args = parser.parse_args()
    if args.windows and not args.windows.is_file():
        parser.error(f"실행 파일이 없습니다: {args.windows}")
    tmp = check_game.BUILD / "tmp"
    tmp.mkdir(parents=True, exist_ok=True)
    log = check_game.BUILD / "web-export.log"
    log.write_text("", encoding="utf-8")
    with tempfile.TemporaryDirectory(dir=tmp, prefix="web-") as folder:
        work = Path(folder)
        out = export(work, log)
        if args.windows:
            shutil.copyfile(args.windows, out / WINDOWS)
        # 내보내기가 끝난 뒤에만 이전 빌드를 교체한다.
        previous = work / "previous"
        if DEST.exists():
            if DEST.resolve() != DEST or any(
                not f.is_file() or f.name not in game_files() for f in DEST.iterdir()
            ):
                raise ValueError(f"{DEST}에 덮어쓸 수 없는 파일이 있습니다.")
            DEST.rename(previous)
        try:
            out.rename(DEST)
        except OSError:
            if previous.exists():
                previous.rename(DEST)
            raise
    print(f"웹 빌드 배치 완료 · {DEST}")


if __name__ == "__main__":
    main()
