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
