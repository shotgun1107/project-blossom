전체 판정: 수정 요청

# 「자연·신·괴이」 형식 논리학 Phase 1 독립 재현 감사

| 심사 대상 | 판정 | 재심에 필요한 변경 |
|---|---|---|
| Track A | 수정 요청 | 세 용량 상한과 5-순환 반례는 재현했다. 서로소 기원 전제의 필요성, 색칠의 대체 범위, 지정 인터페이스의 양화사를 바로잡고 증거 로그를 고정한다. |
| Track B | 수정 요청 | 같은 전체 실제열을 갖는 두 모형과 개입·진단 반례는 재현했다. 미실현 입력에서 선택 함수가 갖는 자유도와 두 보조정리의 실질성 태그를 바로잡고 증거 로그를 고정한다. |
| Track C | 수정 요청 | 고전적 정책과 무공리 유한 탐색, 쌍별 교집합·비용·적응형 트리 반례는 재현했다. 세 등록 선언의 정규 감사를 복구하고 정책 전달과 공동 기록 증명의 강도를 구별하며 증거 로그를 고정한다. |

**판정 단위**　2026-12-05 공용 워크트리의 동일 소스 및 64개 `id@revision`을 심사했다. 51건은 `kernel_verified`, 11건은 `planned`, 1건은 `finite_search`, 1건은 `unverified`다. 예전 판본, 미채택 공리, 작가 결정도 아래 표에 남겼다. 1차 기준선 SHA-256은 `a2aca0b7b1488ce0b0e5a2cae47d83e3839550eb53eceecf3133381039f3e2c5`, 레지스트리는 `a585a18e1e1f2da6081ed3667e0bf61a76a646be01343c82cc5dfb71a222ee1b`이다. 보고서에서 별도 표시가 없는 파일 경로는 `research/nature-god-anomaly/formal-logic/` 기준이다.

## 독립 재현 기록

공용 워크트리 루트에서 지정된 Python 프로그램을 변경 없이 실행했다. 원본 Windows 드라이브를 WSL의 프로세스 전용 마운트 이름공간에 읽기 전용으로 연결했다. 작업 디렉터리는 `/mnt/c/MyProject/미연시 만들기/build/wt/nature-god-anomaly`다. 이 프로세스에서만 보이는 RAM 파일시스템에 `build/`, `tracks/`, `registry/`의 쓰기를 수용했다. 트랙은 기존 `.lake` 없이 동일 바이트의 제출 입력에서 시작했다. 제출 당시의 세 latest 로그를 먼저 복제해 대조군을 마련했다. 독립 실행은 Linux x86-64, Python 3.14.4, Lean 4.36.0 커밋 `611c117bfaf7b7ae1cfcf246ce6fba31e8f509e9`에서 수행했다. Windows 제출과 운영체제가 다르며 소스와 Lean 커밋은 같다. 공식 Linux 배포 파일의 SHA-256 `2b7ab1ed8b92d2e6abfaf41344823b510064dbc9c0260cac73eb496ab2dea6eb`을 릴리스 지문과 대조했다.

아래 명령의 경로 접두사 `F`는 `research/nature-god-anomaly/formal-logic`이다. 검사 순서 때문에 드러나는 결함을 보존하려고 clean 뒤에 병합을 다시 실행하지 않았다.

| 순서 | 루트에서 실행한 명령 | 종료값 | 확인한 결과 |
|---:|---|---:|---|
| 대조 | `python F/scripts/validate_registry.py` | 0 | 제출 당시 64건·원문 불변성·스키마·DAG·저장된 해시 통과. 원본 그래프도 64건에서 재생성한 바이트와 일치했다. |
| 1 | `python F/scripts/verify_lean.py --track all --clean` | 0 | A, B, C 각각 `lake build=0`, `lake env lean=0`. 정규 선언 209+143+68=420개. |
| 2 | `python F/scripts/validate_registry.py` | **1** | 이 순서에서 51건 모두 `log_sha256 mismatch`. A 19건, B 18건, C 14건. 동일 소스로 latest가 갱신되었다. |
| 3 | `python F/tracks/track-a/check_witnesses.py` | 0 | JSON 연구 10개, Lean 관계 셀·경계 1,250개. |
| 4 | `python F/tracks/track-b/check_witnesses.py` | 0 | JSON 증인 7개. 실제 토큰·예측·적용역·개입·이력·진단·경로표 검산. |
| 5 | `python F/tracks/track-c/verify_witnesses.py` | 0 | JSON 4개, 의사결정·비용·트리·프로필 및 두 유한 전수 탐색. |

| 트랙 | Lean 소스 지문 SHA-256 | 제출 로그 SHA-256 | 독립 clean 로그 SHA-256 |
|---|---|---|---|
| A | `93780723b65b7520bf3777ba18807ad16f59be84209a92d0c87e0748c949a51a` | `ffd818a95afd5e6a5b628305a76aeebdeac102004aa8b9baf76c8c58ba1a1145` | `e7e2c9912f5e00e13463a5d20d2973c24ce52c240afc717477705bee99b92c5a` |
| B | `5d996afb2a255ac575728e6d8b42629d41a6ad2141eeebfad714e7aa7d512943` | `1b927327b4326a2eb7e7c59a6f089b08f81a010ad4c14719819fc954780c1566` | `1557094d92d9af0de5e17f59be6a4a074fd786afa2930ec3bc812fbe351019a3` |
| C | `3954772b9fda542b5939f9d04d031147d289ffdecc6d7b680537397f941b61da` | `39df68063699595178ae429a867468e0a828028b8a8c65d01663ea066e16bdbd` | `abf068bae523755641e7b6974e039d91084de8f218c29a0bdb4b08a24a5c01b6` |

각 지문은 상대경로와 파일별 SHA-256을 정렬한 합성값으로, Lean 소스와 toolchain·Lake 설정·잠금 파일을 포함한다. 원본, clean 직후, **세 증인 검사 각각의 실행 전후**에 세 트랙 전체를 비교했다. 세 번 모두 지문 벡터가 같았다. 원본 latest 세 파일도 제출 해시를 유지했다. 독립 Linux 로그는 메모리에서 생성·검산했으며 여기에는 종료값·통계·지문을 보존한다.

### (a) 공리·토큰과 선언 누락

| 정규 대상 | 무공리 | propext만 | Quot.sound만 | propext + Quot.sound | choice만 | 세 공리 모두 | 금지 공리 / 금지 토큰 / 목록 내 누락 |
|---|---:|---:|---:|---:|---:|---:|---|
| A 209 | 77 | 68 | 0 | 64 | 0 | 0 | 0 / 0 / 0 |
| B 143 | 141 | 0 | 2 | 0 | 0 | 0 | 0 / 0 / 0 |
| C 68 | 64 | 0 | 0 | 0 | 1 | 3 | 0 / 0 / 0 |

