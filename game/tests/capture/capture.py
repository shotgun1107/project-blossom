"""저장소 루트에서 python -B -m game.tests.capture.capture 를 실행한다.

Windows의 숨은 바탕화면에서는 명령 앞에 Git Bash의 bash와 로컬
build/pi-quality/hidden 스크립트 경로를 붙인다. Linux에서는 xvfb-run -a를 붙인다.
대본 변환 의존성은 tools/dialogue/requirements.txt를 사용한다.
build/screen-capture/run-*/shots/<화면 ID>.png에 1920×1080으로 저장한다.
results.json은 화면별 결과와 실패 이유를 기록한다. 실패가 있으면 종료 코드는 1이다.
"""

import json
import platform
import subprocess
import tempfile
from pathlib import Path

from tools import check_game

HERE = Path(__file__).resolve().parent


def take_screen(editor, game, private, env, result, screen, routes):
    png = result / "shots" / f"{screen}.png"
    log = result / f"{screen}.log"
    try:
        steps = expand(routes, screen)
        data = private / screen
        data.mkdir()
        route = data / "route.json"
        route.write_text(json.dumps(steps, ensure_ascii=False), encoding="utf-8")
        with log.open("wb") as stream:
            process = subprocess.run(
                [
                    editor,
                    "--position",
                    "-32000,-32000",
                    "--resolution",
                    "1920x1080",
                    "--audio-driver",
                    "Dummy",
                    "--max-fps",
                    "60",
                    "res://tests/capture/capture.tscn",
                    "--",
                    data,
                    route,
                    png,
                ],
                cwd=game,
                env=env,
                stdout=stream,
                stderr=subprocess.STDOUT,
                timeout=30,
            )
        output = log.read_text(encoding="utf-8", errors="replace")
        error = check_game.GODOT_ERROR.search(output)
        if error:
            raise RuntimeError(error[0].strip())
        if process.returncode != 0:
            raise RuntimeError(f"Godot 종료 코드 {process.returncode}")
        if not png.is_file():
            raise RuntimeError("Godot이 PNG를 저장하지 않았습니다.")
    except (OSError, RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
        png.unlink(missing_ok=True)
        failed = {"id": screen, "status": "failed", "reason": str(error)}
        if log.is_file():
            failed["log"] = log.name
        return failed
    return {"id": screen, "status": "passed", "png": f"shots/{png.name}"}


def expand(routes, name):
    steps = []
    visited = set()
    while name not in visited:
        route = routes.get(name)
        if name not in routes:
            raise ValueError(f"참조한 캡처 경로가 없습니다 · {name}")
        if not isinstance(route, list) or not route:
            raise ValueError(f"캡처 경로가 비었거나 목록이 아닙니다 · {name}")
        visited.add(name)
        if isinstance(route[0], str):
            steps = route[1:] + steps
            name = route[0]
        else:
            steps = route + steps
            break
    else:
        raise ValueError(f"캡처 경로가 자신을 다시 참조합니다 · {name}")
    for step in steps:
        if not isinstance(step, list) or len(step) != 2 or not isinstance(step[0], str):
            raise ValueError(f"캡처 단계에는 동작과 인자가 필요합니다 · {step!r}")
    return steps


def main():
    routes = json.loads((HERE / "routes.json").read_text(encoding="utf-8"))
    screens = [name for name in routes if not name.startswith("_")]
    base = check_game.BUILD / "screen-capture"
    base.mkdir(parents=True, exist_ok=True)
    result = Path(tempfile.mkdtemp(prefix="run-", dir=base))
    (result / "shots").mkdir()
    print(f"화면 캡처 결과 · {result}", flush=True)
    with tempfile.TemporaryDirectory(dir=base, prefix="work-") as folder:
        work = Path(folder)
        setup_log = result / "setup.log"
        try:
            game, private, env = check_game.prepare_game(work, setup_log)
            editor = check_game.get_editor(work, platform.system())
            check_game.run(
                "캡처용 프로젝트 가져오기",
                [editor, "--headless", "--import"],
                game,
                env,
                setup_log,
                brief_errors=True,
            )
        except (KeyError, OSError, ValueError, RuntimeError) as error:
            results = [
                {
                    "id": name,
                    "status": "failed",
                    "reason": str(error),
                    "log": setup_log.name,
                }
                for name in screens
            ]
        else:
            results = []
            for name in screens:
                row = take_screen(editor, game, private, env, result, name, routes)
                results.append(row)
                print(f"{name} · {row.get('reason', row['status'])}", flush=True)
    (result / "results.json").write_text(
        json.dumps(results, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    failed = sum(row["status"] == "failed" for row in results)
    print(f"{len(results) - failed}/{len(results)} PNG · 실패 {failed}", flush=True)
    return int(failed > 0)


if __name__ == "__main__":
    raise SystemExit(main())
