전체 판정: 수정 요청

# Phase 1 독립 재심

**9건 중 트랙별 수정 8건은 해소됐다. 공통 항목 E에는 아카이브 덮어쓰기 1건이 남았다.** 제출 상태에서 재병합 없이 요구한 `validate → clean → validate`는 `0 → 0 → 0`이었다. 소스가 같은 두 실행의 시작 시각이 같은 초일 때 기존 증거 바이트가 보존되는지 별도로 시험하자, 보관 함수가 같은 경로를 다시 썼고 앞선 등록본의 B 참조 19건이 실패했다. 이 실패는 격리된 대조 실행에서 발생했다. 제출된 실제 아카이브 세 개는 해시가 보존됐다.

| 대상 | 판정 | 판정 범위 |
|---|---|---|
| Track A | 해당 판본 통과 | 210개 선언. 용량 정리의 충분조건, 색칠 결과의 적용 범위, 장치의 존재 양화, 신규 대조 정리가 일치한다. |
| Track B | 해당 판본 통과 | 143개 선언. 선택자의 미실현 입력 자유도와 두 보조정리의 한국어·분류가 일치한다. |
| Track C | 해당 판본 통과 | 109개 선언. 수기 공개 선언 전수 감사, 원시 조건에 의한 정책 전달, 전사값에 반응하는 공동 호환성을 확인했다. |
| 공통 증거 보관 | 수정 요청 | 현재 54개 검증 기록은 정확한 파일을 가리킨다. 동일 이름의 다음 보관이 이미 등록된 파일을 교체할 수 있다. |

## 재현 실행 및 소스 지문

기준선은 `audit/phase1-verification-report.md`(SHA-256 `0d6f25223232723001b71862a5b578d3da717af1027091e4506a54d8656f0296`)이다. 재심한 `registry/propositions.json`의 SHA-256은 `0df8877caab67530f3980636c419bbb55b610f6becc28df49d8bd5ec520c15d9`이다. 총 67개 판본 중 `kernel_verified` 52건, `finite_search` 1건, `unverified` 3건, `planned` 11건이다. 검증 기록이 있는 54건에는 OPEN의 파일럿 증거 2건이 포함된다. 원본 의존 그래프는 67건에서 재생성한 바이트와 일치했다.

공용 루트를 WSL의 프로세스 전용 마운트 이름공간에서 읽기 전용으로 열고, 같은 경로의 `build/`, `tracks/`, `registry/` 쓰기를 RAM에 격리했다. 기존 `.lake`를 제외하고 소스·설정·잠금파일을 복제했다. 일반 재현에서는 제출 아카이브를 읽기 전용으로 유지했다. 아래 여섯 명령 사이에 레지스트리 병합이나 증거 재바인딩은 없었다. 실행 환경은 Python 3.14.4, Linux x86-64, Lean 4.36.0 커밋 `611c117bfaf7b7ae1cfcf246ce6fba31e8f509e9`, Lake 5.0.0-src+611c117이다. Windows 제출 로그와 같은 Lean 커밋이다. 이후의 입력 변형 실험은 별도 실행에서 수행했다.

아래 명령에서 `F`는 저장소 루트 기준 `research/nature-god-anomaly/formal-logic`을 뜻한다. 이하 파일·행 표기도 별도 표시가 없으면 이 디렉터리 기준이다.

| 순서 | 루트에서 실행한 명령 | 종료값 | 관측 결과 |
|---:|---|---:|---|
| 1 | `python F/scripts/validate_registry.py` | 0 | 등록본 67건, 원문 불변성·스키마·DAG·기록 해시 검사 성공 |
| 2 | `python F/scripts/verify_lean.py --track all --clean` | 0 | A·B·C 모두 빌드 0, 선언 감사 0 |
| 3 | `python F/scripts/validate_registry.py` | 0 | 1번과 동일한 등록본 67건으로 성공 |
| 4 | `python F/tracks/track-a/check_witnesses.py` | 0 | 연구 증인 10개, Lean 관계 셀·경계 1,250개 |
| 5 | `python F/tracks/track-b/check_witnesses.py` | 0 | 증인 JSON 7개 |
| 6 | `python F/tracks/track-c/verify_witnesses.py` | 0 | 결정·검사 비용·트리·프로필과 두 유한 열거. 확인증 결과 전달 및 둘째 비트 반전 대조 포함 |

