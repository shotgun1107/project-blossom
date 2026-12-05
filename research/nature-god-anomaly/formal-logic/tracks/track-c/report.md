# Track C Phase 1 연구 보고서

같은 경고를 받은 모든 양립 세계에서 통하는 행동이 있으면 기원을 확정하기 전에 행동을 보장할 수 있다. 양립 세계마다 따로 해법이 있거나 모든 두 세계가 해법을 공유하는 조건은 충분하지 않다. 기원에 관한 정보가 완전해져도 관측이 자원을 소모하면 행동의 보장은 사라질 수 있다.

## 판본과 전제

PI 계획 §3은 유한 도달 기록의 전칭과 순서 있는 행동 목록을 제안했다. `Reach : D → Prop`는 실제로 고려할 실행 전 기록 범위이고 `K : D → W → Prop`는 그때 남은 양립 세계다. `Records.Realized`는 도달하는 모든 기록에 대해 `∃ w, K d w`를 요구한다. 실제 진행을 대표하는 세계가 `K`에 포함되는지는 모형을 사례에 적용할 때 확인해야 한다. `Safe`는 행위 가능성, 결과 존재, 모든 가능한 결과의 목적 달성을 함께 요구한다. `W`, `A`, `Z`, `D`의 공통 비공집합성이나 기원 유일성은 구조체 필드에 없다.

**PI 정책식의 전체 함수 경계.** `D = Unit`, `A = Empty`, `Reach = False`이면 도달하는 기록마다 공통 행동이 있다는 문장이 참이고 `Records.Realized`도 성립하지만 `D → A`는 구성할 수 없다. 전체 정책의 정확한 조건은 `LocalSafe ∧ Nonempty (D → A)`다. `a₀ : A`나 임의의 기본 함수 `D → A`를 공급하면 원래 동치가 성립한다. 첫 선언은 기존 명제의 반례이고 정확한 조건과 도달 기록만 받는 판본을 별도로 제안한다.

**유한 계산 판본.** `FiniteData`에 순서 있는 세계·행동·결과 목록, 각 타입 원소의 목록 포함 증거, `K`, `Avail`, `Out`, `G`의 계산 가능한 판정기를 준다. 기록마다 계산하므로 `D` 자체를 열거하거나 `Reach`를 판정할 필요가 없다. 중복은 결과의 안전성에 영향이 없고 행동 순서는 처음 고르는 답을 정한다. 세계와 결과 목록이 더 작아 보일 때에는 나머지 원소에 관한 별도의 완전성 증거가 필요하다. `G`의 판정기만으로 임의의 관계 `K`, `Avail`, `Out`까지 실행 가능해지지는 않는다. `findSafeAction`은 조건을 통과하는 첫 행동을 `some`으로, 후보가 없으면 `none`으로 반환한다. `findRealizedSafeAction`은 원시 기록의 `K`가 비어 있으면 `none`을 반환한다. 이 값은 안전 행동 부재와 모형의 비실현을 구분하지 않으므로 두 실패 이유가 필요한 호출자는 별도로 실현을 검사해야 한다.

**비용과 세분화.** 정적 보존의 전제는 같은 결정 관계, 새 기록의 구 기록 사영, 도달성 보존, 양립 세계 포함이다. 유한 비용 모형에서 시행 전에는 두 기원 모두 봉쇄 자원이 있고, 무비용 검사는 현재 상태를 보존하며 기원을 알려 준다. 필수 유료 검사는 정보와 함께 자원을 소진한다. 구 경고는 복원되지만 봉쇄 직전에 양립하는 상태는 옛 기록의 양립 상태에 포함되지 않는다.

