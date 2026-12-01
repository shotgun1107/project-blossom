# 대사 엔진 설계

2026-12-01에 정했다. 최종 결정은 코드·스토리 담당(김시열)이 한다. 조사 원문은 Git 밖 `build/research/13~19`에 있고, 결정에 쓴 사실만 아래 "근거"에 옮겼다.

## 뭘 만드나

미연시 대사를 실행하는 우리 엔진. 대본 파일을 검사·변환하는 도구(Python), 대본을 실행하는 실행기(GDScript), 화면에 보여 주는 표시 층(Godot 씬)으로 나뉜다.

## 요구사항

김시열이 정한 것이다.

1. 기존 대사 플러그인을 쓰지 않고 직접 만든다. 극찬받는 엔진들의 철학, 그 철학을 지키려고 내린 설계 결정, 실제 장단점을 조사해 본뜬다.
2. 원고(스토리)는 사람이 쓰고, 대본은 AI가 원고를 옮겨 적는다. 그래서 대본 문법은 사람이 쓰기 쉬울 필요가 없다. AI가 틀리지 않게 쓰고 도구가 전부 검사할 수 있는 형식이어야 한다.
3. 대본은 실제 데이터 문법(YAML)으로 쓴다. JSON을 사람이나 AI가 직접 쓰는 것은 유지보수가 어려워 쓰지 않는다.
4. 변수, 인물 이름, 대사 텍스트를 장면 흐름에서 분리한다.
5. 여러 언어를 낸다: 한국어(원문), 영어, 일본어, 중국어, 프랑스어.
6. 텍스트 파일은 실제 게임처럼 `키: 텍스트`만 있는 평평한 파일이다.
7. 결정은 사용자 의견에 맞추지 않고 실제 게임의 관리 방식으로 확인한다. 아래 "근거"가 그 확인 결과다.

## 원칙

1. **원고는 사람이, 대본은 AI가, 판정은 도구가.** 대본이 맞는지는 사람 눈이 아니라 검사기가 정한다.
2. **실행과 표시를 나눈다.** 실행기는 화면 없이 돈다. 게임과 테스트가 같은 실행기를 쓴다(편집기 미리보기와 실제 게임이 달라지는 문제를 막는다).
3. **미연시 기본기는 엔진이 처음부터 준다.** 되감기, 읽은 대사 스킵, 자동 진행, 백로그, 세이브 슬롯.
4. **모든 대사 줄에 ID가 있다.** 읽음 표시, 세이브 위치, 번역, 나중의 음성까지 같은 ID로 잇는다.
5. **세이브는 위치와 상태를 함께 저장한다.** 엔딩은 플레이 내내 쌓인 상태(부상, 능력, 함께하는 히로인 등)로 갈린다. 상태 변수는 미리 선언하고 타입·기본값·범위를 정한다.
6. **모든 분기를 도구가 돈다.** 막다른 길, 도달할 수 없는 대사·장면·엔딩을 CI가 잡는다.

## 파일 구조

```
game/대본/
  정의/인물.yml        인물 ID와 표정 목록
  정의/상태.yml        상태 변수: 타입, 기본값, 범위
  정의/자원.yml        배경·음악·효과음 ID와 파일 경로
  장면/1장/객잔.yml     흐름만. 대사 자리에는 텍스트 키
  글/ko/1장.yml         원문. 키: 텍스트
  글/en/1장.yml         번역. 키: 텍스트
  글/ja/ … 글/zh/ … 글/fr/ …
  글/용어집.yml         인물명·고유명사의 언어별 번역
```

장면 예시:

```yaml
- 배경: 객잔_낮
- 음악: 평온
- 등장: {인물: 설화, 표정: 웃음}
- 설화: 객잔_인사
- 주인공: 객잔_강호_속마음
- 선택:
    - 글: 객잔_선택_검
      더함: {경계: 1}
    - 글: 객잔_선택_인사
      더함: {호감.설화: 1}
      이동: 객잔_대화
    - 글: 객잔_선택_주저앉기
      조건: 부상.주인공 >= 2
      이동: 설화_치료
```

글 예시:

