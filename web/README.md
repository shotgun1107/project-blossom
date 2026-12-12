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
표지의 성적 표현·폭력 표시 점수가 둘 다 0이면 URL만 담는다.

비상업용 API에서 투표 수 기준으로 다시 수집하려면 `python manage.py fetch_vndb --count 600`을 실행한다.
네트워크·응답 오류나 수량 부족 시 명령이 실패하고 기존 파일을 유지한다.
새로 수집한 fixture는 작품·태그 테이블이 비어 있는 DB에서 위 방법으로 불러온다.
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
- `GET / POST endings/`는 본인 기록 전용이다. `ending_code`는 1~100자의 문자·숫자·밑줄·하이픈을 받고
  사용자별 중복을 막는다. 게임의 발급 목록과 태그가 미정이라 코드 진위는 확인하지 않는다.
  이름·루트·장은 `null`이며 `ENDING_TAGS`에 연결한 코드만 추천에 반영된다.
- `POST ai/articles/<id>/summary/`는 로그인한 사용자가 요청하면 글 제목·본문을 GMS로 보내고
  `summary`와 `has_spoiler`를 반환한다. 백엔드 `.env`에 `GMS_API_KEY`, OpenAI 호환
  `GMS_BASE_URL`, JSON 출력을 지원하는 `GMS_MODEL`을 설정한다. 설정 누락은 503, 호출·응답 오류는 502다.