**C-2 정책 전달.** `thmPolicyTransport`는 기존에 고른 행동의 `Safe`가 전달된다는 전제를 적용하는 합성 보조정리다. 구 정책, 도달성, 새 양립 상태를 덮는 구 선행 상태를 고정하면 그 전제와 새 정책의 보장은 `thmPolicyTransportIff`에 의해 동치다. 새 정리 `thmPolicyTransportPrimitive`는 정책 선택에 앞서 검사할 수 있는 네 가지 원시 관계 조건에서 새 `Safe`를 도출한다. 전이가 옛 실행 가능성을 전달하고, 옛 결과가 하나 이상이면 새 결과도 하나 이상 있으며, 모든 새 결과에 실제로 허용된 구 결과의 역상이 존재하고, 결과 대응 관계에서 구 `G`가 새 `G`를 함축해야 한다. 양립 상태를 덮는 구 선행 상태와 사영한 기록의 도달성도 요구한다. 실현 예제 `freeInspectionTransport`에서 무비용 관측은 상태를 유지하고 새 말단 결과는 봉쇄에 더해 기원 확인증을 남긴다. 옛 결과 `sealed`가 두 가능한 확인증의 공통 역상이다. 검사 도중의 피해까지 보장하려면 그 경과를 성공 조건이나 단계별 보장에 포함해야 한다.

**결정 트리.** 입력은 숨은 상태, 시험 결과는 결정적인 비트, 매 시험은 비용 1이다. 상태와 측정 법칙은 고정되고 지금까지의 분기 기록은 기억된다. `Tree I L k`는 모든 경로가 예산 `k` 이하이며 잎의 답 `L`에는 기원이나 행동을 넣을 수 있다. 세 기원의 출력 `(1,0)`, `(0,1)`, `(0,0)`은 쌍별로 구분되지만 예산 1로는 식별할 수 없다. 왼쪽 시험이 실패할 때만 오른쪽 시험을 하는 예산 2 트리가 식별한다. 같은 관측 아래 대기할 수 있는 행동 모형에서 예산 0도 충분하다. 네 기원 모형에서는 첫 시험으로 동서 집단을 가른 후 각 집단에 다른 시험을 쓴다. 어떤 시험 쌍을 사전에 고정해도 충돌이 남는다. 반복 시험의 시간·자원 가변 비용, 확률적 출력, 상태 전이와 기억 손실이 결합된 회귀는 Phase 2 미결이다.

**C-3 공동 기록과 Track A 연결.** `ProfileObsToRecord`의 `obs : I → X → Y → Prop`에 Track A의 허용 출력 관계를 넣고, `representative : W → X`로 세계별 후보를 대응시킨다. 실제 받은 값은 `obs`, 응답 없음은 별도 `silent` 관계로 검사한다. 미실시와 유실은 점별 조건을 추가하지 않는다. `joint : List (I × Reading Y) → W → Prop`는 실제 `transcript d`를 받아 허용 시험 순서나 경과를 검사한다. 시험 조건이나 관찰자 같은 문맥은 시험 항목이나 판독 기록에 넣을 수 있다. `toRecords`는 점별 호환과 공동 호환을 모두 만족하는 세계를 남긴다. `pairedJoint`는 두 비트가 같은 세계에서 `{00,11}`, 다른 세계에서 `{01,10}`을 허용한다. `pairedObservation`은 나머지 비트를 존재 양화해 두 세계의 각 시험에 대해 같은 주변값 집합을 얻는다. 두 비트의 실제 값으로 K를 판독하며, `ceProfileTranscriptFlip`은 같은 기록 ID의 둘째 비트만 바꾸면 호환 세계가 뒤집힘을 보인다. `joint := fun _ _ => True`에 정확한 K 의미를 부여하려면 점별 호환을 만족하는 기록이 실제 공동으로도 가능하다는 보정이 필요하다.

## 선언별 역번역

아래 이름에는 `TrackC.`를 생략했다. 정의 확인은 명제의 번역과 자료 구조의 경계를 확인하는 항목이다. **C-1 정규 감사 범위**는 `lean/` 아래 `.lake`를 제외한 소스에서 이름을 붙여 작성한 공개 최상위 선언 전부다. `declarations.json`은 109개 이름을 완전 수식명으로 정렬한다. 공개 정의·정리·자료형과 `safeScene`, `dispelScene`, `winScene`이 포함된다. 비공개 보조정리와 컴파일러가 생성한 생성자·사영·재귀자·인스턴스는 목록의 대상에서 제외되며, 감사 대상 선언이 의존하면 공리 검사 결과에 반영된다. `verify_clean.py`는 소스에서 찾은 공개 선언 집합과 목록, 제출 명세가 참조하는 Lean 이름을 빌드 전에 대조한다.

