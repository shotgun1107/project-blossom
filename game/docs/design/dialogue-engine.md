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
- 명령과 조건의 형식은 아래 ‘대본 문법 v0’을 따른다.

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

## 대본 문법 v0

장면 파일 하나는 명령 배열 하나다. 장면 ID는 확장자를 뺀 파일명이며 하위 폴더에 관계없이 유일하다. 시작 장면 ID는 `시작`이다. 명령은 키 하나인 매핑이다. 아래 표의 필드만 허용한다. 별도 표시가 없는 필드는 필수다.

| 명령 키 | 값 | 실행 결과 |
|---|---|---|
| 인물 ID | 대사 글 키 | 화자와 줄 ID를 내고 입력을 기다린다. 내레이션은 예약어 `서술`로 같은 형식을 쓴다 |
| 배경, 음악, 효과음 | 같은 종류의 자원 ID | 표시 층에 지시하고 다음으로 간다. 배경·음악은 교체한다 |
| 등장 | `{인물, 표정}` | 인물의 현재 표정을 추가하거나 바꾼다 |
| 퇴장 | 인물 ID | 해당 인물을 화면에서 지운다 |
| 설정, 더함 | 상태 ID와 리터럴의 비어 있지 않은 매핑 | 설정은 선언 타입 값으로 대입하고 더함은 정수에만 정수를 더한다. 모든 결과가 유효할 때 한꺼번에 반영한다 |
| 분기 | 조건 항목 `{조건, 이동}` 하나 이상과 마지막 기본 항목 `{이동}` 하나 | 위에서부터 평가해 처음 참인 항목으로 즉시 이동한다. 모두 거짓이면 기본 항목으로 이동한다. 실행 중 입력을 기다리지 않는다 |
| 이동 | 장면 ID | 대상의 첫 명령으로 간다 |
| 선택 | 순서가 있는 항목 배열(1개 이상) | 아래 규칙에 따라 보이는 항목만 제시하고 응답을 기다린다 |
| 엔딩 | 엔딩 ID | ID를 결과로 내고 종료한다. 파일 끝에 닿는 것만으로 종료할 수 없다 |

선택 항목의 필수 필드는 `글`(선택지 키)이다. 선택 필드 `조건`은 생략하면 참이다. `설정` 또는 `더함` 하나를 붙일 수 있고 변경 형식은 명령과 같다. 실행기는 현재 상태로 조건을 평가한 뒤 선택된 글 키가 현재 목록에 있는지 검사한다. 해당 항목의 변경을 한 번 반영하고 `이동`이 있으면 점프하고 없으면 선택 명령 다음으로 진행한다. 유효한 선택지가 하나도 없으면 오류다. 상태에 따라 장면이나 엔딩을 자동으로 고를 때는 `분기`를 쓴다. 각 목적지는 장면 ID이며 조건식 문법은 `선택`과 같다. 기본 항목의 누락·중복·중간 배치는 컴파일 오류다.

조건식은 문자열이다. 원자는 `상태ID 비교연산자 리터럴`이고 연산자는 `== != < <= > >=`이다. 피연산자 양쪽 타입은 같아야 하며 순서 비교는 정수 전용이다. 리터럴은 부호 있는 십진 정수 또는 소문자 `true`, `false`다. 결합 우선순위는 괄호, 비교, `not`, `and`, `or` 순이며 이항 결합은 왼쪽부터다. 예를 들어 `부상.주인공 >= 2 and not (동행.설화 == true)`는 두 선언을 참조한다. 파서는 식 끝까지 소비하고 함수 호출·임의 코드·암묵적 타입 변환을 거절한다.

- ID의 각 조각은 한글 음절 또는 영문자로 시작하고 이후 한글 음절·영문자·숫자·밑줄을 허용한다. 점은 상태 ID 조각 사이에서만 쓴다. 인물 ID는 명령 예약어와 겹칠 수 없다.
- 인물 정의는 `인물ID → {이름: 글키, 표정: [표정ID, …], 설명: 문자열}`이다. 상태 정의는 `상태ID → {타입: 정수, 기본값, 최소, 최대}` 또는 `{타입: 논리, 기본값}`이다. 정수는 부호 있는 32비트이고 최소 ≤ 기본값 ≤ 최대다. 자원 정의는 `자원ID → {종류: 배경|음악|효과음, 경로: res://…}`이다. 검사기는 game/ 안의 실제 파일까지 확인한다.
- 입력 로더는 UTF-8 YAML의 매핑·배열·스칼라만 받고 중복 키·별칭·병합·사용자 태그를 거절한다. 스칼라를 먼저 문자열로 읽고 수치·논리 필드에서만 명시적으로 해석한다. 글 값은 비어 있지 않은 문자열로 유지한다.
- 언어별 장 파일을 합쳐 같은 키가 두 번 정의되면 오류다. 번역은 한국어 키를 그대로 쓴다. 대사와 선택지의 각 발생 위치에는 독립된 영구 글 키를 부여한다. 인물 이름 키는 공유한다. 문구 수정이나 줄 순서 변경으로 키를 다시 짓지 않는다. 용어집은 `용어ID → {ko, en, ja, zh, fr}` 매핑이며 각 값은 표기 문자열이다.

