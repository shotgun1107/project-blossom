## 프론트엔드

Node.js 20.19 이상(20.x) 또는 22.12 이상과 npm이 필요하다. 저장소 루트에서 다음 명령을 실행하고 Vite가 출력하는 주소를 연다.

```sh
cd web/frontend
npm ci
npm run dev
```

- 개발 서버는 기본적으로 `/api/v1/` 요청을 `http://127.0.0.1:8000/api/v1/`로 전달한다. Django 서버가 없으면 데이터 영역에 오류와 재시도 버튼이 표시된다.
- API 주소가 다르면 `web/frontend/.env.local`에 `VITE_API_BASE_URL=https://example.org/api/v1/`처럼 API 경로까지 적고 개발 서버를 다시 시작한다. 브라우저에 공개되는 값이므로 비밀 키를 넣지 않는다.
- `web/frontend`에서 `npm run build`로 `dist/`를 만든다. 배포 시 API 경로를 제외한 화면 경로는 새로고침해도 `index.html`이 열리도록 설정한다.
- 작품 정보의 출처는 [VNDB](https://vndb.org/)다.

## 게임 페이지

`/play`는 같은 출처의 `/game/index.html`을 16:9 iframe으로 연다. 게임 파일이 없거나 로딩이 실패하면 재시도와 [Windows 실행 파일 안내](https://github.com/shotgun1107/project-blossom/actions/workflows/release-build.yml)를 보여 준다. GitHub 로그인 후 성공한 배포 빌드의 Artifacts에서 `ProjectBlossom-windows-…`를 받아 압축을 푼다.

### 빌드와 배치

Python 3.11 이상과 `tools/dialogue/requirements.txt`의 의존성을 준비한다. 저장소 루트에서 Git Bash로 실행한다. Windows에서는 `HIDDEN`을 로컬 숨은 실행 래퍼의 절대 경로로 지정한다. 예를 들어 주 작업 폴더에서는 `HIDDEN="$PWD/build/pi-quality/hidden"`이다.

```bash
set -eo pipefail
args=()
# Web 프리셋이 아직 합쳐지지 않은 브랜치에서만 #208의 설정을 읽는다.
if ! grep -q '^name="Web"' game/export_presets.cfg; then
  mkdir -p build/tmp
  git fetch origin refs/pull/208/head
  git show FETCH_HEAD:game/export_presets.cfg > build/tmp/web-presets.cfg
  args=(--presets build/tmp/web-presets.cfg)
fi
"C:/Program Files/Git/bin/bash.exe" "$HIDDEN" python -B -m web.build_game "${args[@]}"
cd web/frontend
npm ci
npm run build
npm run preview
```

- 스크립트는 게임 사본에 대본을 배치하고 Godot 4.7.2의 단일 스레드 출시판을 만든다. 처음에는 편집기와 내보내기 템플릿을 `build/toolchain/`에 받는다. `--presets`는 사본에만 적용한다. 로그는 `build/web-export.log`에 있다.
- `web/frontend/public/game/`에는 생성된 파일만 둔다. 이 경로와 `dist/`는 Git에서 제외한다. 게임이 바뀌면 배치 후 `npm run build`를 다시 실행한다. 개발 중에는 `npm run dev`로 `public/game/`을 직접 제공한다.
- `/play`에서 [타이틀 화면](frontend/screenshots/play.png)을 확인하고 첫 버튼으로 새 게임을 시작한다. 저장은 해당 브라우저의 IndexedDB에 남는다. [웹 내보내기 검증](https://github.com/shotgun1107/project-blossom/pull/208)에서 확인한 한글 글꼴 문제는 남아 있다.

### Django와 함께 배포하기

운영은 같은 HTTPS 출처로 제공한다. `/game/`과 `/api/v1/`을 먼저 처리하고 나머지 Vue 페이지 경로에만 `dist/index.html`을 돌려준다. 게임 파일을 찾지 못하면 404로 응답한다.

Django가 게임 파일을 제공할 때는 서버에 `web/frontend/dist/game/`, `game_files.py`, `game-files.json`을 프론트엔드 폴더 구조 그대로 둔다. 저장소 루트를 `PYTHONPATH`에 넣고 Django 배포 설정에서 기존 미들웨어 목록 끝에 다음 줄을 추가한다. `/game/`의 GET·HEAD를 Django로 전달한다.

```python
MIDDLEWARE += ["web.frontend.game_files.serve_game"]
```

Vite 개발·미리보기와 Django는 [같은 파일 목록과 Content-Type](frontend/game-files.json)을 사용한다. `.wasm`은 `application/wasm`, `.pck`는 `application/octet-stream`이다. 게임 응답에만 `X-Frame-Options: SAMEORIGIN`과 `Cache-Control: no-cache`를 적용한다. 정적 서버로 직접 제공해도 같은 설정을 쓴다. 스레드가 꺼져 있어 COOP·COEP를 추가할 필요가 없다. Django의 기존 보안 설정은 유지한다.