| 트랙 | 제출 및 독립 재현의 동일 소스 SHA-256 | 고정 아카이브 SHA-256 | 독립 clean 로그 SHA-256 |
|---|---|---|---|
| A | `913f54dd1cb980748c2ccc67a091cde37277468af14e1cc18ae98d310b9ebf2c` | `6afe8650b3fcbc5f9d20bf7206a9aaebbce331f97f155160668399dc8b11b10c` | `fe65fb865e7a86c05a7e457c935c27509a1524553aeff08e9e8847c62bbda727` |
| B | `5d996afb2a255ac575728e6d8b42629d41a6ad2141eeebfad714e7aa7d512943` | `afe5c61c3be28a876ec251b2c89dbcfe2fcce211211411250a17ddae550be914` | `14ea2d812ec52a6279c92149e52efb776be5414b3e6f7854a5531e017d4ea8f2` |
| C | `5b85259b6e0a8670fb5b456db5ea381db1643c1c335d7ca71fdbc4a69556b32e` | `6d91d6ae60bdbb2e58404783f9c0ef70ea6d490410d597a6386ab46797710a3f` | `730fc938cd6f9e1fc16ccdc886ff4d6364ff499b7154fc3c28fc1337a6be9931` |

세 소스 지문은 증인 검사 **각각의 직전·직후** 세 트랙 모두에서 같았다. 제출 아카이브와 독립 로그의 소스 파일별 경로·길이·해시, 감사 대상 선언 목록, 선언별 전이 공리, 누락·정적 진단·금지 공리 목록도 전부 일치했다. 등록본과 세 아카이브의 바이트는 clean 및 증인 검사 뒤에도 같았다.

## 9개 수정 요청 해소 대조표

| 요청 | 판정 | 실제로 대조한 근거 |
|---|---|---|
| E | **부분 해소 · 수정 요청** | 정상 재실행은 0→0→0. 54개 경로와 로그 전체 해시는 일치. 보관 함수의 동일 이름 재사용에서 기존 바이트 교체를 재현했다. 아래 잔여 요청 참조. |
| A-1 | 해소 | `registry/propositions.json:1025`는 쌍별 비공·서로소를 이 증명에 쓰는 충분조건으로 명시한다. `THM-A-color@1`은 `interprets`로 서로소 클리크 특수판만 연결한다. 5-순환은 두 색 적법 배치 0개, 세 색 적법 배치 30개였다. |
| A-2 | 해소 | `registry/propositions.json:1610`, `tracks/track-a/lean/TrackA/Base.lean:82`. 유한 n과 관측을 먼저 정하고 `∃ b<n, ∃ f, ∃ read, ∀i x y`로 압축을 정의한다. 고정 장치 독해는 대안 의미론에 남겼다. |
| B-1 | 해소 | `registry/propositions.json:3266`, `tracks/track-b/lean/TrackB/History.lean:43`. 족의 실현 입력에서만 선택자가 제약된다. 존재 사영으로 **구성한** 선택자에 미실현 빈값을 귀속했다. |
| B-2 | 해소 | `registry/propositions.json:3658`, `tracks/track-b/lean/TrackB/Revision.lean:38`. 두 충실성 전제와 서로 다른 참값으로 확장쌍의 차이를 얻는 선언은 `auxiliary_lemma`다. 알려진 입력 및 공통 편향의 두 증인은 별도로 구분했다. |
| B-3 | 해소 | `registry/propositions.json:3828`, `tracks/track-b/lean/TrackB/Revision.lean:91`. 영역 안의 정확성과 밖의 보존·정확성을 결합하는 선언을 `auxiliary_lemma`로 정정했다. 복제 사례 비교는 `CE-B-retrofit@1`에 남는다. |
| C-1 | 해소 | C 라이브러리에서 독립 추출한 수기 공개 최상위 이름 집합, `declarations.json`, 정규 공리 로그가 모두 109개로 일치한다. `safeScene/dispelScene/winScene`이 `CE-C-goal@1`의 묶음에 있다. 누락 이름을 준 보관 전 공리 집계 함수는 트랙별로 모두 오류를 냈다. |
| C-2 | 해소 | `thmPolicyTransportIff`로 기존 정책별 가정의 강도를 드러내고 `THM-C-transport@1`을 보조정리로 분류했다. 신규 정리는 정책 선택에 독립적인 네 관계 조건에서 새 Safe의 세 항을 구성한다. |
| C-3 | 해소 | `tracks/track-c/lean/TrackC/Profile.lean:24,32,42,99`. 공동 관계의 입력은 실제 시험·판독열이다. 같은 ID에서 둘째 비트만 바꾸는 실험과 다른 ID에서 같은 전사를 주는 실험이 모두 예측대로였다. |