```yaml
# 글/ko/1장.yml
인물_설화: 설화
객잔_인사: 어서 오세요, 손님. 처음 보는 얼굴이네요.
객잔_강호_속마음: (여긴… 꿈에서 보던 강호다.)
```

- 키는 게임 전체에서 하나뿐이다. 장면·용도를 앞에 붙여 구분한다. 키는 AI가 짓고 중복은 검사기가 잡는다.
- 글 파일에는 `키: 텍스트` 말고 아무것도 넣지 않는다. 번역 당시 원문 지문, 번역용 맥락은 도구가 다른 파일로 관리한다.
- 문법 세부(명령 이름, 조건식 문법)는 이 예시를 출발점으로 구현하면서 정하고 이 문서에 고친다.

## 처리 흐름

1. **원본**: YAML. 엄격 모드로 읽어 `예`/`no` 같은 값이 참·거짓으로 바뀌는 사고를 막는다.
2. **검사기**(Python, `tools/`): 아래 검사를 통과하면 실행용 JSON과 Godot 번역 파일을 `build/`에 만든다. 게임은 변환된 파일만 읽는다(Godot은 YAML을 기본으로 못 읽는다).
3. **실행기**(GDScript): JSON을 실행한다. 다음 대사, 선택지, 상태 변경을 내놓고 화면은 모른다.
4. **표시 층**(Godot 씬): 대사창, 선택지, 백로그, 세이브 화면. 텍스트는 Godot 기본 번역 기능 `tr("키")`로 읽는다.

## 검사 목록

| 검사 | 막는 것 |
|---|---|
| 형식 | 스키마 위반, 모르는 명령, 오타 |
| 참조 | 정의에 없는 인물·표정·상태·자원·장면 |
| 키 | 빈 키(장면이 쓰는데 원문에 없음), 고아 키(원문에만 있음), 중복 키 |
| 상태 | 선언 안 한 변수, 범위를 벗어나는 변경, 타입 불일치 |
| 분기 | 막다른 길, 도달할 수 없는 대사·장면·엔딩 |
| 미번역 | 언어별로 빠진 키 수 |
| 낡은 번역 | 원문이 바뀐 뒤 갱신 안 된 번역. 번역할 때의 원문 지문을 도구 관리 파일에 두고 비교한다(Unreal 방식) |
| 끼워 넣는 값 | `{이름}` 같은 자리가 언어마다 같은지 |
| AI 번역 사고 | 거부·사과 문구, 원문이 그대로 남은 번역 |
| 용어 | 용어집과 다른 인물명·고유명사 |
| 넘침 | 의사 번역(Godot 내장)으로 대사창·버튼 넘침 |

## 번역 절차

1. 한국어 원고를 확정하고 해당 범위의 원문을 동결한다.
2. 도구가 번역 맥락 묶음을 만든다: 화자, 장면, 앞뒤 대사, 인물 설명, 용어집, 글자 수 제한.
3. AI가 맥락 묶음을 보고 언어별 글 파일을 채운다.
4. 검사기가 미번역, 낡은 번역, 끼워 넣는 값, 거부 문구, 용어를 검사한다.
5. 게임 안에서 의사 번역과 실제 번역으로 화면을 확인한다.

한국어 조사는 엔진이 처리한다. `{이름:이/가}`처럼 쓰면 앞 글자의 받침을 보고 고른다.

## 안 하는 것