세 Lake 구성에서 `warningAsError=true`를 확인했다. 주석·문자열 제거 후 전체 22개 라이브러리 소스를 추가 검색했고, 새 `axiom`·증명 없는 `constant`, `sorry/admit/sorryAx`, 네이티브 판정·컴파일러 신뢰 표식은 발견되지 않았다. 전이 공리 허용목록도 별도로 검사했다. A에는 최소 마스크·혼합기수·유한 판정의 표준 라이브러리 의존이 있다. B에서는 외연 몫의 등식을 만드는 `ext_implies_class_eq`와 그 등식을 쓰는 `passive_quotient_not_mechanism`만 `Quot.sound`를 사용한다.

C의 `thmPolicyReachableClassical`은 임의의 도달 기록별 존재 증인에서 함수를 고르므로 `Classical.choice`만 사용한다. 전체 기록의 도달성을 분기하는 `thmPolicyClassicalWithDefault`, 이를 호출하는 `thmPolicyClassical`과 `thmPolicyClassicalExact`에는 세 표준 공리가 전이된다. 이들은 임의의 정렬·술어에 대한 존재 판본이다. `THM-C-finite@1`은 완전한 순서 목록 W/A/Z와 K·Avail·Out·G의 판정기를 받아 `firstPassing`을 실행한다. `D`의 열거나 도달성 판정은 요구하지 않는다. `finiteReachablePolicy`는 실제 탐색값에서 증명으로 `Option.get`을 정당화한다. 이 경로의 공리는 0개다. 존재와 실행의 구별은 충실하다.

모든 트랙의 수기 공개 theorem/lemma는 정규 목록에 있다. 수기 공개 정의·구조체·귀납형까지 이름을 대조하면 A 209/209, B 143/143, C **68/97**이다. 등록 형식문에 직접 쓰인 C의 이름 셋도 빠졌다. 원본 Windows 커밋의 Lean에 전체 트랙을 함께 import하고 메모리의 `--stdin`으로 C의 나머지 29개 각각에 `#check @… / #print … / #print axioms …`를 추가 실행했다. **종료값 0, 29개 전부 무공리**였다. 이 추가 검사와 아래의 A–C 연결·반례 공격은 Linux 정규 clean 실행과 구별한다. 정규 로그의 `missing_declarations=[]`는 전달받은 목록 안에서만 정확하다.

병합기는 대표 선언과 부속 선언들의 공리 **합집합**을 저장한다. 복원 가능한 명단으로 계산한 합집합과 등록값은 일치한다. 대표 하나의 공리 목록과 다른 건은 A 8개, B 1개다. 예컨대 `THM-B-ext@1`의 점별 동치 선언은 무공리이고 묶음에는 몫의 공리가 들어간다. 이 차이를 금지 공리나 증명 실패로 세지 않았다. C의 누락 이름을 집계에서 조용히 건너뛰는 문제는 별도 수정 항목이다.

## (b), (d) 블라인드 17개 질문의 역번역과 전제 공격

아래 A1–C3은 1차 보고서의 항목 번호다. 표의 예는 도달·비공·동시 실현 여부까지 포함한다. 정렬의 비공성, 법칙의 합법성, 개입 가능성을 공통 공리로 추가하지 않았다.