## 검증 기록과 공리 추적

제출안과 병합 레지스트리에서 대표 선언, 명시적인 부속 선언과 형식문에 열거된 이름을 다시 모았다. 각 이름을 아카이브의 `axioms_by_declaration`에서 조회하고, 대표 목록·묶음 구성·묶음 합집합·`uses_classical`을 등록값과 대조했다. 그 아카이브의 선언별 공리는 독립 clean 결과와도 일치했다.

| 트랙 | 검증 기록 / 행별 묶음 참조 합계 | 대표와 묶음 공리가 다른 행 | 정규 선언의 실제 전이 공리 분포 |
|---|---:|---:|---|
| A | 19 / 138 | 8 | 210개 중 무공리 77, propext만 68, propext·Quot.sound 65 |
| B | 19 / 77 | 1 | 143개 중 무공리 141, Quot.sound만 2 |
| C | 16 / 57 | 0 | 109개 중 무공리 105, Classical.choice만 1, 허용 세 공리 모두 3 |

대표와 묶음이 다른 아홉 행에서도 양쪽 기록이 각각 맞았다. 예를 들어 `THM-A-color@1`의 대표는 propext만, 12개 선언의 합집합은 propext·Quot.sound다. 정규 선언 **462개**에서 금지 공리·소스 정적 오류·대상 누락은 각각 0개다. C의 choice는 도달 기록의 고전 선택 및 이를 전체 함수로 연장하는 네 선언에만 남는다. 유한 정책 알고리즘, 새 원시 전달 정리, 새 전사 판독 증명은 무공리다.

## 신규·개정 판본 개별 판정

아래의 등록 줄은 `registry/propositions.json` 기준이다. 같은 ID의 @1을 문구·태그만 바로잡은 경우와, 이전 검증 바인딩을 해제하고 @2로 대체한 경우를 구별했다.