### Foundations

| 선언 | 역번역과 지위 |
|---|---|
| `Decision`, `Records` | 앞 구조는 세계별 실행 가능성·결과 관계·성공 기준을, 뒤 구조는 실행 전 기록의 도달성과 양립 관계를 담는다. 정의. |
| `Decision.Safe`, `Records.Realized` | 안전 행동에는 실행 가능성·결과 존재·모든 결과의 목적 달성이 필요하다. 실현 조건은 모든 도달 기록에 양립 세계가 하나 이상 있다는 뜻이다. 정의. |
| `CommonSafe`, `LocalSafe` | 첫 술어는 한 기록의 모든 양립 세계에서 한 행동의 안전성이다. 둘째는 모든 도달 기록마다 그런 행동이 하나 이상 있다는 뜻이다. 정의. |
| `SafePolicy`, `ReachableSafePolicy` | 정책 함수가 선택한 행동이 도달 기록마다 공통 안전하다. 앞 함수는 모든 기록, 뒤 함수는 도달 기록의 부분타입을 받는다. 정의. |
| `thmPolicyNecessity` | 정책이 고른 행동이 각 도달 기록의 존재 증인이다. 정의 전개와 존재 도입. |
| `thmPolicyReachableClassical` | 각 도달 기록에 공통 행동이 있으면 그 부분타입 전체에서 선택한다. 반대 방향은 정책 평가다. 조건부 정리. |
| `thmPolicyClassicalWithDefault`, `thmPolicyClassical` | 구분할 수 있는 도달 기록에서는 선택한 정책을 쓰고 나머지는 기본 함수를 쓴다. 뒤 선언은 기본 행동 하나로 상수 기본 함수를 만든다. 정리와 특수화. |
| `thmPolicyClassicalExact`, `ceTotalWithoutDefault` | 전체 함수의 정확한 조건에 `Nonempty (D → A)`를 보탠다. `Unit` 기록과 `Empty` 행동으로 그 조건의 생략을 반박한다. 정정과 경계 반례. |
| `Records.Refines`, `thmRefine` | 새 도달 기록의 사영이 구 도달 기록이며 새 K가 구 K에 포함된다. 새 정책에서 구 정책을 사영에 합성하면 안전하다. 정의와 직접 함의. |
| `PreservesChosenAction`, `thmPolicyTransport`, `thmPolicyTransportIff` | 기존 정책이 고른 행동의 `Safe` 전달을 나타낸다. 구 정책, 도달성과 선행 상태 전제를 고정하면 새 정책의 보장과 동치다. 정의와 합성 보조정리. |
| `PrimitiveTransport`, `thmPolicyTransportPrimitive` | 전이별 실행 가능성, 결과 존재, 새 결과의 구 결과 역상, 대응하는 결과의 목적 보존을 제공하면 새 정책을 보장한다. 행동과 결과의 원시 관계에서 도출하는 충분조건. |
| `thmGoalMonotone` | `G ⊆ G′`이면 G를 보장하던 정책이 G′도 보장한다. 단순 함의이자 목적 비교 기준. |

### Finite

