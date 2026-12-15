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


def export(work, log, presets):
    game, private, env = check_game.prepare_game(work, log)
    if presets:
        shutil.copyfile(presets, game / "export_presets.cfg")
    if 'name="Web"' not in (game / "export_presets.cfg").read_text(encoding="utf-8"):
        raise ValueError(
            "Web 프리셋이 없습니다. web/README.md의 게임 페이지 절을 확인하세요."
        )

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
    manifest = DEST.parents[1] / "game-files.json"
    files = json.loads(manifest.read_text(encoding="utf-8"))
    if set(files) != {path.name for path in out.iterdir()}:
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
        "--presets", type=Path, help="게임 사본에만 적용할 export_presets.cfg"
    )
    args = parser.parse_args()
    tmp = check_game.BUILD / "tmp"
    tmp.mkdir(parents=True, exist_ok=True)
    log = check_game.BUILD / "web-export.log"
    log.write_text("", encoding="utf-8")
    with tempfile.TemporaryDirectory(dir=tmp, prefix="web-") as folder:
        work = Path(folder)
        out = export(work, log, args.presets)
        # 내보내기가 끝난 뒤에만 이전 빌드를 교체한다.
        previous = work / "previous"
        if DEST.exists():
            if DEST.resolve() != DEST or any(
                not f.is_file() or not (out / f.name).is_file() for f in DEST.iterdir()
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
