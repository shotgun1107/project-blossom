# Godot 웹 내보내기와 Vue 게임 페이지

**같은 출처의 Vue `/play`에서 단일 스레드로 실행하고 이어하기까지 할 수 있다. 다만 현재 게임에는 한글 글꼴이 없어 그대로 공개하면 대사를 읽을 수 없다.** [#198](https://github.com/shotgun1107/project-blossom/issues/198)의 검증 범위는 Windows x64, Godot 4.7.2 stable 공식 출시 템플릿, 숨은 Chrome 158.0.8127.108(헤드리스, SwiftShader), Vue 3.5.47로 만든 최소 페이지다. 실제 서비스와 다른 브라우저는 미확인이다.

## 무엇을 확인했나

`127.0.0.1` 정적 서버에서 960×540 iframe을 띄웠다. WebGL 2와 보안 컨텍스트는 참, `crossOriginIsolated`는 거짓, `typeof SharedArrayBuffer`는 `"undefined"`였다. 응답에 COOP·COEP가 없었고 생성 HTML의 `GODOT_THREADS_ENABLED`는 `false`였다. 콘솔에도 `single-threaded, no GDExtension support`가 찍혔다.

| 시험한 게임 | 직접 조작으로 확인한 범위 | 9개 파일 합계 (압축 전) |
|---|---|---:|
| `main` `30d7ef1` + Web 프리셋 | 타이틀 → 새 게임 → 세 번째 선택지 → `시연무대` 길잡이 대사. 한글은 네모로 보인다. | 44,848,265 B |
| 위 게임 사본에 [PR #181의 대본](https://github.com/shotgun1107/project-blossom/tree/47a61673d100220ad68589def054f344328f4a9d/game/대본) 적용 | 기본판에 없는 네 번째 선택지로 0장 `감정서빈방` 진입. 단독 페이지와 iframe 모두 동작한다. iframe에서 감정서 팝업, 저장·복원까지 확인했다. | 44,873,169 B |
| 0장 사본에만 한글 글꼴 추가 | 타이틀·선택지·본문의 한글이 보인다. 회수 → 숟가락 조사 → 폐기 → 급여 명세서 → `엔딩 · 감정서제402호`까지 도달했다. 중간 대사는 전체 스킵으로 넘겼다. | 51,606,434 B |

기본판 `index.wasm`은 39,514,754 B, `index.pck`는 4,998,892 B, `index.js`는 279,815 B다. 0장 대본을 넣으면 팩은 5,023,796 B다. 기본판 wasm과 팩을 각각 gzip 레벨 6으로 압축한 크기는 약 10.24 MB와 3.05 MB다. 실제 망에서의 전송량·로딩 시간은 미확인이다.

### 남은 문제와 근거

- **한글 표시**. 기본판과 0장 사본 모두 영어·숫자·그림 속 글자는 보이지만 메뉴와 대사 글자는 코드값이 든 네모로 나온다. 0장 시험 사본에 [Noto Sans KR](https://github.com/google/fonts/tree/main/ofl/notosanskr)을 넣고 `project.godot`의 `[gui]` 아래 `theme/custom_font.web="res://NotoSansKR.ttf"`를 지정하자 같은 대사가 읽혔다. 배포 전에 한글 글꼴·굵기·라이선스 표기와 [Godot 기본 글꼴](https://docs.godotengine.org/en/stable/classes/class_projectsettings.html#class-projectsettings-property-gui-theme-custom-font)을 정해 게임에 포함하고 줄바꿈을 확인한다. 이 프리셋에는 대조용 글꼴과 설정이 없다.
- **저장**. 개발자 도구의 IndexedDB `/userfs` → `FILE_DATA` → `/userfs/godot/app_userdata/Project Blossom/saves/`에 `auto.json`(빈방 명령 6), `quick.json`(팝업 뒤 명령 8)이 생겼다. 빠른 저장 내용이 반영된 뒤 Chrome을 완전히 닫고 같은 프로필·출처로 다시 열었다. ‘이어하기 → 빠른 불러오기’로 복원한 화면은 저장 전과 PNG 해시가 같았다. 다음 줄로 넘기자 `read.json`에 `감정서_빈방_방머리`가 추가됐다.
- 저장은 브라우저 로컬에 남는다. 사이트 데이터 삭제·차단, 비공개 탐색, 다른 출처의 iframe, 쓰기 직후 탭 닫기에서는 유지 여부를 보장할 수 없다. 동일 출처에서 다른 판을 함께 시험할 때는 별도 프로필로 분리한다. [슬롯의 대본 해시 검사](dialogue-engine.md#세이브와-되감기) 때문에 대본이 바뀌면 옛 슬롯을 못 열 수 있다.
- 로컬 증거는 해당 작업 폴더의 `build/godot-web-spike/`에 있다. `export.log`·`font.log`는 내보내기, `browser.log`·`browser-font.log`는 요청·엔진·저장 키, `evidence.log`는 크기와 복원 비교다. `chapter-start.png`와 `font-start.png`로 글꼴 차이를, `chapter-body.png`와 `chapter-loaded.png`로 복원 상태를, `font-finish.png`로 엔딩을 확인할 수 있다. 생성물은 Git에서 제외한다.

## 내보내기

Windows Git Bash에서 4.7.2 편집기와 같은 버전의 내보내기 템플릿(`web_nothreads_release.zip` 포함), `tools/dialogue/requirements.txt`의 의존성을 준비한다. `GODOT`은 편집기 실행 파일, `HIDDEN`은 로컬 숨은 실행 래퍼의 절대 경로다. 저장소 루트에서 실행한다.

```bash
set -eo pipefail
out=build/godot-web-spike/site/blossom
mkdir -p "$out" build/tmp
work=$(mktemp -d build/tmp/web-XXXXXXXX)
git archive HEAD game | tar -x -C "$work"
python -B -m tools.dialogue.build --game "$work/game" --output "$work/dialogue"
"C:/Program Files/Git/bin/bash.exe" "$HIDDEN" "$GODOT" --headless --path "$work/game" --import
"C:/Program Files/Git/bin/bash.exe" "$HIDDEN" "$GODOT" --headless --path "$work/game" --export-release Web "$(cygpath -am "$out/index.html")"
python -m http.server 8080 --bind 127.0.0.1 --directory build/godot-web-spike/site
```

`HEAD`에 있는 게임을 복사하므로 0장은 그 대본이 포함된 리비전에서 확인한다. 먼저 대본을 변환·배치해야 `generated/dialogue/program.json`과 번역이 팩에 들어간다. 가져오기·내보내기 로그에 오류가 없는지 확인한다. `http://127.0.0.1:8080/blossom/index.html`에서 직접 실행하고, 아래와 같이 서비스에도 붙여 본다.

## Vue와 정적 서버에 붙이기

생성된 `blossom/`을 통째로 Vue의 `public/blossom/`에 놓고 빌드하거나 같은 출처의 `/blossom/`으로 별도 제공한다. `/play` 컴포넌트에는 다음과 같이 넣는다. 프레임을 클릭한 뒤 키 입력과 소리를 확인한다.

```vue
<template>
  <iframe
    src="/blossom/index.html"
    title="Project Blossom"
    allow="autoplay; fullscreen"
    style="display: block; width: 100%; aspect-ratio: 16 / 9; border: 0"
  ></iframe>
</template>
```

- 운영은 HTTPS로 제공한다. `/blossom/` 정적 경로를 Vue 라우터의 HTML 대체 응답보다 먼저 처리한다. 파일명을 유지하고 HTML·JS·wasm·팩을 한 번에 교체한다. 없는 파일은 404로 응답한다.
- `Content-Type`은 `.html`에 `text/html`, `.js`에 `text/javascript`, `.wasm`에 `application/wasm`, `.pck`에 `application/octet-stream`, `.png`에 `image/png`를 쓴다. gzip·Brotli로 실제 압축한 경우에만 각각 `Content-Encoding: gzip`·`br`을 보낸다.
- 현재 [Web 프리셋](../../export_presets.cfg)은 스레드·확장·PWA를 끈다. **SharedArrayBuffer와 격리 헤더가 필요 없다.** 스레드를 켤 경우 최상위 페이지와 iframe의 격리 정책을 함께 검토하고 `Cross-Origin-Opener-Policy: same-origin`, `Cross-Origin-Embedder-Policy: require-corp` 환경에서 외부 리소스와 함께 재검증한다. 스레드 사용판, 모바일 성능, 실제 오디오 재생은 이번에 검증하지 않았다. [Godot 웹 배포와 저장 제약](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html) · [웹 내보내기 옵션](https://docs.godotengine.org/en/stable/classes/class_editorexportplatformweb.html)