| 기준선 | 실제 선언·증인과의 1:1 대조 |
|---|---|
| A1 공유 | `TrackA.share_self_iff`는 정확히 `∃o`를 요구한다. `Models.lean:14`의 사슬, 삼각형, 빈 기원 쌍 및 고정 κ에서의 라벨 사슬이 블라인드의 네 경계를 가른다. 빈 기원 쌍에서는 Eq와 Disj가 함께 참이다. |
| A2 네 층 | `layers_nonimplications`는 `∀a≠b ∃m`으로 12방향을 채운다. `faithful_recovers`에서는 한 probe가 지정 p마다 (시험, 값)을 고른 뒤 모든 x에서 소속과 판독을 연결한다. 보정된 표에서도 관측→지정 성질 이외의 11방향이 실패한다. 비공인 대조 모형이 있고 표본 밖 예측은 주장하지 않는다. |
| A3 부분영역·표본 | `restrict`는 D⊆E일 때 E→D인 전칭 제한. `restrict_converse_counterexample`은 첫 시험에서 같고 다음 시험에서 다르다. `sample_counterexample`의 공통값 1은 전체 집합 동일성을 주지 않는다. 역방향에서 같은 빈 응답 두 개에는 공통 표본이 없다. |
| A4 원시 출력 수 | `NaiveCapAt`은 부등식이 결론을 주는 가설이다. `count_context_counterexample` 등 네 선언은 가설의 **부정**을 증명한다. 세 단일 기원을 두 이진 좌표 또는 한 좌표의 세 비공 부분집합으로 분리한다. 표지 미실현과 한 대상 집중도 따로 확인했다. |
| A5 용량 | `representative_collision`에서 코드가 같으면 관측이 점별 일치하고 서로 다른 대표 인덱스에는 목표 관계가 성립해야 한다. 구성된 코드로 비둘기집 원리를 적용하므로 충돌 자체를 가정하지 않는다. 세 상한은 ∏mᵢ, ∏2^mᵢ, ∏(2^mᵢ−1). 비트표 또는 칸별 Decidable이 관계형 형식화의 입력이며, 비공형은 ∀i x ∃y를 더한다. `over_capacity_control`에 양의 초과 예가 있고 `SharpDet/Rel/Live`에 등호 예가 있다. k=0이면 1, mᵢ=0이면 전함수·비공형은 양의 대표 불가, 일반 관계형은 그 인수가 1이다. 필요성 문구는 A-1 참조. |
| A6 공동 궤적 | `joint_counterexample`은 `pairedTraces`를 실제로 사영해 주변 응답을 얻는다. 00/11과 01/10은 서로소이지만 주변은 같고 `joint_sequential_realization`이 첫 비트의 기억으로 두 번째 비트를 제약한다. |
| A7 시험 선택·오류 | `hitting_iff_recovers`의 Hits는 모든 이기원 쌍마다 S 안의 구별 시험이 있음이고, Recovers는 S에서 판독이 같은 대표의 기원 집합 일치다. `reached_lookup_unique`는 실현 기록의 관계형 조회값만 유일하게 한다. 유한 검색에는 출력 등식·기원 일치·S의 판정이 필요하다. 000/111의 반경 1 성공과 반경 2 공통 단어 110을 확인했다. 일반 길이·임의 공동 오차율로 확대하지 않는다. |
| A8 색칠 | `Edge`는 x≠z, 각 기원의 비공성, 서로소를 함께 요구한다. 정리는 판정 가능한 변과 주어진 색 배치를 받는다. Sol 표의 서로소 순환 0–2–4–1–3–0은 블라인드 표와 재번호화로 일치한다. 최대 클리크 2, 2색 불가·3색 가능. 자유 배당의 존재와 고정 계기의 상수 배당은 다르다. B=0이고 정점이 있으면 배치도 없으므로 실제 충돌 증거로 쓰지 않는다. |
| A9 라벨·인터페이스 | `MonoOriginOn`은 선택된 x의 존재와 공통 뿌리를, `HeteroOriginOn`은 두 선택 대상 각각의 비공성과 서로소를 요구한다. `competing_one_label`은 고정한 실제 라벨로 단일·이질·둘 다 거짓을 실현한다. `mono/hetero_with_interface`의 공통 표지 교집합 유무는 전단사 재명명으로 바뀌지 않는다. `interface_nonconstant`는 3대상→2상태 비상수 예다. 독립적으로 지정한 상태공간과의 차이는 A-2 참조. |
| B1 기록·건전·완전 | `RecordFit=FitPos∧FitNeg`, `SoundOn/CompleteOn`의 D는 양쪽에 같다. 적합한 {a,c}에서 b는 누락되고 c는 부당하게 추가된다. {a} 규칙도 같은 기록에 맞지만 c에서 다르다. 한 칸에서 (기록,예측,허용)=(1,0,0), (1,1,0), (0,0,1)로 각각 적합·건전·완전만 깨지는 1차 결과와 일치한다. 비공 적합·허용 기록과 양 종류 오류를 한꺼번에 요구하면 세 칸이 최소다. |
| B2 실제 발생·적용역 | `occurrenceCells`는 실제 토큰의 위치 사영, `Compatible`은 실제 칸에서 허용으로의 포함이다. 후보만 바꿔 양·음 모형을 얻는다. `ScopedAllows`는 적용→허용이고 실제 실패는 ∃q(발생∧적용∧배제)이다. 전체가 부분을 함축하고 실제로 위반하는 전제도 함께 실현 가능하다. 예를 들어 두 칸 u,v에서 전체 허용={u}, 실제={u,v}, 부분은 전역 적용·{u} 허용으로 두면 된다. ‘각 법칙에 어떤 칸’과 ‘한 칸에서 모든 법칙’은 `per_law_witnesses_need_not_share_event`가 분리한다. |
| B3 내포·외연 | `mutual_inclusion_iff_ext`는 고정 D의 점별 동치와 양방향 포함 사이의 정의 확인. 수동 모형에서 X=U이면 X 복사와 U 읽기의 지지는 같다. do(X=1), U=0에서는 (1,0) 허용이 갈린다. `lawClass`에서만 등식이 나오고 개입이 이미 비교 영역에 들어 있다면 그 칸의 외연은 갈릴 수 없다. |
| B4 전체 이력·분기 | `ActualHistory=Nat→State`, 원시량은 StateAt뿐이며 인접쌍은 파생된다. `actual,criterion,next`가 다른 필드다. 두 모형 모두 **전 시각** s이고 기준 true이며 실제를 허용하지만 한쪽만 s→t를 허용한다. `HistoryDepends`는 같은 족·전체 이력·기준에서 **모든 유한 Route**의 허용 일치를 말한다. 별도 생성 족에서 동일 법칙의 두 무한 실행도 구성한다. 결정적 대비 모형의 차이는 미방문 t에서 시작한다. 실제 출발점만 비교하는 더 좁은 언어로 옮기면 그 대비가 사라진다. B-1 참조. |
| B5 오류 소재 | `Diagnosis`의 참값·예측·계기와 공개 (계기값,예측값)는 다른 정렬의 입력이다. 정상 예측·반전 계기 대 예측 오류·정상 계기가 (1,0)을 공유한다. 공통 편향은 확대 기록도 같게 한다. 충실 채널, 알려진 기준 입력, 허용되지만 확보하지 않은 데이터가 분리된다. 두 실제 원인 이상이 섞인 진단은 일반 OPEN이다. |
| C1 정책 | `∀d∈Reach ∃a ∀w∈K(d)` 및 총함수 기본값의 필요성은 1차의 빈 행동형 반례와 일치한다. `Safe`의 Avail·결과 존재·전칭 성공을 따로 전개했다. split·wait·triple은 같은 기록에서 ∀w∃a, 쌍별 ∃a, 전체 ∃a를 분리한다. `findSafeAction`은 빈 K에서 some을 낼 수 있고 실현 검사형은 none이다. Avail만 거짓, Out={좋음}인 한 칸에서도 Avail을 빼면 거짓 성공을 얻는다. 비용 증인에서는 Avail과 Out이 같이 바뀌므로 이 독립 공격을 따로 적용했다. |
| C2 세분화·비용 | `thmRefine`은 새 도달→옛 도달 및 K 포함 양쪽을 사용한다. 하나씩 뺀 두 반례가 있다. 선택적 무료 검사와 강제 유료 검사는 비트 정보를 같게 주지만 후자에서 행동 직전 상태의 자원 비트가 꺼진다. 새 K는 비공이고 옛 K 포함이 깨져 정책이 사라진다. 상태 변경을 허용하는 일반 전달식의 실질성은 C-2 참조. |
| C3 예산과 적응 | `PairwiseSeparates`는 ∀이기원쌍∃시험, `Identifies`는 고정 트리가 모든 세계를 맞힘이다. 3세계의 결정적 출력 10/01/00은 깊이 1 불가·2 가능이고 동일 관측의 공통 행동은 깊이 0 가능이다. 4세계에서는 적응형 최솟값 2와 고정 시험 최솟값 3이다. 트리에는 숨은 세계를 읽는 정책 분기나 예산 재설정이 없다. 상태변화·비용·기억 손실을 합친 문제는 OPEN으로 남았다. |

### A의 관측을 C의 실제 기록으로 넘기는 경계