| 선언 | 역번역과 지위 |
|---|---|
| `FiniteData` | 순서 있는 세 목록, 누락 없음의 증명, 원시 술어의 네 판정기를 제공한다. 알고리즘의 명시 전제. |
| `findSafeAction`, `thmFiniteSound`, `thmFiniteComplete`, `thmFiniteNone` | 첫 공통 안전 행동을 순회해 찾는다. 반환한 행동은 조건을 만족하며, 안전 행동이 있으면 하나를 반환한다. 반환값 `none`과 공통 행동의 부재는 동치다. 실행 가능한 구성과 양방향 보증. |
| `finitePolicy`, `thmPolicyFinite` | `findSafeAction`을 기본 행동으로 전체 함수에 확장한다. 기록별 존재는 도달 기록에서 기본 분기로 빠지지 않음을 보장한다. 전체 함수의 유한 판본. |
| `finiteReachablePolicy`, `thmPolicyFiniteReachable` | 도달 증거로 공통 행동이 존재함을 얻고 실제 탐색 결과를 꺼낸다. 도달 부분타입 전체의 정책에는 기본 행동이 필요 없다. 존재와 계산의 구성적 동치. |
| `findRealizedSafeAction`, `thmFiniteRealizedSound`, `thmFiniteRealizedComplete` | 양립 세계를 먼저 하나 이상 확인한다. 성공은 실현과 공통 안전을 보증하고, 둘 다 성립하면 성공한다. 실행용 방어 조건. |

### Models와 CostGoals

| 선언 | 역번역과 지위 |
|---|---|
| `Move`, `oneRecord`, `boolDecision` | 유한 예제의 행동, 모든 세계와 양립하는 하나의 기록, 불리언 성공표를 결과 관계로 읽는 결정 모형이다. |
| `splitWins`, `waitWins`, `tripleWins`, `splitWorlds`, `moveOrder`, `boolModelData` | 좌우 전용, 공통 대기, 삼중 교집합 성공표와 유한 탐색에 쓸 세계·행동 순서 및 판정기를 정의한다. |
| `emptyInfo`, `emptyOut`, `ignoresExistence` | 도달 기록의 빈 양립 집합, 가능한 결과가 없는 모형, 결과 존재 조건을 생략한 안전 조건이다. |
| `oneRecordRealized`, `safeBoolDecision` | 공통 기록에 모든 세계가 대응하므로 세계 하나면 실현된다. 불리언 결과표의 안전성이 참 셀과 일치한다. 증인 연결 보조정리. |
| `ceWorldwiseSplit`, `ceSharedWait`, `finiteModelOutputs` | 좌우 전용 행동만 있는 두 세계에는 개별 해법만 있다. 대기를 공통으로 허용하면 기원 식별 없이 보장할 수 있다. 실제 탐색은 전자에서 `none`, 후자에서 `some wait`로 환원된다. 대조와 실행 증인. |
| `ceTriple` | 세 쌍도 각자 공통 행동을 가지지만, 전체 기록에서 한 행동을 고르면 항상 적어도 한 세계에서 실패한다. 쌍별 조건 반례. |
| `ceVacuousInfo`, `ceVacuousOut`, `finiteRejectsEmptyInfo` | 빈 K는 정책 전칭을 공허하게 만족시킨다. 결과 없는 행동은 존재 조건을 빼면 공허하게 안전해진다. 실현 검사형 탐색은 빈 K를 거부한다. 경계와 실행 증인. |
| `ceOneGoodOutcomeInsufficient` | 동일 행동의 성공·실패 두 결과 중 성공이 가능해도 정책은 보장하지 못한다. `∃`와 `∀` 결과의 분리. |
| `ceRefineWithoutInclusion`, `ceRefineWithoutReach` | 첫 모형은 도달했던 옛 기록에 새 금지 세계를 추가한다. 둘째는 K 포함을 유지하지만 옛 기록을 도달 범위 밖으로 사영한다. 각각 기존 정책과 새 정책 부재가 공존한다. 두 전제의 개별 경계. |
| `reserveDecision`, `inspectionRecord`, `skipRecord`, `optionalFreeRecord` | 봉쇄 자원에 따른 말단 행동 가용성과 검사·우회·선택적 무비용 검사의 도달 기록 및 양립 상태를 정의한다. |
| `inspect`, `inspectionRealized`, `inspectionIdentifies` | 검사 출력은 원래 기원이며 자원은 검사 방식에 따라 유지·소진된다. 두 기원 기록은 각각 실현되고 기록과 양립 상태의 기원이 일치한다. 모형과 보조정리. |
| `costOptionalFree`, `ceMandatoryCost` | 우회·무비용 관측의 혼합은 옛 정책을 유지한다. 유료 강제 검사는 같은 정보량을 주지만 K 포함과 보장 정책이 깨진다. 실현된 대조. |
| `receiptDecision`, `freeInspectionTransport` | 무비용 검사 뒤 새 결과에 기원 확인증을 추가한다. 원시 전이 조건으로 무비용 분기에서 기존 봉쇄 행동의 보장을 도출한다. 실현 예제. |
| `SceneResult`, `sceneResult`, `scene`, `fullRecord` | 장면의 결과 타입, 결정적 결과표, 목적을 받아들이는 장면 모형, 기원을 읽는 실행 전 기록이다. |
| `safeScene`, `dispelScene`, `winScene` | 각각 무피해, 파훼 또는 승리, 승리만 허용하는 목표 술어다. |
| `sceneSafeExactly`, `ceGoalChange` | 결정적 장면에서는 그 결과가 목적을 충족하면 안전하다. 같은 경고 아래 대기는 안전을 보장하고 파훼를 보장할 행동은 없다. 기원별 기록은 파훼에 충분하며 승리를 보장할 행동은 여전히 없다. 정의 확인과 목적 대조. |