| 트랙 · 판본 | 판정 | 확인한 선언·결론 |
|---|---|---|
| A · `THM-A-cap@1` (1025행) | 해당 판본 통과 | `representative_collision` 및 특수판. 대표 수와 프로필 곱 상한이 주는 이기원 충돌이 보존된다. |
| A · `THM-A-color@1` (1314행) | 해당 판본 통과 | `root_color_forces_collision`. 5-순환에서 서로소 충돌이 강제돼도 큰 서로소 클리크는 필요하지 않다. 곱 상한의 등호 예리함은 cap에 남는다. |
| A · 신규 대조 선언 | 해당 판본 통과 | `TrackA.different_origins_without_disjoint_edges`, `tracks/track-a/lean/TrackA/Color.lean:32`. 기원이 {a}, {a,b}인 두 대표는 상수 출력에서 충돌하고, 모든 쌍에 대해 서로소 변은 없다. 독립 명제 ID를 신설하지 않고 기존 주장을 뒷받침한다. |
| A · `HYP-A-interface@1` (1610행) | 해당 판본 통과 | `BoundedInterface`의 존재 판본. 3대상·2프로필에서 2상태 장치는 존재하나, 어느 지정 단일 상태 장치도 같은 관측을 인수분해할 수 없음을 Lean에서 별도로 검사했다. |
| B · `THM-B-hist-factor@1` (3266행) | 해당 판본 통과 | `HistoryGenerated/history_factorization_iff`. `stayedWorld`만 속하는 비공 족에서 미실현 기준 false에 모든 경로를 부여한 다른 선택자도 실현 입력 조건을 만족함을 커널에서 재확인했다. |
| B · `THM-B-calibration@1` (3578행) | 해당 판본 통과 | `faithful_reference_separates`는 참값 복사의 귀결. 기준 입력의 분리와 공통 편향 반례에 별도 선언이 있다. |
| B · `THM-B-repair@1` (3748행) | 해당 판본 통과 | `validated_repair_preserves_outside`는 안·밖 분할의 결합 보조정리. 관측 자료가 새 규칙을 결정한다고 주장하지 않는다. |
| C · `CE-C-goal@1` (4795행) | 해당 판본 통과 | `ceGoalChange` 및 목표 술어 셋의 개별 공리와 묶음이 모두 비었다. |
| C · `THM-C-transport@1` (4453행) | 해당 판본 통과 | `PreservesChosenAction`과 정책 보장의 조건부 동치를 명시. 기존 정책의 안전 전달을 이미 아는 경우의 합성 보조정리다. |
| C · `THM-C-transport-primitive@1` (5158행) | 해당 판본 통과 | `PrimitiveTransport`, `thmPolicyTransportPrimitive`, `receiptDecision`, `freeInspectionTransport` 네 선언을 감사했다. 구 정리의 가정을 원시 조건으로 유도한다. |
| C · `DEF-C-profile-record@1`, `CE-C-profile-joint@1` (4947·5014행) | 구판 대체 처리 확인 | 두 행 모두 `unverified`, `verification=null`이며 해제 이력과 @2의 대체 간선이 남아 있다. 현재 증거를 구판에 소급하지 않았다. |
| C · `DEF-C-profile-record@2` (5248행) | 해당 판본 통과 | `toRecords.K d w = MarginalFits d w ∧ joint (transcript d) w`. 공동 관계에는 기록 ID가 전달되지 않는다. |
| C · `CE-C-profile-joint@2` (5342행) | 해당 판본 통과 | `pairedTranscriptCompatibility`와 `ceProfileTranscriptFlip`. 두 비트의 같음·다름이 양립 세계를 결정한다. |

### 원시 전달과 공동 호환에 대한 독립 공격

`tracks/track-c/lean/TrackC/Foundations.lean:123`의 네 필드에는 새 `Safe`, 새 정책, 선택한 정책의 행동이 없다. `avail`은 실행 가능성을, `existsOut`은 결과 하나의 존재를 옮긴다. `outBack`은 **모든 새 허용 결과 y마다** 실제로 허용된 옛 결과 z와의 대응을 요구한다. `goal`은 그 대응 쌍에서 옛 성공이 새 성공을 함축하게 한다. 131행의 정리는 도달 사영과 선행 상태의 존재로 구 정책을 적용한 뒤, 임의의 y의 역상 z에 구 정책의 전칭 성공 조건을 적용한다. 단순히 좋은 새 결과가 하나 있다는 식으로 양화사를 약화하지 않았다.

독립 유한 검사에서는 구·신 상태와 행동을 각 하나, 구·신 결과를 각 두 개로 두고 전이·기록을 실현했다. 구 행동이 실제 안전한 경우에 한해 구 결과·목표, 새 실행 가능성·결과·목표, 양쪽 결과의 모든 대응을 열거했다. **2,560개 중 네 필드를 모두 만족한 143개에서 새 안전성 실패는 0개**였다. 정확히 한 필드만 실패하고 새 행동이 안전하지 않은 모형은 `avail` 143개, `existsOut` 147개, `outBack` 145개, `goal` 251개였다. 예를 들어 옛 행동은 좋은 결과 0만 내고 새 행동은 0과 나쁜 결과 1을 내도록 두면, 동일값 대응에서 실행 가능·결과 존재·목표 전달은 성립하지만 1에는 허용된 역상이 없다. 이 예는 별도 Lean 입력으로도 확인했다. 이는 해당 전제 목록의 개별 생략 시험이다.