`TrackA.FourLayerModel.Obs : I → X → Y → Prop`와 C의 `ProfileObsToRecord.obs` 인자형이 맞는다. 두 라이브러리를 동시에 import해 A의 record 4개 생성자를 C의 reading 4개 생성자로 대응시켰다. `read y`의 적합성은 대표 `rep(w)`에 대한 A의 `profile` 판독과 정의적으로 동치였다. `ObsIndistOn D`는 D 안의 각 실제 값에 대해 이 호환성을 보존한다. 별도 `silent i w`의 값이나 공동 기록까지는 결정하지 않는다. C에서 미실시·유실은 점별 제약을 추가하지 않고 무응답은 명시한 silent에서만 참이다. `profileRecordsRealized`는 주어진 공동·점별 증인을 사영하는 정의 확인이다. 수학적 인터페이스에 직접 import 의존을 넣을 필요는 없다. 공동 궤적 입력의 독립성은 C-3에서 검사했다.

### (f) Track B 격리 사고의 확인 범위

`tracks/track-b/verification/checkpoint.md:9`에서 경로 검색 중 타 트랙 선언명이 노출됐다는 고지를 확인했다. `lean/TrackB.lean:1`부터의 import 7개는 모두 B의 모듈이고, 하위 모듈 6개의 명시적 import는 모두 `TrackB.Foundation`이다. 잠금 파일의 외부 패키지 목록은 비었다. B 라이브러리에 `TrackA.`·`TrackC.` 참조가 없고, B 제출 명제의 `uses`에도 A/C 명제가 없다. B의 두 시점 경로는 자체 `Region (S×S)`와 혼합 닫힘에서 유도한다. A의 궤적과 공유하는 이진 대각선 예만으로 복제를 식별할 수 없다. 증인 검사기는 B의 일곱 JSON을 자체 판독하며 B의 독립 빌드도 성공했다. **제출물에 드러난 기술적 타 트랙 의존과 비정상 차용 흔적은 발견하지 못했다.** 과거 노출된 이름이 연구자의 판단에 영향을 주었는지는 이 파일들로 판별할 수 없다.

## (b)–(e) 수정 요청과 재심 조건

각 항목은 **증명 본체**, **한국어 문장·성과 태그**, **증거 연결** 중 어디를 고쳐야 하는지 명시한다. E는 아래 명제표의 각 행과 결합해 읽는다. 각 행에 해당 트랙·ID·등록 파일 줄·실제 선언 위치를 적었다.

**E · 공통 / 검증 증거가 있는 53개 판본.** 대상 선언은 아래 명제표의 E 행 전체다. 예를 들어 `DEF-O-base@1 / TrackA.FourLayerModel`의 증거 주소는 `registry/propositions.json:67`이다. `scripts/merge_submissions.py:128`은 가변 latest 파일명을 영구 검증 주소로 저장하고, `scripts/verify_lean.py:335`는 실행 시각이 들어간 로그와 latest를 매번 쓴다. `scripts/validate_registry.py:174` 이하에서는 kernel_verified 행의 해당 파일 바이트를 해시 검사한다. **기대**는 같은 소스로 재빌드한 뒤에도 이전 판본의 검증 사실과 새 검증 결과를 동시에 추적할 수 있는 것이다. **실제**는 명령 1 후 명령 2가 51건에서 실패했다. 나머지 `OPEN-B-revise@2`, `OPEN-C-loop@2`도 같은 가변 파일을 참조하지만 상태 필터 때문에 이 실패 수에는 들어가지 않는다. **수정**은 원본 실행의 고정 파일명 또는 내용 주소와 해시를 결합하고 latest는 조회용으로 분리하는 것이다. 제출 해시와 바이트까지 같은 기존 파일은 `build/formal-logic/verify-logs/track-a-2026-12-05T212805_0900.json`, `track-b-2026-12-05T212811_0900.json`, `track-c-2026-12-05T212815_0900.json`이다(뒤 두 파일도 같은 디렉터리). 배포 시 고정 파일의 보존도 보장해야 한다. 재심에서는 **재병합 없이** 원 등록본 검증→clean→원 등록본 검증이 0→0→0인지, 새 실행의 지문·공리도 따로 대조 가능한지 확인한다.

**A-1 · Track A / `THM-A-cap@1`, `THM-A-color@1`.** `registry/propositions.json:955`, `:1240`, `registry/dependency-graph.md:31`, `tracks/track-a/lean/TrackA/Capacity.lean:152`의 `TrackA.cap_disjoint_origin`, `tracks/track-a/lean/TrackA/Color.lean:25`의 `TrackA.root_color_forces_collision`. **기대**는 충분조건의 적용 방향과 두 정리의 결론 구별이다. **실제** 한국어는 서로소 충돌을 얻으려면 쌍마다 서로소 기원이 ‘필요’하다고 읽히며 색칠 정리는 용량 정리 전체를 `supersedes`한다. 비공 기원 다섯 개의 5-순환은 전부 쌍별 서로소가 아니면서 모든 두 색 배치에 서로소 충돌이 있다. 역으로 `{a}, {a,b}`와 상수 출력에서는 용량 정리의 이기원 충돌이 있으나 서로소 변이 하나도 없다. 두 공격 중 첫째를 추가 Lean 예제로도 확인했다. **수정**은 전자의 쌍별 가정을 ‘이 비둘기집 증명에서 쓰는 충분조건’으로 한정하고, 색칠이 일반화하는 대상을 서로소 클리크 기준으로 한정하는 것이다. 기존 이기원 곱 상한·등호 구성 전체를 대체한다는 간선을 제거하거나 별도 판본으로 연결한다.

**A-2 · Track A / `HYP-A-interface@1`.** `registry/propositions.json:1479`, `:1481`, `tracks/track-a/lean/TrackA/Base.lean:82`의 `TrackA.BoundedInterface`, `tracks/track-a/lean/TrackA/Models.lean:205`의 `TrackA.interface_nonconstant`. **기대**는 처음부터 지정한 상태공간·측정 사상에 대한 가설과 모형마다 어떤 엄격 압축이 존재한다는 가설의 양화 순서를 고정하는 것이다. **실제** 한국어는 지정 Z 및 독립 측정 사상을 포괄하나 Lean은 `∃ b<n, ∃f, ∃read, ∀i x y, …`만 요구한다. 3대상에 프로필 2개면 이 식은 참이고 사전 지정한 1상태 장치로는 거짓이다. **수정**은 이 판본의 한국어와 정렬 칸에 유한 `Fin n` 및 세 존재 양화사를 명시하고, 지정 장치 독해는 별도 형식 또는 미검증 대안으로 남기는 것이다. 비자명 압축과 두 기원 모형의 양립 증인은 유지할 수 있다.