### Loop와 Profile

| 선언 | 역번역과 지위 |
|---|---|
| `Tree`, `Tree.run`, `Identifies`, `TreeSolves`, `PairwiseSeparates` | 깊이 제한 트리와 관측 분기 평가, 기원 정답 조건, 각 세계의 안전 행동 조건, 서로 다른 기원 쌍의 분리 시험 존재를 정의한다. |
| `loopObs`, `twoTests`, `FourOrigin`, `adaptiveObs`, `adaptiveTwo` | 세 기원의 시험 응답과 깊이 2 트리, 네 기원 타입과 시험 응답 및 분기마다 다른 두 번째 시험을 고르는 트리를 정의한다. |
| `thmTreeNeedsPairwise` | 기원을 맞히는 트리에서 다른 두 기원의 실행은 처음 다르게 답한 시험을 가진다. 시험 목록의 유한성 전제 없이 트리 자체를 따라 증인을 얻는다. 구성적 필요성. |
| `loopPairwise`, `ceBudgetOne`, `loopBudgetTwo`, `loopCommonActionZero` | 세 기원은 쌍별 구분 가능하다. 예산 1에서는 식별이 불가능하고 예산 2에서 명시한 트리로 가능하다. 같은 관측표에서 공통 행동 목적은 예산 0으로 만족할 수 있다. 양화와 목적 분리. |
| `ceAdaptiveBeatsTwoFixed` | 네 기원 표에는 예산 2의 적응형 트리가 있지만 고정한 두 시험으로는 기원을 모두 복원할 수 없다. 적응성에 따른 분리. |
| `Reading`, `Reading.Fits`, `ProfileObsToRecord`, `ProfileObsToRecord.MarginalFits`, `ProfileObsToRecord.toRecords` | 판독의 네 종류, 한 판독의 적합성, 관측 관계의 연결 인터페이스, 모든 판독의 점별 적합성, 공동 호환성을 더한 기록 모형을 정의한다. |
| `pairedTranscript`, `pairedJoint`, `pairedObservation`, `pairedProfile` | 두 비트를 읽은 기록, 비트의 같고 다름으로 결정되는 공동 제약, 한 비트에 대한 점별 사영, 둘을 기록에 연결한 모형이다. |
| `pairedObservationFull`, `pairedTranscriptCompatibility`, `ceProfileTranscriptFlip` | 각 세계의 각 시험이 두 비트 모두를 허용함을 보인다. 실제 두 비트의 비교만 K를 결정하므로 둘째 비트만 반전시키면 같은 기록 ID의 호환 세계가 반대로 바뀐다. |
| `profileRecordsRealized`, `ceProfileMarginals`, `profileLossBoundary` | 공동·점별 조건을 동시에 만족하는 세계를 도달 기록마다 제공하면 실현된다. 점별 호환이 전부 참이어도 공동 기록은 구별할 수 있다. 빈 허용값과 미실시·유실·응답 없음은 별도 입력이다. 정의 확인과 인터페이스 증인. |