## 도구와 실행기 사이의 계약

`tools/dialogue/`의 Python 검사기는 파일·명령 순번·필드 경로를 보존해 오류 위치를 보고한다. 변환기는 검사된 자료에서만 `build/dialogue/`에 산출물을 만든다. 실행·내보내기 준비 단계에서 성공한 묶음을 게임의 생성 전용 `res://generated/dialogue/`로 복사한다. 이 경로는 Git 제외 대상으로 추가한다. 준비 실패 시 이전 결과로 검사나 빌드를 계속하지 않는다. 배포에는 실행용 JSON과 Godot 번역 리소스를 포함한다.

실행용 JSON의 루트 필드는 다음과 같다.

| 필드 | 예 또는 내용 |
|---|---|
| format, entry | 정수 0과 시작 장면 ID |
| characters, variables, assets | 정의 파일과 같은 ID별 매핑. 각 레코드는 위 정의 필드와 타입을 유지한다 |
| scenes | 장면 ID별 명령 배열. 커서는 장면 ID와 0부터 시작하는 배열 인덱스다 |
| 명령 레코드 | 대사는 `{"op":"대사","인물":"설화","글":"객잔_인사"}`, 서술은 인물 값 null이다. 다른 명령은 `{"op":"이동","값":"객잔_대화"}`처럼 명령 키와 값을 분리한다 |
| 분기 레코드 | `{"op":"분기","값":[{"조건":[">=","부상.주인공",2],"이동":"설화_치료"},{"이동":"객잔_대화"}]}`. 배열 순서를 보존한다 |
| 선택의 조건 | 생략하면 참. 비교 노드는 `[">=","부상.주인공",2]`, 결합 노드는 `["and", 왼쪽, 오른쪽]` 또는 `["not", 자식]`처럼 저장한다 |

`game/dialogue/runner.gd`의 단일 명령 전이 함수는 커서·상태·선택 응답을 받아 다음 커서·상태와 이벤트를 반환한다. 게임과 분기 검사가 이 함수를 공유한다. 화면과 응답을 주고받는 방식은 아래 ‘통신 규약’을 따른다. 배경·음악·인물별 표정은 복원 가능한 표시 상태로 남기고 일회성 효과음은 복원 시 다시 재생하지 않는다. 새 게임 기능은 실행기에 등록한 명령과 검사기 스키마를 함께 확장해야 한다.

언어별 글을 키로 조인해 UTF-8 CSV를 만든다. 헤더는 `keys,ko,en,ja,zh,fr`이고 표준 CSV 작성기로 따옴표·쉼표·줄바꿈을 보존한다. 준비 단계에서 Godot이 CSV를 가져오고 언어별 생성 Translation 리소스를 로드해 TranslationServer에 등록한다. 같은 커서에서 언어만 바꾸면 같은 이벤트의 키를 다시 번역한다. dialogue-build에서 한국어 CSV와 등록을 먼저 연결하고 dialogue-locales에서 나머지 언어를 추가한다. 개발 중 누락 번역은 언어별로 집계하고 한국어로 대체 표시한다. 출시용 묶음은 누락·낡은 번역이 있으면 생성을 실패시킨다.

## 통신 규약

연결자는 실행기를 반복 호출해 이벤트를 화면 부품에 나눠 준다. 실행기는 부품의 종류나 개수를 몰라도 된다. 표시할 문구는 글 키로 전달하고 각 부품이 `tr()`로 읽는다. 화면 부품이 연결자에게 돌려주는 응답은 진행과 선택 번호뿐이다. 게임 상태와 장면 이동은 실행기가 결정한다.

화면 부품은 아래 공통 인터페이스를 구현한다. 담당하지 않는 동작은 비워 두며, 선택에 응답하지 않는 부품은 `-1`을 반환한다.

