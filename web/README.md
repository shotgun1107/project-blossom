# Project Blossom 웹 서비스

## 백엔드

Django 5.2와 Django REST Framework를 사용한다. 로컬 데이터베이스는 SQLite다.
저장소 루트에서 Git Bash로 아래 명령을 실행한다. Python 3.14에서 확인했다.

~~~bash
cd web/backend
python -m venv .venv
source .venv/Scripts/activate
python -m pip install -r requirements.txt
cp -n .env.example .env
python -c "from django.core.management.utils import get_random_secret_key; print(get_random_secret_key())"
~~~

마지막 줄에서 나온 값을 `.env`의 `DJANGO_SECRET_KEY`에 작은따옴표로 감싸서 넣는다.
이미 키가 있으면 유지한다. macOS와 Linux에서는 `source .venv/bin/activate`로 가상환경을 켠다.
기본 프론트엔드 출처는 `http://localhost:5173`이다. 다른 주소에서 띄울 때만
`FRONTEND_ORIGIN`에 실제 출처를 경로와 끝 슬래시 없이 지정한다.

~~~bash
python manage.py migrate
python manage.py loaddata vndb
python manage.py test
python manage.py runserver
~~~

[작품 목록](http://127.0.0.1:8000/api/v1/novels/)의 `count`로 적재 결과를 확인한다.
프론트엔드의 `VITE_API_BASE_URL`은 `http://127.0.0.1:8000/api/v1/`이다.
시험은 별도 DB를 쓰며 VNDB나 GMS를 호출하지 않는다.

### 작품 데이터

`novels/fixtures/vndb.json.gz`는 [VNDB](https://vndb.org/)의 작품 600개와 태그를
[Kana API](https://api.vndb.org/kana)로 수집한 JSON fixture다.
이 데이터베이스는 [VNDB 데이터 이용 조건](https://vndb.org/d17)에 따라
[Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/)으로 제공한다.
화면에도 VNDB 출처와 라이선스 링크를 표시한다. 그림 파일과 소개문은 포함하지 않았다.
학교 과제 발표에 쓰므로 아래 조건을 모두 통과한 작품만 수집한다.

- [Kana의 작품 필터](https://api.vndb.org/kana#vn-filters)에서 `release =`는 조건에 맞는 판본이
  하나라도 있으면 작품을 반환한다. [판본 필터](https://api.vndb.org/kana#release-filters)로
  공식 완전판(`official = 1`, `rtype = complete`, `patch != 1`) 중 전체이용가
  ([`minage = 0`의 의미](https://api.vndb.org/nyan#get-release)) 판본이 있는 작품을 고른다.
- 전체이용가 판본과 성인판이 함께 있는 경우까지 거르기 위해 별도로
  `["release", "!=", ["or", ["minage", "=", null], ["minage", ">", 0], ["has_ero", "=", 1]]]`을
  적용한다. 패치·비공식판을 포함한 어느 한 판본이라도 등급 미상, 연령 제한 또는 성인 콘텐츠 표시가 있으면 제외한다.
- `dtag = g235`로 [No Sexual Content](https://vndb.org/g235)가 직접 붙은 작품을 요청하고 응답에서도
  해당 태그와 `lie = false`를 확인한다. 분류가 `ero`인 태그나 성적 암시([g1274](https://vndb.org/g1274)),
  성폭력 피해([g499](https://vndb.org/g499)), 성매매([g646](https://vndb.org/g646)),
  고어([g161](https://vndb.org/g161)) 태그가 있으면 작품을 뺀다. 공통 선별 태그 `g235`는 추천에 쓰지 않는다.
- [표지 정보](https://api.vndb.org/kana#vn-fields)가 있고 `image.sexual`이 0이 아니면 작품을 제외한다.
  남은 표지도 `image.violence`가 0인 경우에만 URL을 저장한다.

VNDB에 등록된 판본과 사용자 태그에 근거한 선별이므로 미등록 판본이나 잘못된 분류는 놓칠 수 있다.
발표 전에는 표시할 작품과 표지를 직접 확인한다.

비상업용 API에서 투표 수 기준으로 다시 수집하려면 `python manage.py fetch_vndb --count 600`을 실행한다.
네트워크·응답 오류나 수량 부족 시 명령이 실패하고 기존 파일을 유지한다.
기존 DB에 그대로 덧씌우면 제외한 작품이 남거나 연결이 충돌할 수 있다.
기존 DB를 보관한 뒤 작품·태그 테이블이 비어 있는 새 DB에서 위 방법으로 불러온다.
소개문을 로컬에서 확인하려면
`python manage.py fetch_vndb --count 600 --include-descriptions --output ../../build/tmp/local.json`으로 받고
`python manage.py loaddata ../../build/tmp/local.json`을 기본 fixture 적재 대신 실행한다.

### API 문서

서버를 켠 뒤 [Swagger UI](http://127.0.0.1:8000/api/v1/docs/)에서 요청을 실행한다.
인증이 필요한 요청은 아래 ‘API 사용’ 절의 헤더 값 전체를 **Authorize**에 입력한다.
로컬 DB에도 쓰기·삭제가 반영된다. 로그아웃한 뒤에는 **Authorize**에서도 토큰을 지운다.

[OpenAPI YAML](http://127.0.0.1:8000/api/v1/schema/)과
[OpenAPI JSON](http://127.0.0.1:8000/api/v1/schema/?format=json)은 Django 코드에서 생성된다.
Swagger 화면의 스크립트와 스타일은 jsDelivr에서 받는다. 오프라인에서는 명세 파일을 직접 열 수 있다.

명세를 파일로 저장하고 검사하려면 `web/backend`에서 실행한다.

~~~bash
mkdir -p ../../build/tmp
python manage.py spectacular --validate --fail-on-warn --file ../../build/tmp/openapi.yaml
~~~

### 관리자 화면

`python manage.py createsuperuser`로 관리자를 만들고 [관리자 화면](http://127.0.0.1:8000/admin/)에 로그인한다.
회원을 찾아 고치거나 활동을 막고(`활성` 해제), 게시글·댓글을 고치거나 지울 수 있다. 작품 데이터는 위 수집 명령으로 갱신한다.
관리자 화면만 Django 세션으로 로그인하고 API는 토큰만 받는다. 디버그를 끈 상태라 로컬에서 화면 모양까지 보려면
`python manage.py runserver --insecure`로 서버를 켠다. 이 선택지는 로컬 확인에만 쓴다.

### API 사용

모든 경로는 `/api/v1/` 아래에 있다. 요청 본문은 JSON이다.

- `POST accounts/signup/`에 `username`, `nickname`, `password1`, `password2`를,
  `POST accounts/login/`에 `username`, `password`를 보낸다. 응답의 `key`를
  `Authorization: Token <key>`로 보낸다. `POST accounts/logout/`으로 토큰을 폐기한다.
- `GET novels/?q=&tag=g51&ordering=-rating&page=1`은 제목·원제와 태그 ID 또는 이름으로 검색한다.
  `title`, `released`, `rating`, `votecount` 앞에 `-`를 붙이면 내림차순이다.
  평점은 10점 만점이다. 출시일은 연도나 연월만 있을 수 있다.
  `GET novels/<id>/`은 관련 글과 비슷한 작품도 반환한다.
- `GET articles/?category=review&q=&page=1`은 최신순이며 작품과 게시글은 한 페이지에 20개씩이다.
  글 작성 시 `title`, `content`, `category`(`review`, `guide`, `ending`, `free`)가 필요하다.
  `has_spoiler`, `visual_novel`, 본인 소유 `ending_record`를 함께 보낼 수 있다.
  글·댓글 작성과 좋아요·찜·팔로우는 로그인해야 하며 글 수정과 글·댓글 삭제는 작성자만 할 수 있다.
- `GET recommendations/?limit=10`은 찜과 좋아요한 글의 작품별 태그 점수를 활동마다 더해
  코사인 유사도가 높은 순으로 1~50개를 반환한다. 공개 태그에서 스포일러 및 성인 분류를 제외한다.
  추천 이유는 내적 기여도가 높은 태그 최대 3개다. 동점은 평점·투표 수 순이다.
  비로그인 또는 취향 정보가 없으면 100표 이상 작품을 평점순으로 보여 주며 `score`는 `null`이다.
- `GET / POST endings/`는 본인 기록 전용이다. `ending_code`는 [게임이 발급하는 PB1 형식](../game/docs/design/ending-code.md)
  (`PB1-`과 소문자 16진수 32자)만 받고 사용자별 중복을 막는다. 게임의 발급 목록과 태그가 미정이라 코드 진위는 확인하지 않는다.
  이름·루트·장은 `null`이며 `ENDING_TAGS`에 연결한 코드만 추천에 반영된다.
- `POST ai/articles/<id>/summary/`는 로그인한 사용자가 요청하면 글 제목·본문을 GMS로 보내고
  `summary`와 `has_spoiler`를 반환한다. 백엔드 `.env`에 `GMS_API_KEY`, OpenAI 호환
  `GMS_BASE_URL`, JSON 출력을 지원하는 `GMS_MODEL`을 설정한다. 설정 누락은 503, 호출·응답 오류는 502다.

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

`/play`는 같은 출처의 `/game/index.html`을 16:9 iframe으로 연다. 게임 파일이 없거나 로딩이 실패하면 재시도 버튼을 보여 준다. Windows 실행 파일을 함께 배치했으면 페이지에서 바로 내려받고, 없으면 [배포 빌드](https://github.com/shotgun1107/project-blossom/actions/workflows/release-build.yml)의 Artifacts를 안내한다. Artifacts는 GitHub 로그인이 필요하고 보관 기한이 있다.

### 빌드와 배치

Windows에서 Python 3.11 이상과 `tools/dialogue/requirements.txt`의 의존성을 준비한다. 저장소 루트에서 Git Bash로 실행한다. `HIDDEN`은 로컬 숨은 실행 래퍼의 절대 경로다. 예를 들어 주 작업 폴더에서는 `HIDDEN="$PWD/build/pi-quality/hidden"`이다.

```bash
set -eo pipefail
"C:/Program Files/Git/bin/bash.exe" "$HIDDEN" python -B tools/check_game.py --release
"C:/Program Files/Git/bin/bash.exe" "$HIDDEN" python -B -m web.build_game --windows build/release-build/ProjectBlossom.exe
cd web/frontend
npm ci
npm run build
npm run preview
```

- 첫 명령은 Windows 실행 파일을 만들고 검사한다. 웹 플레이만 필요하면 이 명령과 `--windows`를 뺀다.
- 둘째 명령은 게임 사본에 대본을 배치하고 Godot 4.7.2의 단일 스레드 출시판을 만든다. 처음에는 편집기와 내보내기 템플릿을 `build/toolchain/`에 받는다. 로그는 `build/web-export.log`에 있다.
- `web/frontend/public/game/`에는 배치한 파일만 둔다. 이 경로와 `dist/`는 Git에서 제외한다. 게임이 바뀌면 배치 후 `npm run build`를 다시 실행한다. 개발 중에는 `npm run dev`로 `public/game/`을 직접 제공한다.
- `/play`에서 타이틀 화면을 확인하고 첫 버튼으로 새 게임을 시작한다. 저장은 해당 브라우저의 IndexedDB에 남는다. 웹 빌드에는 아직 한글 글꼴이 없어 게임 안의 한글이 네모로 보인다. [웹 내보내기 설계](../game/docs/design/web-export.md#남은-문제와-근거)를 참고한다.

### Django와 함께 배포하기

운영은 같은 HTTPS 출처로 제공한다. `/game/`과 `/api/v1/`을 먼저 처리하고 나머지 Vue 페이지 경로에만 `dist/index.html`을 돌려준다. 게임 파일을 찾지 못하면 404로 응답한다.

Django가 게임 파일을 제공할 때는 서버에 `web/frontend/dist/game/`, `game_files.py`, `game-files.json`을 프론트엔드 폴더 구조 그대로 둔다. 저장소 루트를 `PYTHONPATH`에 넣고 Django 배포 설정에서 기존 미들웨어 목록 끝에 다음 줄을 추가한다. `/game/`의 GET·HEAD를 Django로 전달한다.

```python
MIDDLEWARE += ["web.frontend.game_files.serve_game"]
```

Vite 개발·미리보기와 Django는 [같은 파일 목록과 Content-Type](frontend/game-files.json)을 사용한다. `.wasm`은 `application/wasm`, `.pck`는 `application/octet-stream`이다. 게임 응답에만 `X-Frame-Options: SAMEORIGIN`과 `Cache-Control: no-cache`를 적용한다. 정적 서버로 직접 제공해도 같은 설정을 쓴다. 스레드가 꺼져 있어 COOP·COEP를 추가할 필요가 없다. Django의 기존 보안 설정은 유지한다.