- **대본 안에 코드 넣기**(Ren'Py의 Python, Tyrano의 JavaScript): 세이브가 꼬이는 원인이다. 게임 기능은 Godot에 등록한 명령으로만 부른다.
- **대본을 GDScript 함수로 쓰기**: 함수 중간 위치를 저장할 수 없어 중간 세이브·되감기가 안 되고, 분기를 미리 분석할 수 없다.
- **대괄호 태그 문법**(KAG·Tyrano의 `[l][r][s]`): 그 엔진 사용자 불만이 가장 많았다.
- **노드 그래프 편집 도구**(articy): 2인 팀에는 과하다.
- **다섯 언어 모두 사람이 최종 검수**: 우리 둘로는 못 한다. 검사기와 게임 안 확인으로 대신하고 이 한계를 받아들인다.

## 미정

- 명령 이름과 조건식 문법의 세부
- 세이브 형식의 버전 호환 방식
- 언어별 대사창 넘침 기준
- 음성 연결(지금은 넣지 않는다)

## 다 됐다고 판정하는 방법

- `대본/` 예시 장면이 검사기를 통과하고, 일부러 망가뜨린 대본은 위 검사 목록대로 실패한다.
- 실행기를 화면 없이 돌려 모든 분기를 탐색한 결과가 나온다.
- 게임 실행 검사에서 예시 장면을 대사 → 선택지 → 분기 → 세이브 → 불러오기 → 되감기까지 돌린 녹화가 나온다.
- 언어를 바꾸면 같은 장면이 번역 텍스트로 나온다.

## 근거

조사일 2026-12-01. Luna가 원문을 열었다고 보고한 자료다. 총괄이 원문을 다시 대조하지는 않았다.

### 엔진들의 철학과 결과

| 사실 | 출처 |
|---|---|
| Ren'Py는 쉬운 대본 언어로 누구나 큰 미연시를 쓰게 한다는 목표로, 되감기·읽은 대사 스킵·자동 진행·세이브를 기본 기능으로 넣었다. 버전이 바뀌면 세이브 호환을 보장하지 않고, 대본 안 Python 값은 저장에 주의가 필요하다고 공식 문서가 적는다 | [Why Ren'Py](https://www.renpy.org/why.html), [Save, Load, Rollback](https://www.renpy.org/doc/html/save_load_rollback.html) |
| Naninovel은 작가는 코딩 없이 대본만, 개발자는 C#으로 확장하게 나눴다. 되감기 스냅샷 기본 1024개, 읽은 대사는 실행한 명령 기록으로 관리한다 | [Naninovel](https://naninovel.com/), [Configuration](https://naninovel.com/guide/configuration) |
| KiriKiri Z 공식 설문(90명)에 "너무 어렵다" 15건, "쓰기 쉬운 시스템이 없다" 22건이 나왔다 | [KiriKiri Z 설문](https://krkrz.github.io/enquete1_result.html) |
| Ink는 대본이 깔끔하고 순서대로 읽혀 분기를 눈으로 검사할 수 있게 하는 것을 목표로 했다. 대본을 JSON으로 컴파일하고 화면 표시는 게임에 맡긴다. 한 프로젝트 회고는 편집기 미리보기와 실제 게임 동작이 달라 버그가 났다고 적었다 | [Writing with Ink](https://github.com/inkle/ink/blob/master/Documentation/WritingWithInk.md), [Methodyca 회고](https://dlg.tlu.ee/methodyca/docs/MethodycaDev.pdf#page=45) |
| Yarn Spinner는 "a language for writers, not a language for coders"를 내세웠다. 실행기와 표시를 나누고 줄마다 ID를 붙인다. 대본 구조에서 도달할 수 없는 줄을 찾고 모든 경로 순서를 만들어 번역 검수에 썼다. 기본 세이브는 대화 위치를 저장하지 않는다 | [Yarn Spinner 설계 글](https://www.gamedeveloper.com/programming/deep-dive-yarn-spinner), [Variables and Storage](https://yarnspinner.dev/docs/unity/05-connecting-to-your-game/04-variables-and-storage/) |
| Disco Elysium은 articy로 썼고, 대사량이 커지자 도구가 느려지고 멈췄다고 작가가 말했다 | [PC Gamer](https://www.pcgamer.com/games/rpg/disco-elysium-had-so-much-text-it-broke-the-branching-narrative-software-we-were-writing-too-much/) |
| 조사한 엔진·도구 중 모든 분기를 자동으로 다 도는 기능을 정식 출시한 곳은 확인되지 않았다(Yarn은 준비 중 표시) | [Yarn Spinner 문서](https://www.yarnspinner.dev/docs/) |

### 실제 게임의 텍스트 관리

| 사실 | 출처 |
|---|---|
| Paradox(EU4)는 언어별 yml에 `키:0 "텍스트"`를 두고 이벤트 스크립트가 키를 참조한다. 키가 없으면 키 이름이 화면에 그대로 뜬다. `:0`은 옛 번역 버전 번호이고 CK3에서는 폐기됐으며, 원문 변경 추적 기능은 확인되지 않았다 | [EU4 현지화 위키](https://www.eu4cn.com/wiki/%E6%9C%AC%E5%9C%B0%E5%8C%96), [CK3 Localization](https://github.com/jesec/ck3-modding-wiki/blob/master/wiki_pages/Localization.md) |
| Baldur's Gate 3는 자체 대사 도구가 대사마다 `h<uuid>` 핸들을 내용 기반으로 자동 생성하고 언어별 문자열 DB에 연결한다 | [BG3 Adding Localisation](https://docs.baldursgate3.game/index.php?title=Adding_Localisation) |
| The Witcher 3는 키가 있는 문자열 DB를 CSV로 주고받았다. 계속 바뀌는 대사의 번역·녹음·립싱크를 맞추는 일이 제작상 어려움이었다 | [REDkit 문서](https://cdprojektred.atlassian.net/wiki/spaces/W3REDkit/pages/6329166/TOOL%2BLocalized%2BStrings%2BEditor), [MCV 인터뷰](https://mcvuk.com/development-news/producer-of-the-month-cd-projekt-reds-john-mamais/) |
| Factorio는 번역마다 Git 저장소를 두다가 관리 부담으로 Crowdin으로 옮겼다 | [Friday Facts #48](https://www.factorio.com/blog/post/fff-48) |
| Godot 4.7은 CSV(첫 열 키, 나머지 열 언어)와 PO를 지원하고 `tr()`로 읽는다. 원문 변경 표시는 PO의 fuzzy에만 있다. 의사 번역이 내장돼 있다 | [Godot CSV 번역](https://docs.godotengine.org/en/4.7/tutorials/i18n/localization_using_spreadsheets.html), [Godot gettext](https://docs.godotengine.org/en/4.7/tutorials/i18n/localization_using_gettext.html), [의사 번역](https://docs.godotengine.org/en/latest/tutorials/i18n/pseudolocalization.html) |
| Unreal은 번역마다 당시 원문을 저장해 두고 원문이 바뀌면 "Needs Review"로 표시한다 | [Unreal Localization Overview](https://dev.epicgames.com/documentation/unreal-engine/localization-overview-for-unreal-engine?application_version=5.9) |
| 업계 번역 키트는 문자열 ID, 원문, 개발자 메모(화자, 최대 글자 수, 용도), 스크린샷, 캐릭터 설명, 용어집을 함께 준다. 문장을 여러 키로 쪼개면 번역 맥락이 사라진다 | [IGDA](https://igda.org/resources-archive/how-developers-localize-game-characters-names-voices-and-more-facts-finer-points/), [Meta 현지화 문서](https://developers.meta.com/vr/design/localization/), [INLINGO](https://inlingogames.com/blog/korean-localization-a-guide-for-game-developers/) |
| LQA 동안 원문을 동결하고, 바꾸면 해당 키를 재검사 대상으로 표시한다 | [IGDA LQA 가이드](https://igda.org/news-archive/how-to-get-the-most-from-lqa-what-it-is-and-best-practices/) |
| 한국어 조사는 MS 스타일 가이드가 `{0}은(는)`처럼 적고, MapleStory Worlds는 받침에 따라 조사를 고르는 포맷 기능을 제공한다 | [MS 한국어 스타일 가이드](https://ftp.ntu.edu.tw/pub/cpatch/g/glossary/microsoft_styleguide_kor.pdf), [MapleStory Worlds](https://maplestoryworlds-creators.nexon.com/ko/docs?postId=968) |
| 미연시 Muv-Luv Girls Garden은 생성형 AI 번역을 썼다고 밝혔고, 출시 직후 일부 대사에 "I can't provide a translation for explicit sexual content"가 표시됐다는 제보가 보도됐다. 개발사는 번역 문제를 사과하고 QA 절차 개편을 발표했다 | [Steam](https://store.steampowered.com/app/4789870), [AUTOMATON](https://automaton-media.com/en/news/muv-luv-girls-garden-global-steam-release-off-to-rocky-start-amidst-ai-localization-mishaps-and-apparent-changes-to-character-designs/), [공지](https://muvluv.com/en/news/1131/) |