| 이벤트 | 연결자와 화면 부품의 동작 |
|---|---|
| `stage` | `run_stage(change)`가 그림과 소리의 변경을 반영한다. 연결자는 완료를 기다리지 않고 다음 이벤트를 처리한다. |
| `say` | 참여하는 모든 부품에서 `run_line(line)`을 동시에 시작한다. 각 부품은 맡은 대사를 다 보여 주면 반환한다. 연결자는 모두 완료될 때까지 이 줄에서 기다린다. |
| `choose` | 부품들에 `run_options(options)`를 호출해 응답을 기다린다. 번호는 현재 화면에 보이는 항목만 순서대로 0부터 센다. `-1`은 응답 포기다. 유효한 선택 번호를 처음 반환한 부품의 응답만 확정하고, 나머지 부품에 `cancel_options()`를 호출한다. 연결자는 확정한 번호를 해당 항목의 글 키로 바꿔 실행기에 전달하고 뒤늦은 응답은 무시한다. 모든 부품이 `-1`을 반환하면 선택을 처리할 수 없는 오류로 보고 즉시 실패한다. |
| `end` | 연결자는 엔딩에서 실행기 호출을 끝낸다. |

수동 입력, 타이머, 비동기 응답이 겹쳐도 같은 대기점을 한 번만 완료한다. 불러오기나 되감기를 시작하면 기존 대기 작업과 응답을 모두 무효화한다. 복원 전의 입력이나 뒤늦게 끝난 부품이 복원된 대사나 선택지를 진행시킬 수 없다.

### 인물 배치

무대는 등장 순서로 인물을 가로로 균등 배치한다. 화면 왼쪽을 0, 오른쪽을 1로 두면 n명 중 k번째 인물의 위치는 k/(n+1)이다(k=1…n). 한 명은 중앙에, 두 명은 1/3·2/3에, 세 명은 1/4·2/4·3/4에 선다.

등장하거나 퇴장하면 현재 무대에 남은 순서로 위치를 다시 계산한다. 표정만 바뀌면 자리를 유지하고, 퇴장한 인물이 다시 등장하면 맨 뒤에 넣는다. 불러올 때는 저장된 등장 순서를 복원해 같은 위치를 계산한다. 대본에서 위치를 지정하는 문법은 연출에 필요해질 때 확장한다.

### 글자 출력과 진행 설정

| 설정 | 초기값 | 조절 범위 |
|---|---|---|
| 글자 출력 속도 | 초당 30자 | 초당 5~100자 |
| 즉시 출력 | 꺼짐 | 켜기·끄기 |
| 자동 진행 | 꺼짐 | 켜기·끄기 |
| 자동 진행 대기 시간 | 2초 | 0.5~5초 |
| 스킵 대상 | 읽은 대사만 | 읽은 대사만·전체 대사 |

표의 초기값은 설정값으로 관리한다. 출력 중 클릭하면 남은 글자를 즉시 표시하고 그 줄에 머문다. 다음 줄로 가려면 출력이 끝난 뒤 다시 클릭한다. 자동 진행 타이머는 마지막 글자가 표시된 시점부터 잰다. 나중에 음성 부품을 추가하면 대기 시간과 음성 재생이 모두 끝나야 진행한다. 선택지에서는 자동 진행과 스킵을 모두 중단하고 응답을 기다린다.

선택을 마치면 스킵은 꺼지고, 선택 전에 켜져 있던 자동 진행은 이어진다. 슬롯을 불러오거나 되감은 뒤에는 두 모드가 모두 꺼진다.

먼저 임시 UI로 기능과 통신 규약의 안정성을 확인한다. 이채운의 디자인이 확정되면 화면 부품을 교체한다.

## 세이브와 되감기

슬롯 경로는 `user://saves/<슬롯번호>.json`이다. 루트는 `save_version: 1`, `script_hash`(실행용 JSON 바이트의 SHA-256), `current`, `history`다. current는 입력 대기 또는 엔딩의 커서, 해당 줄·선택지·엔딩 ID, 선언된 전체 상태, 표시 상태, 백로그를 담는다. 표시 상태에는 인물별 표정과 등장 순서를 명시적으로 저장한다. 백로그 항목은 화자와 글 키, 표시 당시 치환값이다. history는 이전 대기점의 current 스냅샷을 오래된 순으로 최대 128개 보관한다. 백로그도 최근 128개로 제한한다.

진행 직전에 스냅샷을 넣고, 되감기는 마지막 스냅샷을 꺼내 그대로 그린다. 불러오기는 current와 history를 교체하며 현재 명령의 효과를 다시 적용하지 않는다. 임시 파일에 완전히 쓴 뒤 슬롯을 교체한다. 버전·해시 불일치, 잘린 JSON, 잘못된 커서·타입·범위는 원인과 슬롯을 알리고 현재 게임과 슬롯을 보존한다. 번역 문구만 바꾸면 실행용 JSON 해시는 같다.