**B-1 · Track B / `THM-B-hist-factor@1`.** `registry/propositions.json:3071`, `tracks/track-b/report.md:44`, `tracks/track-b/lean/TrackB/History.lean:43`의 `TrackB.HistoryGenerated`와 같은 파일 48행의 `TrackB.history_factorization_iff`. **기대**는 미실현 입력을 비워 두는 선택자의 존재와 모든 허용 선택자의 값 제약을 구별하는 것이다. **실제** 53행의 존재 사영으로 만든 특정 함수는 빈 섬유에서 거짓이다. 43–45행의 결론 타입은 족에 속한 세계에서만 함수를 제한한다. `stayedWorld` 하나만 있는 비공 족에서 기준 true는 그대로 두고, 미실현 기준 false에는 모든 경로를 허용하는 함수도 인수분해 조건을 만족한다. 이를 Lean에서 독립 확인했다. **수정**은 ‘구성한 선택자는 미실현 입력에서 빈 외연을 준다’로 역번역하거나, 빈 확장이 필요하면 그 조건을 이름 있는 정의와 결론에 넣는 것이다. 원 수반↔인수분해 동치는 성립한다.

**B-2 · Track B / `THM-B-calibration@1`.** `registry/propositions.json:3443`, `tracks/track-b/lean/TrackB/Revision.lean:38`의 `TrackB.faithful_reference_separates`, 44행의 `TrackB.calibrated_input_separates`. **기대**는 독립 보정이 성립하는지 판별하는 방법과, 이미 참값을 읽는다고 가정한 필드의 귀결을 구분하는 것이다. **실제** 주 선언은 서로 다른 두 참값을 각각 정확히 복사한다는 가정에서 확장쌍의 두 번째 성분을 사영한다. 두 후보에서 충실하다는 전제는 공동 실현 가능하나 관측만으로 충실성을 회복하는 실질 정리는 아니다. **수정**은 이 일반 함축을 `auxiliary_lemma`로, 알려진 입력과 공통 편향의 직접 대조를 별도 증인으로 집계하는 것이다. 비식별 사례의 지위는 달라지지 않는다.

**B-3 · Track B / `THM-B-repair@1`.** `registry/propositions.json:3603`, `tracks/track-b/report.md:61`, `tracks/track-b/lean/TrackB/Revision.lean:91`의 `TrackB.validated_repair_preserves_outside`. **기대**는 과거 자료가 수정의 전이를 보장하는지와 이미 검증된 두 부분영역의 결과를 연결하는 일을 나누는 것이다. **실제** `validates`가 안쪽 결론을 주고, 밖에서는 `preserves`와 `oldCorrect`의 두 등식을 잇는다. 두 칸에 안·밖을 각 하나 두고 종전값을 밖에서만 맞게 하면 세 전제가 동시에 실현된다. **수정**은 분할 결합을 `auxiliary_lemma`로 집계하는 것이다. 훈련에서는 같고 복제에서는 다른 실질 대조는 `CE-B-retrofit@1`에 이미 있다.

**C-1 · Track C / `CE-C-goal@1` 및 정규 선언 목록.** `registry/propositions.json:4564`, `tracks/track-c/propositions-submission.json:854`, `tracks/track-c/declarations.json:51`, `tracks/track-c/lean/TrackC/CostGoals.lean:79`–81의 `TrackC.safeScene`, `TrackC.dispelScene`, `TrackC.winScene`, 85행의 `TrackC.ceGoalChange`를 대조했다. **기대**는 형식문에 명시한 모든 이름에 대해 정규 실행의 check·print·공리 기록이 존재하는 것이다. **실제** 대표 정리만 목록에 있고 목적 술어 셋이 빠졌다. `scripts/merge_submissions.py:155`는 빠진 이름을 오류 없이 건너뛴다. 세 술어의 의미와 정리는 맞고 추가 독립 검사에서 셋 모두 무공리였다. **수정**은 세 이름을 포함하고 수기 공개 선언 97개에 대한 목록 범위를 명시하는 것이다. 병합 전 형식문·부속 선언 이름과 감사 로그의 차집합이 비지 않으면 실패시킨다. 대표 선언과 묶음을 따로 표시하면 공리 합집합의 출처도 재현할 수 있다.

**C-2 · Track C / `THM-C-transport@1`.** `registry/propositions.json:4303`, `tracks/track-c/report.md:36`, `tracks/track-c/lean/TrackC/Foundations.lean:90`의 `TrackC.thmPolicyTransport`. **기대**는 정책 보존을 독립적으로 시험할 원시 조건 또는 보조정리라는 표시다. **실제** `safe/reachable/cover`를 고정하면 96행의 `preserve`와 98행의 **새 정책 보장**은 동치다. 정방향은 제출 정리이고, 역방향은 새 `SafePolicy`를 e,v에 적용하기만 하면 된다. 이 역방향까지 Lean에서 검사했다. 동일 상태와 무료 검사에서 전제는 동시에 실현된다. **수정**은 이 정책별 합성 정리를 `auxiliary_lemma`로 바꾸거나, 실행 가능성의 전달, 새 결과 존재, 결과 대응과 목표 보존처럼 새 Safe를 미리 요구하지 않는 조건에서 `preserve`를 도출하고 실현 사례를 내는 것이다.

**C-3 · Track C / `CE-C-profile-joint@1`.** `registry/propositions.json:4791`, `tracks/track-c/lean/TrackC/Profile.lean:38`의 `TrackC.pairedProfile` 및 55행의 `TrackC.ceProfileMarginals`, `tracks/track-c/witnesses/observation-profile.json:4`, `tracks/track-c/verify_witnesses.py:151`. **기대**는 어느 기록값이 어느 공동 궤적에 속하는지 판독해 후보가 남는 과정을 검사하는 것이다. **실제** JSON 검산은 전체 궤적에서 주변과 기록 소속을 계산해 바른 결과를 낸다. Lean에서는 `obs=True`, `joint d w := d=w`로 정하고, 결론 `K d w ↔ d=w`를 그 필드에서 얻는다. 두 기록의 외연은 원 표와 정확히 일치한다. 그러나 `transcript d`만 반대 기록으로 교체하면 실제 비트의 의미는 뒤집히는데도 같은 `K` 판정이 유지된다. 이 변형도 커널에서 확인했다. **수정**은 두 비트의 동일·반대 관계로부터 `joint`를 판독하거나 두 표현의 동치를 증명하고, 전사값 교환 대조를 넣는 것이다. 또는 현재 Lean 증거를 ‘지정 호환표의 귀결’로 한정하고 실제 궤적 사영의 근거는 JSON과 A의 궤적 정리로 구분해 등록한다.

## 신규 명제와 태그의 집계

