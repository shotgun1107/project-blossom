"""Django가 /game/을 직접 제공하는 배포에서 사용하는 미들웨어."""

import json
from pathlib import Path

from django.http import FileResponse, HttpResponse, HttpResponseNotFound
from django.views.decorators.clickjacking import xframe_options_sameorigin
from django.views.decorators.http import require_safe

FRONTEND = Path(__file__).resolve().parent
GAME_FILES = json.loads((FRONTEND / "game-files.json").read_text(encoding="utf-8"))


@require_safe
@xframe_options_sameorigin
def game_file(request):
    name = request.path_info.removeprefix("/game/")
    if name not in GAME_FILES:
        return HttpResponseNotFound()
    path = FRONTEND / "dist" / "game" / name
    try:
        if request.method == "HEAD":
            response = HttpResponse(content_type=GAME_FILES[name])
            response["Content-Length"] = path.stat().st_size
        else:
            response = FileResponse(path.open("rb"), content_type=GAME_FILES[name])
    except FileNotFoundError:
        return HttpResponseNotFound()
    response["Cache-Control"] = "no-cache"
    return response


def serve_game(get_response):
    def middleware(request):
        if request.path_info.startswith("/game/"):
            return game_file(request)
        return get_response(request)

    return middleware