공동 기록은 JSON의 두 궤적 집합에 대한 소속을 직접 계산했다. 00·11은 같은 비트 세계만, 01·10은 다른 비트 세계만 남긴다. 같은 기록 ID의 둘째 비트만 반전하면 네 경우 모두 후보가 바뀌며, 두 비트를 함께 반전하면 원래 후보가 돌아온다. 별도의 Lean 표준입력 검사에서 임의의 두 ID가 동일한 전사열을 주면 일반 `ProfileObsToRecord`의 K가 점별 동치이고, 두 비트를 동시 반전한 구체 모형에서도 K가 보존됨을 확인했다. A의 지정 장치 반례, B의 대체 선택자, C의 결과 역상·전사 대조를 함께 검사한 Windows Lean `--stdin`의 종료값은 0이었다.

## 남은 수정 요청 E · 아카이브의 기존 바이트 보존

**위치.** `scripts/merge_submissions.py:127`의 `archive_verify_log`, 특히 파일명을 만드는 133–137행과 기록하는 138행. `scripts/verify_lean.py:232`의 실행 시각 정밀도는 초 단위다. 파일명에는 **로그 전체 해시가 아닌 소스 지문 앞 12자리와 실행 시각**이 들어간다. 기존 경로가 있을 때 `write_bytes(raw)`가 내용을 교체한다.

**정상 경로와 음성 대조.** 제출 파일을 사용한 일반 재실행에서는 이 문제가 발생하지 않았다. 별도 RAM 대조에서 정확한 해시라도 `latest-` 이름을 준 `OPEN-B-revise@2`, 파일이 없는 `OPEN-C-loop@2`, 해시가 틀린 `THM-C-transport-primitive@1`을 검사했으며 각각 종료값 1로 거부했다. 이전 감사에서 드러난 가변 latest 바인딩과 OPEN 누락은 해소됐다.

**충돌 재현.** B의 제출 로그와 별도의 B 실행 로그(`tracks/track-b/verification/lean-audit.json`)는 소스 지문·선언별 공리·성공 여부가 같고 작업 경로가 다르다. 두 번째 입력의 `verified_at`만 첫 번째와 같은 초로 고정해 동시 실행 조건을 재현했다. 실제로 두 제출이 동시에 발생했다고 가정하지 않았다. RAM 사본에서 동일 바이트를 두 번 보관할 때는 같은 주소·해시였다. 이어 다른 바이트를 같은 키로 보관하자 같은 경로가 반환되고, 저장된 SHA-256이 `afe5c61c3be28a876ec251b2c89dbcfe2fcce211211411250a17ddae550be914`에서 `3f5350349e4c89d3dd5d1c979828d5b503726aeac37f75b82eec0d54a82d6097`로 바뀌었다. 등록본을 바꾸지 않았는데 방금 전 0이던 검사가 **1, B 해시 불일치 19건**이 됐다. 첫 실패는 `DEF-L-event@1`(`TrackB.occurrenceCells`, `registry/propositions.json:246`)이다. 해시 검사는 손실을 적발했지만 이전 증거의 바이트를 보존하지는 못했다.

**수정 및 재심 조건.** 전체 로그 SHA-256을 주소에 넣거나, 기존 주소에 다른 바이트를 저장하려 할 때 기존 파일을 보존하고 명시적으로 실패하도록 한다. 동일 바이트 재시도는 기존 파일을 재사용하고, 동시 보관에서도 이미 발행된 경로의 내용이 교체되지 않아야 한다. 같은 소스·같은 초·다른 로그 두 개를 보관한 뒤 **첫 등록본의 주소와 해시로 다시 검증해 종료값 0**이면 남은 E를 해소할 수 있다. 이 재심을 위해 세 트랙의 수학 선언을 바꿀 필요는 없다.