신규 항목은 아래 표에 각각 한 행으로 포함했다. A의 신규 5건은 표지 병합의 보조정리 한 건, 부모/조상 및 선택 표지의 반례 두 건, 정적 최소 시험과 오류 반경 한계 두 건이다. B의 신규 8건은 세 칸 하한, 이력 인수분해, 경로 반례와 혼합 닫힘, 오류 진단, 보정, 소급 수정과 전이 보존이다. B의 개정 1건은 일반 진단을 미결로 유지했다. C의 신규 9건은 유한 정책, 기본값 반례, 정책 전달, 예산, 적응, 목표, 목표 약화, 프로필 인터페이스 및 공동 기록이다. C의 개정 7건에는 작가 판단인 DES와 파일럿 OPEN이 포함된다.

A의 정의 전개와 보조정리, B의 양방향 포함, C의 안전성 정의·정적 세분화·목표 약화는 실질적 발견 집계에서 분리돼 있다. 구체적 반례와 조건부 정리가 한 등록 행에 함께 들어가기도 한다. 예컨대 `HYP-A-naive-cap`의 대표 선언은 가설을 표현하고 반박은 별도 네 선언이 하며, `HYP-B-hist`의 양쪽 결론에는 서로 다른 모형족이 필요하다. 전제 삭제로 얻은 실패는 그 증명에 사용한 목록에 대한 결과다. 관측 언어나 보정 표본을 넓히거나, 실제 이력에서 무엇을 원시로 인정하는지를 바꾸면 새 해석으로 다시 검사해야 한다.

## 명제별 감사 판정표

64행은 병합 레지스트리 순서다. **E**는 증거 주소 수정 요청이며, 해당 행의 등록 줄은 정확한 `log_path` 위치다. 고정 선언의 수학적 내용이 재현됐는지는 마지막 열에 적었다. 별도 내용 수정은 A-1 등으로 표시한다. E가 없는 행의 등록 줄은 해당 판본의 ID다. 미채택·구판·작가 결정에는 구현 통과를 부여하지 않았다. 경로를 줄이기 위해 `A/파일`, `B/파일`, `C/파일`은 각각 `tracks/track-a/lean/TrackA/파일`, `tracks/track-b/lean/TrackB/파일`, `tracks/track-c/lean/TrackC/파일`을 뜻한다. `등록 줄`의 파일은 모두 `registry/propositions.json`이다.