## 탐색 결과와 작가 선택

`verify_witnesses.py`는 Lean과 별개로 JSON 관계표에서 `Safe`와 교집합을 재계산하고 단계 전이로 K를 만든다. 범위를 표시한 결정 트리는 가능한 잎 답과 시험, 자식 트리를 전부 열거한다. 세 기원의 깊이 0·1·2에서 트리 3·21·885개 중 식별 트리는 0·0·14개다. 네 기원에서는 4·52·8116개 중 0·0·1개이며 고정 시험은 최소 3개다. 세계·행동 각각 1–3의 부호화 행렬에서는 삼중 교집합의 쌍별 반례가 `3 × 3`에서만 6개다. 기원 1–3, 이진 시험 1–2의 부호화 출력표에서는 예산 1 반례가 `3 × 2`에서만 24개다. 이 수는 라벨을 고정한 전수표이며 동형을 합치지 않았다. 다른 출력수, 외생 전이, 비용 범위의 최소성은 별도 문제다. [재계산 원본](evidence/witness-recheck.json)

`DES-C-scene`에서 작가가 고를 것은 경고등이 무엇을 가리고, 대기가 무엇을 보장하며, 새 시험이 무엇을 소모하는지다. 같은 경고등 아래 대기는 인물 보호, 기원별 대응은 파훼, 승리는 또 다른 사건을 요구하는 장면으로 구성할 수 있다. 갈림을 만들 때에는 기원마다 방향이 다른지, 이미 공유하는 행동이 있는지, 새 단서를 얻은 뒤에도 쓸 자원이 있는지 결정하면 된다. 이는 시범 장면의 선택지다. 도시의 기존 수칙에 적용할 때 작가가 관찰자·시점·실패 결과를 정한다.

## 검증과 독립 검수 인계

필수 명령 `python research/nature-god-anomaly/formal-logic/scripts/verify_lean.py --track track-c --clean`을 Track C 아래 동일 지문의 격리 복제본에서 실행했다. 공용 검증기는 자기가 속한 루트의 `build/`에 감사 파일을 쓰므로 `verify_clean.py`가 임시 루트를 만들고 원본 소스, 설정, 잠금파일과 명세를 복사한다. 명령·원시 감사 기록·정확한 지문과 SHA-256은 `evidence/`에 보존했다. `lake build`와 감사 명령 모두 종료값 0, 정적 진단 및 금지 공리 0, 누락 선언 0이다. Lean 4.36.0, 커밋 `611c117bfaf7b7ae1cfcf246ce6fba31e8f509e9`, Lake `5.0.0-src+611c117`, Python 3.14.6을 사용했다. [명령 출력](evidence/verify-lean.log) · [선언별 원시 감사](evidence/lean-verification.json) · [지문과 공리 요약](evidence/verification-summary.json)

감사 대상 109개 가운데 105개는 공리 의존성이 없다. `thmPolicyReachableClassical`은 `Classical.choice`만 사용한다. `thmPolicyClassicalWithDefault`, `thmPolicyClassical`, `thmPolicyClassicalExact`는 임의의 `Reach`를 고전적으로 판정하고 선택하는 판본이며 `propext`, `Classical.choice`, `Quot.sound`에 의존한다. `verify_witnesses.py`는 공동 기록의 반전, 무비용 검사 뒤 확인증을 추가하는 원시 전이 조건을 포함한 증인과 두 유한 탐색을 종료값 0으로 재계산했다.

Astra는 2차 감사에서 정책·반례·트리 핵심 증명을 재현했다. C-1~C-3 수정 제출은 공개 선언 범위 대조, 원시 전이의 네 조건과 합성 보조정리의 동치, 기록의 둘째 비트만 바꾼 양립 상태 판독을 독립 재검수 대상으로 남긴다. 공용 증거 E의 아카이브 고정은 Neon이 진행 중이다.