읽음 기록은 모든 슬롯이 공유하는 `user://read.json`에 `{"version":1,"read":["객잔_인사"]}` 형식으로 저장한다. 플레이어가 대사를 확인하고 넘길 때 영구 글 키를 집합에 추가한 뒤 임시 파일로 써서 교체한다. 새 게임·슬롯 불러오기·되감기에서도 이 집합을 유지한다. 처음 실행해 파일이 없으면 빈 집합으로 시작하고, 손상된 파일은 오류를 표시하고 보존한다.

진행 설정은 슬롯과 독립된 게임 전체 값이다. 설정 화면에서 바꾼 값은 `version` 필드가 있는 `user://settings.json` 한 파일에 저장하고 복원한다. 저장할 때는 임시 파일에 다 쓴 뒤 교체한다.

## 분기 검사의 판정

헤드리스 Godot이 기본값과 시작 커서에서 너비 우선 탐색한다. 방문 키는 (커서, 선언 ID순 전체 상태값)이다. 읽음·표시 이력은 조건에서 참조할 수 없으므로 키에서 제외한다. 명령 하나씩 전이하고 선택이면 가능한 모든 항목을 큐에 넣는다. 자동 분기는 현재 상태에서 처음 참인 조건 또는 기본 항목의 간선 하나만 따라간다. (분기 위치, 항목 순번)별로 도달한 간선을 기록해, 탐색을 완주했는데 한 번도 선택되지 않은 조건·기본 항목을 미도달로 보고한다. 재방문 간선도 기록한다. 상태 오류·빈 선택·장면 끝 추락에는 최초 재현 경로(선택 키와 위치)를 출력한다. 탐색 완료 뒤 방문 집합과 선언된 장면·대사·엔딩을 대조하고, 엔딩에서 역방향으로 도달하지 못하는 방문 노드는 탈출 불가로 보고한다. 입력을 기다리지 않는 명령만으로 닫히는 순환도 실패다.

기본 한도는 고유 방문 노드 50,000개와 조사 간선 200,000개다. 먼저 걸린 한도, 방문·간선 수, 남은 큐 크기, 마지막 경로를 보고하고 CI를 실패시킨다. 남은 위치는 미확인으로 표시한다. 실행 오류, 탐색 미완료, 완주 후 미도달은 별도 진단으로 기록한다.

## 구현 작업 지시서 목록

표의 각 행이 반나절 이내를 목표로 하는 PR 하나다. 파일 약칭 T는 `tools/dialogue/`, G는 `game/dialogue/`, S는 `game/scenes/dialogue/`다. 각 행은 명시된 파일과 해당 검사 파일만 수정한다. P(x)는 `python -m unittest tools.dialogue.test_x`, H(x)는 `godot --headless --path game --script res://tests/dialogue/x.gd`이며 괄호의 이름을 x 자리에 넣는다. 검사 자료는 해당 검사 이름의 fixture 폴더에 둔다.