| 트랙 · 명제 판본 | 심사 판정 | 등록 줄 | Lean 대표 선언 · 위치 | 역번역·독립 공격 결과 |
|---|---|---:|---|---|
| A · `DEF-O-base@1` | 수정 요청 (E) | 67 | `TrackA.FourLayerModel` · `A/Base.lean:6` | 7개 정렬·4개 관계만 주어진다. 기원 단일성·결정성 필드 없음. |
| A · `DEF-O-profile@1` | 수정 요청 (E) | 143 | `TrackA.ObsIndistOn` · `A/Base.lean:29` | D의 모든 i와 모든 y에 대해 ↔. D=∅의 전칭과 네 기록 태그를 구별. |
| B · `DEF-L-event@1` | 수정 요청 (E) | 226 | `TrackB.occurrenceCells` · `B/Foundation.lean:14` | 발생 칸은 ∃ 실제 토큰의 위치. 발현·명명과 독립이며 빈 X에서도 토큰이 있다. |
| B · `DEF-L-law@1` | 수정 요청 (E) | 312 | `TrackB.Prescribes` · `B/Foundation.lean:32` | 법칙·규칙의 구문 래퍼가 다르고 처방은 적용∧요구 행동. 결과 효력은 별도. |
| C · `DEF-C-action@1` | 판별 불가 | 323 | — | @2가 실현 조건을 명시했다. 원안에는 커널 판정을 붙이지 않는다. |
| B · `DEF-L-fit@1` | 수정 요청 (E) | 442 | `TrackB.RecordFit` · `B/Foundation.lean:50` | 양성 포함과 음성 배제의 연언. 건전·완전은 같은 비교 영역에서 반대 방향의 포함. |
| A · `AX-O-serial@1` | 판별 불가 | 453 | — | 비공 응답은 A5의 지역 전제. 전역 공리 채택 권한은 작가에게 있다. |
| C/D · `AX-D-reset@1` | 판별 불가 | 497 | — | 외생·전이 보존은 후속 회귀 전제 후보. C의 정적 예산 트리가 입증하지 않는다. |
| A · `HYP-A-naive-cap@1` | 수정 요청 (E) | 611 | `TrackA.NaiveCapAt` · `A/Models.lean:122` | 가설을 정의한 선언과 그 부정 증인을 구별. 3>2여도 00/01/10으로 전부 분리. |
| A · `CE-A-chain@1` | 수정 요청 (E) | 689 | `TrackA.chain_counterexample` · `A/Models.lean:14` | 사슬·삼각형·빈 쌍·고정 라벨이 각각 독립된 논점을 실현. |
| A · `CE-A-layers@1` | 수정 요청 (E) | 774 | `TrackA.layers_nonimplications` · `A/Models.lean:53` | 다른 두 층을 주면 층별 반례를 반환. 보정 행렬까지 검사. |
| A · `THM-A-restrict@1` | 수정 요청 (E) | 854 | `TrackA.restrict` · `A/Base.lean:56` | 큰 D′에서 작은 D로 제한. 역방향과 공통 표본의 약함은 별도 유한 증인. |
| A · `CE-A-count@1` | 수정 요청 (E) | 936 | `TrackA.count_context_counterexample` · `A/Models.lean:125` | 2좌표·관계형 1좌표·미실현·집중 네 반례에서 가설 전제가 참. |
| A · `THM-A-cap@1` | 수정 요청 (E, A-1) | 1031 | `TrackA.representative_collision` · `A/Capacity.lean:14` | 실현 대표 n>B의 충돌과 등호의 자유 모형은 타당. 서로소 전제를 전역 필요조건으로 읽으면 5-순환이 반박. |
| A · `CE-A-joint@1` | 수정 요청 (E) | 1110 | `TrackA.joint_counterexample` · `A/Models.lean:148` | 주변 집합은 실제 궤적의 사영. 유지/반전의 두 궤적에는 공통 기록 없음. |
| A · `THM-A-sep@1` | 수정 요청 (E) | 1195 | `TrackA.hitting_iff_recovers` · `A/Separation.lean:18` | 선택 시험의 교차 조건과 도달 프로필 안 기원 유일성. 3비트 보정 예로 한정. |
| A · `THM-A-color@1` | 수정 요청 (E, A-1) | 1288 | `TrackA.root_color_forces_collision` · `A/Color.lean:25` | 2색 부재·3색 배치와 고정 장치 반례 성립. cap의 이기원 부분·예리함을 전부 대체하지 못함. |
| A · `HYP-A-mono@1` | 수정 요청 (E) | 1374 | `TrackA.MonoOriginOn` · `A/Base.lean:69` | selected 비공∧한 공통 표지. 단일 뿌리와 삼각형 대조. |
| A · `HYP-A-hetero@1` | 수정 요청 (E) | 1460 | `TrackA.HeteroOriginOn` · `A/Base.lean:72` | 두 선택된 서로소 비공 기원. 단일 뿌리와 배타적이고 삼각형에서 둘 다 거짓. |
| A · `HYP-A-interface@1` | 수정 요청 (E, A-2) | 1541 | `TrackA.BoundedInterface` · `A/Base.lean:82` | 엄격 압축 존재와 지정 장치를 가르는 3대상·2프로필 대조. 단일·복수 기원 결합 자체는 성립. |
| B · `CE-B-fit@1` | 수정 요청 (E) | 1630 | `TrackB.record_fit_neither_sound_nor_complete` · `B/Fit.lean:28` | 비공 기록 적합과 두 예측 오류를 동시에 실현. 동일 기록의 규칙 둘은 미조회 c에서 다름. |
| B · `HYP-L-fit@1` | 수정 요청 (E) | 1717 | `TrackB.compatibility_and_violation_same_base` · `B/Fit.lean:88` | 같은 발생·기록을 유지하고 허용만 바꾸어 양립/비양립 양쪽을 실현. |
| B · `CE-B-scope@1` | 수정 요청 (E) | 1808 | `TrackB.entailed_violation_rejects_total` · `B/Scope.lean:22` | 위반은 ∃실제·적용·배제. 모든 법칙별 위반과 한 사건의 전부 위반을 구별. |
| B · `THM-B-ext@1` | 수정 요청 (E) | 1900 | `TrackB.mutual_inclusion_iff_ext` · `B/Extension.lean:5` | 같은 D의 양방향 포함 ↔ 점별 동치. 몫의 등식에서만 표준 몫 공리 사용. |
| B · `CE-B-int@1` | 수정 요청 (E) | 1990 | `TrackB.passive_quotient_not_mechanism` · `B/Extension.lean:69` | 같은 허용에 다른 구문. 수동 몫 동치가 개입 기제 동일성으로 내려가지 않는다. |
| B · `HYP-B-hist@1` | 수정 요청 (E) | 2082 | `TrackB.history_dependence_with_branching` · `B/History.lean:113` | 모형족 수준 HYP. selectedFamily에서는 참, 모든 실제 실현 모형을 모으면 거짓. |
| B · `CE-B-branch@1` | 수정 요청 (E) | 2178 | `TrackB.same_actual_history_different_unrealized_path` · `B/History.lean:72` | 전체 실제 s열과 같은 기준에서 s→t만 다름. 별도 선택 족은 두 무한 실행을 허용. |
| B · `OPEN-B-revise@1` | 판별 불가 | 2189 | — | 미해결 구판. 공통 편향과 비식별의 방향은 @2가 명확히 한다. |
| C · `THM-C-policy@1` | 판별 불가 | 2235 | — | 총함수 기본값 부재의 경계는 @2와 CE-C-total-default에서 처리. |
| C · `CE-C-policy@1` | 판별 불가 | 2284 | — | split·wait·triple은 @2의 독립 증거로 평가. |
| C · `THM-C-refine@1` | 판별 불가 | 2329 | — | 원안은 @2의 도달 사영 및 포함 판정으로 구체화. |
| C · `CE-C-cost@1` | 판별 불가 | 2377 | — | 강제 비용과 선택적 무비용을 @2에서 평가. |
| C · `OPEN-C-loop@1` | 판별 불가 | 2424 | — | @2가 고정 예산 파일럿과 미해결 확장을 구분. |
| C · `DES-C-scene@1` | 판별 불가 | 2474 | — | 구판의 장면 선택은 작가 판단, @2로 이력 보존. |
| A · `THM-A-coarsen@1` | 수정 요청 (E) | 2585 | `TrackA.share_coarsens` · `A/Base.lean:98` | 공유 표지 o의 상 f(o)가 증인. 비단사 병합에서 공유의 역과 서로소의 순방향이 실패. |
| A · `CE-A-resolution@1` | 수정 요청 (E) | 2654 | `TrackA.origin_resolution_counterexample` · `A/Models.lean:183` | 부모 2·3은 다르고 공통 조부 4가 있다. 표지 병합은 별개 사상. 단순 치환 아님. |
| A · `CE-A-picked-roots@1` | 수정 요청 (E) | 2723 | `TrackA.distinct_root_choices_same_set` · `A/Capacity.lean:258` | 두 집합 모두 {0,1}에서 서로 다른 표지를 뽑아도 같다. 일부만 겹치는 충돌과도 구별. |
| A · `THM-A-min-tests@1` | 수정 요청 (E) | 2802 | `TrackA.minimum_tests_optimal` · `A/Separation.lean:133` | 모든 판별 가능한 S의 마스크가 열거된다. 8개 중 유효한 2개에서 최소 2시험, 모든 시험이 실패할 때만 none. |
| A · `THM-A-majority-radius@1` | 수정 요청 (E) | 2875 | `TrackA.majority_radius_two_impossible` · `A/Separation.lean:104` | 110은 000에서 거리 2, 111에서 1. 모든 복호 함수의 반경 2 보장이 실패. 반경 1은 성공. |
| B · `OPEN-B-revise@2` | 수정 요청 (E) | 2972 | `TrackB.admissible_discrimination_data_missing` · `B/Revision.lean:79` | 파일럿의 충실 보정과 공통 편향 대조는 재현. 보편 수정 알고리즘은 미결. |
| B · `THM-B-fit-cell-bound@1` | 수정 요청 (E) | 3052 | `TrackB.fit_failure_cells_distinct` · `B/Fit.lean:67` | 양성이고 허용된 a, 미예측·허용 b, 불허 c가 서로 다름. c∈Pred는 건전성 실패에만 필요. |
| B · `THM-B-hist-factor@1` | 수정 요청 (E, B-1) | 3127 | `TrackB.history_factorization_iff` · `B/History.lean:48` | 족에서 일정함 ↔ 선택자 존재. 미실현 입력의 빈값은 구성한 선택자의 성질. |
| B · `CE-B-path@1` | 수정 요청 (E) | 3203 | `TrackB.equal_point_support_different_paths` · `B/Path.lean:30` | 두 Bool 시점의 유지·반전은 각 사영이 같으나 서로 다른 경로를 허용. |
| B · `THM-B-path-product@1` | 수정 요청 (E) | 3279 | `TrackB.marginals_recover_exactly_when_mix_closed` · `B/Path.lean:18` | 교차 연결 닫힘이면 각 주변의 증인 둘로 혼합 경로 구성. 2상태 관계 16개 중 곱 복원 10개. |
| B · `CE-B-diagnosis@1` | 수정 요청 (E) | 3354 | `TrackB.same_record_opposite_faults` · `B/Revision.lean:22` | 동일 공개 (1,0), 오류 위치는 반대. 허용 시험 부재와 미수집을 분리. |
| B · `THM-B-calibration@1` | 수정 요청 (E, B-2) | 3435 | `TrackB.faithful_reference_separates` · `B/Revision.lean:38` | 충실한 보조값이 다르면 확장쌍이 다르다는 사영. 알려진 동일 입력의 구체 대조는 별도 증인. |
| B · `CE-B-retrofit@1` | 수정 요청 (E) | 3514 | `TrackB.same_retrofit_different_transfer` · `B/Revision.lean:118` | 훈련 두 칸의 동일 예측과 복제 한 칸의 불일치. 복제 진실을 달리해 두 규칙 각각과 양립 가능. |
| B · `THM-B-repair@1` | 수정 요청 (E, B-3) | 3595 | `TrackB.validated_repair_preserves_outside` · `B/Revision.lean:91` | 영역 내부 정답 가정과 밖에서의 두 등식을 결합. 관측에서 수정 규칙 도출까지는 증명하지 않음. |
| C · `DEF-C-action@2` | 수정 요청 (E) | 3681 | `TrackC.Decision.Safe` · `C/Foundations.lean:16` | Safe의 세 항과 Records.Realized를 다른 술어로 유지. 실현 없는 일반 정책식도 별도 해석. |
| C · `THM-C-policy@2` | 수정 요청 (E) | 3777 | `TrackC.thmPolicyClassicalExact` · `C/Foundations.lean:66` | LocalSafe∧Nonempty(D→A)가 정확한 총함수 조건. choice는 임의 술어의 고전 존재 판본에 국한. |
| C · `THM-C-finite@1` | 수정 요청 (E) | 3861 | `TrackC.thmPolicyFiniteReachable` · `C/Finite.lean:158` | 완전한 W/A/Z 목록과 네 판정기. 순서상 최초 안전 행동, 도달 부분형, 빈 K 거부 함수 구별. |
| C · `CE-C-total-default@1` | 수정 요청 (E) | 3937 | `TrackC.ceTotalWithoutDefault` · `C/Foundations.lean:71` | D=Unit, A=Empty, Reach=False. 실현·지역 전칭 참이어도 총 정책 부재. |
| C · `CE-C-policy@2` | 수정 요청 (E) | 4026 | `TrackC.ceWorldwiseSplit` · `C/Models.lean:32` | split·wait 동형 입력에서 행동표만 바꿈. 세 세계의 쌍별 교집합과 전체 교집합 분리. |
| C · `THM-C-refine@2` | 수정 요청 (E) | 4120 | `TrackC.thmRefine` · `C/Foundations.lean:81` | 도달성·K 포함 하에서 기존 정책과 사영의 합성. 두 전제의 개별 생략 반례 있음. |
| C · `CE-C-cost@2` | 수정 요청 (E) | 4209 | `TrackC.ceMandatoryCost` · `C/CostGoals.lean:54` | 두 비트 기원, 무료 또는 자원 소진. 유료 뒤 각 K 비공이고 식별 성공이나 봉쇄 불가. |
| C · `THM-C-transport@1` | 수정 요청 (E, C-2) | 4295 | `TrackC.thmPolicyTransport` · `C/Foundations.lean:90` | 정책별 전달 가정은 다른 전제 아래 새 정책 안전과 동치. 합성 정리는 정확. |
| C · `OPEN-C-loop@2` | 수정 요청 (E) | 4387 | `TrackC.ceBudgetOne` · `C/Loop.lean:74` | 유한 파일럿은 검산. 비용·기억 손실·세계 전이의 결합은 미결. |
| C · `CE-C-budget@1` | 수정 요청 (E) | 4465 | `TrackC.ceBudgetOne` · `C/Loop.lean:74` | 두 이진 시험·세 기원. 모든 쌍의 시험 존재, 깊이 1 부재, 깊이 2 트리 및 공통 행동 잎. |
| C · `CE-C-adaptive@1` | 수정 요청 (E) | 4543 | `TrackC.ceAdaptiveBeatsTwoFixed` · `C/Loop.lean:104` | 네 기원에서 깊이 2 적응 트리 존재. 모든 고정 시험쌍은 실패, 3개는 성공. |
| C · `CE-C-goal@1` | 수정 요청 (E, C-1) | 4616 | `TrackC.ceGoalChange` · `C/CostGoals.lean:85` | 안전·파훼·승리의 네 대비는 맞다. 형식문에 기재된 목표 술어 셋의 정규 로그 누락. |
| C · `THM-C-goal-monotone@1` | 수정 요청 (E) | 4693 | `TrackC.thmGoalMonotone` · `C/Foundations.lean:104` | 성공 목표 G⊆G′이면 같은 행동·기록의 보장이 유지. 역은 장면 모형이 반박. |
| C · `DEF-C-profile-record@1` | 수정 요청 (E) | 4772 | `TrackC.ProfileObsToRecord.toRecords` · `C/Profile.lean:30` | A Obs의 형과 C 값 판독 대응을 별도 동시 import로 확인. silent·joint·reach는 추가 입력. |
| C · `CE-C-profile-joint@1` | 수정 요청 (E, C-3) | 4845 | `TrackC.ceProfileMarginals` · `C/Profile.lean:55` | 표의 점별·공동 차이는 실재. Lean의 d=w 조회는 전사값 교환에 민감하지 않다. |
| C · `DES-C-scene@2` | 판별 불가 | 4856 | — | 가상 장면의 목표 선택은 작가 결정. 연결된 예제의 커널 성공이 서사 승인으로 옮겨가지 않음. |

## 재심의 종료 조건

고정 증거 주소를 가진 동일 등록본이 재빌드 전후 모두 검증을 통과하고, 명시한 모든 Lean 선언이 정규 감사 출력과 대응해야 한다. 그 뒤 위 표에서 E를 해소하고 A-1부터 C-3까지는 수정된 한국어·성과 태그·구체 선언을 다시 대조한다. 현재 1차 기준선과 제출 사이에서 핵심 병목·이력·정책 정리에 대한 수학적 반례는 발견되지 않았다. 수정 요청은 실제로 재현되지 않는 증거 연결, 그리고 위에서 특정한 더 강한 독해·실질성 주장에 한정한다.