| 작업 ID | 목표와 완료 조건 | 수정 경로 | 검사 | 선행 |
|---|---|---|---|---|
| dialogue-schema | 정의·엄격 로딩. 중복·잘못된 타입·경로를 파일 위치와 함께 거절 | T/schema.py, T/loader.py | P(schema) | 없음 |
| dialogue-condition | 조건 파서. 우선순위 트리 일치, 잘못된 참조·타입·후행 토큰 실패 | T/condition.py | P(condition) | dialogue-schema |
| dialogue-compile | 명령·참조를 검사해 결정적인 JSON 생성. 키 중복·고아·누락 실패. 분기 항목 순서 보존, 잘못된 기본 항목과 목적지 거절 | T/compiler.py, T/keys.py | P(compile) | dialogue-condition |
| dialogue-step | 커서 진행·상태 변경·선택·엔딩. 조건 둘이 참이면 첫 목적지, 모두 거짓이면 기본 목적지로 입력 없이 이동. 범위 초과 거절 | G/runner.gd, G/condition.gd | H(step) | dialogue-compile |
| dialogue-search | 실제 전이로 완주·미도달·함정 순환·상한 초과 예제를 구별. 서로 다른 상태에서 탄 조건·기본 간선과 앞 조건에 가려진 간선을 구별 | G/search.gd | H(search) | dialogue-step |
| dialogue-build | 짧은 시험 대본을 변환·배치하고 PR에서 탐색. 손상 대본·누락 산출물로 빌드 실패 | game/대본/, T/build.py, G/locales.gd, .gitignore, game/export_presets.cfg, tools/check_game.py, .github/workflows/game-check.yml | P(build), python tools/check_game.py | dialogue-search |
| dialogue-view | 대사·선택·엔딩과 배경·인물·음악 이벤트를 씬에 연결. 시험 장면 두 경로의 엔딩 확인 | S/view.*, S/stage.*, game/project.godot | H(view), python tools/check_game.py | dialogue-build |
| dialogue-history | 백로그와 되감기. 선택 직전 복원 후 다른 경로 진입, 이력 한도 확인 | G/history.gd, S/view.*, S/backlog.* | H(history) | dialogue-view |
| dialogue-playback | ‘읽은 대사만’은 새 게임·재시작 후에도 전역 읽음 기록을 따르고 ‘전체 대사’는 미독 줄도 스킵한다. 선택에서는 두 모드가 멈춘다. 선택 뒤 스킵은 꺼지고 켜져 있던 자동 진행은 이어진다. 불러오기·되감기 뒤에는 둘 다 꺼진다. 수동 입력과 타이머가 겹쳐도 한 번만 진행 | G/playback.gd, S/view.* | H(playback) | dialogue-history |
| dialogue-settings | 진행 설정 화면에서 바꾼 값이 `user://settings.json` 저장·복원 후 일치하는지 확인한다. 손상된 설정 파일을 읽을 때 오류를 보고하고 원본을 보존하는지 검사한다 | G/settings.gd, S/settings.*, S/view.* | H(settings) | dialogue-playback |
| dialogue-slots | 슬롯 저장·복원과 버전 검사. 이전 슬롯 복원 후에도 다른 슬롯에서 읽은 줄을 스킵할 수 있는지, 재시작 후 되감기와 손상 슬롯 보존을 검사하고 전체 진행을 녹화 | G/slots.gd, S/slots.*, S/view.*, game/tests/, tools/check_game.py | H(slots), python tools/check_game.py | dialogue-settings |
| dialogue-locales | **발표(12-24) 뒤로 미룸.** CSV 생성·등록·한국어 대체. 다섯 언어 전환과 특수문자 왕복 확인 | T/locales.py, T/build.py, G/locales.gd, S/view.* | P(locales), H(locales) | dialogue-slots |
| dialogue-kit | **발표(12-24) 뒤로 미룸.** 문맥 묶음 추출과 번역 확정 시점의 한국어 SHA-256을 언어·키별 별도 파일에 기록. 원문만 바꾸면 낡음 검출 | T/kit.py, game/대본/번역기록/ | P(kit) | dialogue-locales |
| dialogue-lqa | **발표(12-24) 뒤로 미룸.** 용어·거부 문구·동일 원문·누락·치환 자리·지문 검사와 출시 실패 조건 연결 | T/lqa.py, T/build.py | P(lqa) | dialogue-kit |
| dialogue-format | 치환과 한글 조사 선택. 한국어 대사·선택지가 잘리지 않는지 화면 검사 추가(의사 번역·실제 번역 넘침 검사는 발표 뒤 dialogue-lqa와 함께) | G/format.gd, S/view.*, game/tests/ | H(format), python tools/check_game.py | dialogue-lqa |

`game/대본/`, `tools/dialogue/`, `game/tests/`, `game/scenes/dialogue/`, `game/project.godot`는 `code_story` 구역이다. 원고·번역·검사기·실행기 시험·대사 화면 씬까지 김시열이 검토한다. 경로별 구역은 `.github/review-zones.json`이 정본이다.

## 미정

- 다국어(영어·일본어·중국어·프랑스어)는 발표(2026-12-24) 뒤에 한다(2026-12-01 김시열 결정). 발표까지는 한국어만 내지만, 글 키 분리·`tr()` 사용·한국어 CSV 등록은 그대로 해서 나중에 언어 파일만 더하면 되게 한다. 미룬 작업: dialogue-locales, dialogue-kit, dialogue-lqa, dialogue-format의 번역 넘침 검사. 그때까지 미번역·낡은 번역·거부 문구 검사는 돌지 않는다.

- 상태 공간이 반복해서 상한을 넘으면 장 경계 이후 조건·범위 검사·상태 갱신 결과에 영향을 줄 수 있는 변수만 방문 키에 남기는 방식을 검토한다. 전체 상태 탐색과 판정이 같음을 확인할 때까지 기존 한도와 CI 실패 기준을 유지한다.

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
