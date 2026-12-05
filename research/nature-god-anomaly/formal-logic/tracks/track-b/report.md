# Track B Phase 1 연구 보고서

## 판정과 범위

Track B는 기록에 맞는 예측, 후보 법칙과의 건전성·완전성, 후보 체계가 실제 사건을 허용하는지, 같은 실제 이력이 가능한 경로를 결정하는지를 각각 시험했다. 모든 증인과 정리는 명시된 관계 모형에 대해 성립한다. 네크로폴리스 전체의 법칙, 현실의 양상 사실, 저자가 채택할 세계관은 미결이다.

출발점은 [PI 계획 §1–2, §3 Track B, §5–7](../../pi/research-plan.md)와 [5차 수정본 §2.3, §2.7, §3.1, §4.2–4.3, §5.3](../../../05-synthesis/neon-synthesis-revised.md)이다. §2.3의 낙석은 발생·기록·설명을, §2.7의 지반 운동과 도시 재난은 사건 경계와 대응을, §3.1은 실제 전체 이력과 가능 경로를 구분할 이유다. §4.3의 네 수정 위치는 Neon의 종합이고, 참된 법칙 위반의 판별 조건에 대한 이의는 C 4차 §9에 귀속된다. §4.2의 의미와 조사 사이의 상호 교정 및 §5.3의 일반 수정 기준은 파일럿 이후에도 남는다.

아래 Lean 이름은 모두 `TrackB` 이름공간에 있다. 진술 전문, Lean이 추론한 인자, 공리 출력은 [감사 로그](verification/lean-audit.json)에 있다. 입력과 로그의 해시는 [실행 기록](verification/invocation.json)에 있다.

## 사건·법칙·기록 `DEF-L-event`, `DEF-L-law`, `DEF-L-fit`

- [Foundation.lean](lean/TrackB/Foundation.lean)의 `Region`은 명제값 관계이고 `Cell`은 맥락과 현상 유형의 쌍이다. `Act`는 칸별 실제 발생 관계다. `occurrenceCells`는 실제 사건 토큰이 주어진 위치 함수로 사영되는 칸을 고른다. 여러 토큰은 한 칸에 들어갈 수 있다. `EventBoundary`는 이력마다 시간창·당사자·사건 토큰 선택을 돌려준다. 세 필드의 일관성과 다른 경계 사이의 대응은 비교자가 따로 제시한다.
- `Manifests`는 대상·맥락·유형의 선택적 관계다. `Names`는 이름과 대상의 부분 관계로, 전칭 지시나 유일 지시 조건을 부과할 수 있다. `occurs_without_manifestation`은 사건 토큰 하나가 발생하는데 대상 영역은 비어 있는 모형이고, `named_without_denotation`은 이름 하나가 빈 대상 영역에서 지시체를 갖지 않는 모형이다. 쓰임의 이해 가능성은 이 이름 정렬만으로 판정하지 않는다.
- `LawExpr`와 `RuleExpr`는 별도 타입 생성자다. `Allow`와 `Pred`가 각 표현에 가능 칸을 배정한다. `Prescription`과 `Prescribes`는 적용 조건 아래 요구 행동을 표현한다. 준수·안전·인과 효과로 이어지는 관계는 별도로 정해야 한다.
- `Subset`은 전역 포함이고 `SubsetOn`은 공통 영역 D에서의 포함이다. `ExtEqOn`은 D의 각 칸에서 점별 동치다. `FitPos`는 E⁺ 포함, `FitNeg`는 확인된 E⁻와 예측 외연의 겹침 배제, `RecordFit`은 둘의 연언이다. `SoundOn`은 D에서 Pred→Allow, `CompleteOn`은 그 역방향, `Compatible`은 Act→Allow이다. 가능 예측과 반드시 일어난다는 예측은 다른 형식이다. D를 전수 관측했다거나 E⁺⊆Act라고 이 정의에서 가정하지 않는다. `occurrence_and_record_can_disagree`는 기록 유실과 보정되지 않은 양성 기록을 각각 구성한다.

## 기록 적합과 양립 `CE-B-fit`, `HYP-L-fit`

- [Fit.lean](lean/TrackB/Fit.lean)의 `FitCell`, `cellA`, `cellB`, `cellC`는 단일 맥락의 세 칸이다. `fitAct`와 `fitPositive`는 여기에서만 각각 {a}, `fitExcluded`는 ∅, `fitAllow`는 {a,b}, `rejectingAllow`는 {b}다. `FitRule`의 네 구문을 `fitPred`가 {a}, {a,c}, ∅, 전칭 외연으로 해석한다. [관계표](witnesses/foundation-fit.json)
- `record_fit_neither_sound_nor_complete`는 규칙 {a,c}가 두 기록 요건을 통과하지만 c가 건전성을, b가 완전성을 깨뜨림을 보인다. `vacuous_soundness_and_completeness`는 빈 규칙의 건전성과 전칭 규칙의 완전성이 각각 자명하며, 그 역의 포함은 실패함을 보인다. 빈 규칙은 이 사례의 양성 기록에 맞지 않는다.
- `same_record_different_predictions`에서 {a}와 {a,c}는 같은 자료에 맞지만 c의 가능성을 다르게 판정한다. c를 신뢰성 있게 실제 관측하면 {a}를 기각할 수 있다. 가능성의 차이만으로 유한한 반복에서 c를 반드시 볼 수 있다는 보장은 생기지 않는다. `explicit_exclusion_is_extra`에서는 c가 발생하지 않아도 이를 예측하는 규칙이 기본 기록 적합을 유지하며, c에 대한 별도의 배제 기록을 넣으면 적합성을 잃는다.
- 신규 `fit_failure_cells_distinct`는 일반 영역에서 기록되고 법칙도 허용한 a, 법칙이 허용했지만 규칙이 놓친 b, 법칙이 배제한 c의 쌍별 상이성을 증명한다. a와 b의 구별에 기록 적합이 쓰인다. c의 예측 소속은 건전성 실패를 진술할 때 필요하고 쌍별 상이성에는 배제만으로 충분하다. 따라서 기록에 법칙도 허용한 칸이 하나 있고 두 실패가 명시적으로 증언되는 모형에는 최소 세 칸이 필요하다. 정확히 세 칸에서 실현된다.
- `compatibility_and_violation_same_base`는 E⁺⊆Act 및 같은 D와 Act를 유지한다. L*의 해석이 {a,b}이면 양립하고 {b}이면 a가 실제 위반이다. AX-002를 HYP로 강등하면 이 의미론에서 둘 다 열려 있다. 법칙의 정의에 Act⊆Allow를 미리 넣으면 첫 경우가 정의상 보장된다. 그 정의의 체계를 식별하는 과제는 여전히 남는다.

## 부분 법칙과 전체 체계 `CE-B-scope`

- [Scope.lean](lean/TrackB/Scope.lean)의 `ScopedLaw`는 적용 조건과 허용 술어를 갖는다. `ScopedAllows`는 적용→허용, `ViolatesScoped`는 실제 발생·적용·배제를 한 칸에서 증언해야 참이다. `EntailsScoped`는 후보 전체 외연의 모든 칸에서 적용→허용이다. `outside_scope_cannot_violate`는 적용 밖에서 조건문이 성립함을 보이는 정의 확인이다.
- `RegimeCell`, `regimeActual`, `regimeTotal`은 두 맥락·두 결과에서 실제 칸과 전체 체계로 (평상,0), (예외,1)을 둔다. `normalLaw`는 평상에서만 0을 허용하고, `extrapolatedLaw`는 0을 전 맥락에 요구한다. `outside_scope_witness`는 (예외,1)이 최초 규칙의 결론 외연 밖이어도 적용 밖임을 보인다. `extrapolation_failure_rescued`는 같은 칸이 외삽 규칙의 실제 반례이고 전체 체계는 이를 허용하며 외삽 규칙을 함축하지 않는다는 증인이다. `entails_normal_law`는 전체 체계가 원래의 평상 조건부 법칙을 함축하는 실현 사례다. [관계표](witnesses/scope.json)
- `entailed_violation_rejects_total`은 실제 후보 전체 양립과 부분법칙 실제 위반을 동시에 가정하면 내포와 모순임을 보인다. `actual_entailment_counterexample`은 전체 양립과 부분 위반에서 바로 내포를 깨는 칸을 돌려준다. 이는 동일한 칸·발생 판독을 쓰는 경우다. 전칭 양립의 단순 부정으로부터 실제 위반 칸의 존재를 일반적으로 추출하지 않았다.
- `EveryLawViolated`는 ∀법칙∃칸, `SomeLawViolated`는 ∃법칙∃칸, `OneEventViolatesAll`은 ∃칸∀법칙이다. `every_to_some_of_index`는 법칙 인덱스 하나가 주어졌을 때 첫째에서 둘째를 이끈다. `some_law_violation_not_every`는 역방향을 깨뜨린다. `oppositeLaws`는 0 전용 및 1 전용 법칙이고, `per_law_witnesses_need_not_share_event`에서 두 법칙의 실제 반례는 나뉜다. 빈 법칙족에서 ∀는 공허하게 참이므로 인덱스 제시가 필요한 자리를 표시했다.

## 외연·몫·개입 `THM-B-ext`, `CE-B-int`

- [Extension.lean](lean/TrackB/Extension.lean)의 `mutual_inclusion_iff_ext`는 동일 D의 두 포함을 점별 ↔로 묶고 다시 푸는 **정의 확인**이다. `lawExtSetoid`와 `lawClass`는 D의 외연 동치 및 표현의 몫 사영이다. `ext_implies_class_eq`는 `Quotient.sound`로 동치 대표의 몫 등식을 얻는다. 정의·표현 구성으로 분류한다.
- `duplicateAllow`는 Bool 구문 둘을 {false}로 보낸다. `same_extension_distinct_syntax`는 두 구문의 불등식과 전 영역 외연 일치를 함께 증명한다. 이 증인에서 표현 불등식은 표기 차이만으로 성립한다.
- `Mechanism`은 Y가 X를 읽는 기술과 잠재 U를 읽는 기술, `Regime`은 수동 및 do(X=v), `ExperimentCell`은 체제와 관측 가능한 (X,Y) 쌍이다. `response`는 수동에서는 X=U, 개입에서는 X=v로 평가한다. `experimentAllows`는 U에 대한 존재 사영이고 `passiveRegion`은 수동 체제다. `passive_equal_interventional_split`은 수동 지지집합 {(0,0),(1,1)}의 일치와 개입 do(X=1)에서 (1,0)의 차이를 증명한다. `passive_quotient_not_mechanism`은 두 표현의 수동 몫 등식과 같은 U=0에서 구조 응답의 불등식을 한 문장에 둔다. [응답표](witnesses/extension.json)
- 비교 언어는 이 사례의 X,Y 지지집합과 공통 개입으로 제한했다. 응답 확률, 무작위 할당, 모든 가능한 개입에 걸친 식별성은 가정하지 않는다. 구조 응답·기제 동일성을 말하려면 어떤 비교를 기제 동일성으로 세는지 명시한다.

## 전체 실제 이력과 가능 경로 `HYP-B-hist`, `CE-B-branch`

- [History.lean](lean/TrackB/History.lean)에서 `State`는 s,t, `ActualHistory`는 모든 자연수 시각을 덮는 StateAt이다. 독립적 실제 원시는 이것 하나이며 실제 변화는 인접 쌍에서 얻는다. 모형 간 상태·시각 대응은 항등이다. `StepRelation`은 미실현 쌍도 포함할 수 있다. `HistoryWorld`의 실제열, 선택 기준 Bool, 양상 관계는 별도 필드다. 가능 전이와 선택 기준은 실제 이력의 성분에 넣지 않았다.
- `Route`는 시작 상태와 후속 상태열이고, `Follows`와 `PermitsPath`는 모든 인접 단계의 허용으로 유한 경로를 정한다. `RealizesActual`은 전체 실제 인접 쌍의 허용을 명시적으로 요구한다. `actualTail`은 지정 시점의 후속 실제 상태를 읽으며 `realized_actual_windows_follow`는 실제 이력의 임의 유한 구간이 허용됨을 귀납한다.
- `HistoryDepends`는 지정 족 내 모든 u,v가 동일한 전체 이력 및 선택 기준을 가질 때 모든 경로의 허용이 일치한다는 명제다. `HistoryGenerated`는 전체 이력과 기준을 인자로 받아 경로 허용 술어를 반환하는 하나의 선택자를 요구한다. `history_factorization_iff`는 그런 선택자가 있으면 수반이 따르고, 수반이면 입력 섬유에서 가능한 경로를 존재 양화로 사영해서 선택자를 얻음을 보인다. 이 증명에서 구성한 특정 선택자는 미실현 입력에서 빈 외연을 준다. `HistoryGenerated` 자체는 족 안의 세계가 실현한 입력에서만 선택자를 제약하므로 미실현 입력의 값은 자유다. 임의의 무한 이력을 판정하는 알고리즘과 최적 체계의 유일성은 별도 문제다.
- `stutterS`는 모든 시각 s, `stayedWorld`는 자기 루프만, `branchedWorld`는 s→t도 허용한다. `same_actual_history_different_unrealized_path`는 실제 원시 전체 및 기준이 동일하고 t가 실제로 한 번도 나타나지 않으며 한쪽만 s→t를 허용함을 보인다. `history_dependence_fails_in_realizing_worlds`는 같은 모형 표현과 실제 실현 조건 아래 가능한 모든 세계를 모은 족에 HYP를 적용하면 반례가 성립함을 보인다.
- `selectedSteps`의 선택식은 모든 자기 루프, 실제 인접 쌍, (h(0), 기준이 참이면 t 아니면 s)의 합집합이다. `selectedWorld`는 그 관계를 가진 모형, `selectedFamily`는 그 생성 범위다. `selected_family_realizes_actual`과 `selected_family_history_generated`가 실제 실현과 선택 함수의 존재를 확인한다. `NonUniqueFuture`는 한 실제 시각의 서로 다른 두 허용 후속 상태가 있음을 뜻한다. `history_dependence_with_branching`에서는 h=s,s,…와 기준 참일 때 s 및 t가 모두 후속 상태다. `selector_varies_with_actual_primitive`는 전체 실제열이 달라지면 동일 기준에서도 s→t의 허용이 달라질 수 있음을 보인다. `selected_branch_has_two_infinite_runs`는 s,s,…와 s,t,t,…가 모두 하나의 고정된 관계를 따름을 확인한다. [실제열·전이표](witnesses/history.json)
- `SerialDeterministic`은 모든 상태에서 정확히 하나의 후속 상태가 있음을 뜻한다. `resetWorld`는 모든 상태에서 s로 가고 `deterministicPair`는 이 모형과 자기 루프만 있는 모형의 두 원소 족이다. `deterministic_pair_history_dependence_fails`는 둘 다 결정적이고 실제 s 이력을 따르면서 원래 도달하지 않은 t에서의 경로 t→s가 갈라져 수반이 실패함을 증명한다. 실제로 방문한 상태에서 단일 다음 상태만 비교할 경우 이 두 모형의 분리 칸을 쓸 수 없다.
- 양쪽 모두 같은 어휘와 실제 실현 조건을 쓴다. 긍정 족에는 명시된 경로 생성식을 추가했다. 이 선택식을 현실의 최적 설명에서 유도하는 일, 실제 어휘가 현실의 모든 원시 사실을 포착하는지, 동률 후보가 같은 경로를 돌려주는지는 각각 미결이다.

## 수정 소재 파일럿 `OPEN-B-revise`

- [Revision.lean](lean/TrackB/Revision.lean)의 `Diagnosis`는 참값·예측·계기 함수, `PrimaryRecord`는 (계기 출력, 예측), `ExtendedRecord`는 추가 판독을 포함한 기록이다. `ForecastError`와 `MeterError`는 각각 참값과의 불일치다. `flippedMeterWorld`와 `mistakenForecastWorld`는 (참값 0, 예측 0, 계기 반전)과 (참값 1, 예측 0, 계기 정상)이다. `same_record_opposite_faults`는 둘 다 (1,0)을 기록하며 실패 소재가 바뀜을 증명한다. `same_record_precludes_error_classifier`는 이 두 후보에서 기록만 읽는 임의의 명제값 판정기가 참값 기준의 예측 오류를 동시에 맞힐 수 없음을 보인다. [계기표](witnesses/revision.json)
- `faithful_reference_separates`는 확장 기록의 두 번째 성분을 사영하는 일반 보조정리다. 두 보조 판독이 각각 해당 후보의 참값과 같고 두 참값이 다르다는 전제에서 확장 기록의 불일치가 따른다. 판독의 충실성은 별도 검증이 필요한 전제다. `calibrated_input_separates`는 계기 모드를 유지한 채 참값이 알려진 입력 0을 판독하면 두 후보가 각각 1과 0을 돌려주는 분리 증인이다. `shared_bias_masks_fault`는 두 채널이 편향을 공유하면 두 후보 모두 (1,0,1)로 남는 대조 반례다.
- `RefutedAsSufficient`는 기준이 긍정한 사례에서 목표가 거짓인 증인, `HasDiscriminator`는 허용 시험 중 기록이 다른 증인, `TestDataMissing`은 허용 구별 시험이 존재하지만 확보 자료에는 구별 시험이 없는 상태다. `diagnosticRead`는 공동 편향 출력과 참값 판독을 두 시험으로 구현한다. `mismatch_criterion_refuted`는 첫 상태, `no_discriminator_with_shared_bias_only`는 허용 시험족을 공동 편향 채널로 제한했을 때의 두 번째 상태, `admissible_discrimination_data_missing`은 충실한 시험을 허용하지만 그 기록을 아직 확보하지 않은 세 번째 상태를 증명한다. 판정들은 서로 다른 질문에 답하며 보편적인 상호 배타 분류가 아니다.
- 등록안 `OPEN-B-revise@1`의 형식 필드 마지막 구절은 공통 편향이 비식별성을 깨는 것으로도 읽힌다. 그 독해는 공통 편향 증인으로 반박된다. 정정안 @2에서는 충실한 기준 입력이 분리하고 공통 편향은 비식별성을 유지한다. 파일럿과 일반적 수정 규칙의 미결을 별도 노드로 남긴다.

## 추가 발견과 적용 조건

- [Path.lean](lean/TrackB/Path.lean)의 `InitialSupport`, `FinalSupport`는 허용된 두 시점 경로를 사영하고 `MarginalClosure`는 사영의 곱이다. `paths_embedded_in_marginal_closure`는 그 곱이 모든 허용 경로를 포함함을 보인다. 신규 `marginals_recover_exactly_when_mix_closed`는 이 포함의 역이 성립할 필요충분조건이 교차 연결 닫힘 [(x,y),(x′,y′) 허용 ⇒ (x,y′) 허용]임을 증명한다. 공허한 경우에도 성립하며, 네 경로가 모두 허용되는 두 상태 모형이 비공허 실현이다. `keepPath`, `flipPath`, `equal_point_support_different_paths`는 두 개씩의 경로를 가진 양쪽에서 각 시점 지지집합이 같고 허용 경로는 다름을 보인다. 이 정리의 길이는 두 시점으로 고정되어 있고 상태 영역은 임의다. 더 긴 이력을 어떤 부분창으로 복원할지는 후속 과제다. [경로표](witnesses/path.json)
- `PredictsOn`은 지정 영역에서 사실값과 예측의 일치다. `RevisionCase`는 두 훈련 사례와 한 복제 사례이고, `trainingCases`가 훈련 영역을 고른다. `wet`은 사전 고정 가능한 특성 기반 예측, `patchIncident`는 사건 식별자에만 예외를 부여한 예측이다. `same_retrofit_different_transfer`에서 둘은 훈련에서 서로 일치하고 복제 칸에서 갈린다. 과거 기록은 복제 칸 참값이 0인 세계와 1인 세계 모두와 양립한다. 추가 독립 자료의 실제 결과가 어느 수정안을 지지할지 정한다.
- `validated_repair_preserves_outside`는 판정 가능한 조건으로 영역을 나누는 결합 보조정리다. 조건 안에서는 가정한 새 예측의 정확도를 그대로 쓰고, 조건 밖에서는 새 예측이 종전 예측과 일치한다는 등식과 종전 예측이 참값과 일치한다는 등식을 잇는다. 세 전제는 복제 사례에서 특성 예측이 맞는 모형에서 함께 성립한다. 관측에서 수정 규칙을 식별하는 문제는 별도이며, 두 수정안의 실질 대조는 `CE-B-retrofit@1`의 복제 증인에 있다. [수정 비교표](witnesses/transfer.json)

## 재현과 공리

- Windows에서 Lean 4.36.0 (`611c117`), Lake 5.0.0-src+611c117로 `python research/nature-god-anomaly/formal-logic/scripts/verify_lean.py --track track-b --clean`을 실행했다. 공용 검증기의 출력이 쓰기 경계를 넘지 않도록 [격리 실행기](verify_isolated.py)가 Track B 안에 임시 재현 루트를 만들어 검증기·Lean 입력·선언 목록을 그대로 복제한다. 결과는 깨끗한 빌드 0, 선언 감사 0, 감사 대상 143개, 금지 공리 0, 금지 토큰 0, 누락 0이다. [명령 출력](verification/verify.log) · [감사 입력](verification/audit-input.lean) · [지문과 종료값](verification/invocation.json)
- `ext_implies_class_eq`는 명시적으로 선택한 몫에서 동치 대표 등식을 형성하는 데 `Quot.sound`를 쓴다. `passive_quotient_not_mechanism`은 그 등식을 정리의 연언으로 포함하므로 같은 의존성을 물려받는다. 나머지 141개는 전이 공리 목록이 비어 있다. `propext`와 `Classical.choice`는 어느 선언에도 남지 않았다.
- [Python 판독기](check_witnesses.py)가 일곱 JSON 파일을 Lean 코드와 별도로 읽었다. 칸 수 0–3에서 (양성 기록, 법칙 외연, 규칙 외연)의 1, 8, 64, 512가지 조합을 전수 검사했다. 양성 기록이 비어 있지 않고 법칙·규칙 모두에 포함되며 두 오류가 있는 경우의 수는 0, 0, 0, 6이었다. 두 상태 경로 관계 16개 중 곱 사영으로 복원되는 것은 10개였다. 이항 정상·반전 계기만 허용한 진단은 8개 조합에서 기록에 맞는 두 모형을 찾았다. 시작점·시드·대칭 제거를 쓰지 않는 결정적 전수 열거이며, 경계 밖 결론은 Lean의 일반 정리가 뒷받침하는 경우로 제한한다. [판독 결과](verification/witness-audit.json)
- [병합 제출안](propositions-submission.json)은 검증 근거와 제안된 명제 관계를 담는다. 기존 @1 명제는 증거 및 역번역을 추가했고, 의미를 정정하는 OPEN은 @2로 올렸다. [제출안 판독기](check_submission.py)가 스키마, 메모리상 병합의 참조와 비순환성, 형식 진술이 인용한 선언의 등록 여부, 증거 해시와 UTF-8/LF를 검사한다. 독립 Astra의 2차 재현 감사가 통과했고 그 감사의 B-1~B-3 수정 요청을 반영했다. 수정 문구와 분류의 재판정 및 공유 레지스트리 반영은 대기 중이다. [제출안 검사](verification/submission-audit.json)

## PI·독립 Astra 인계

PI의 채택 판단이 필요한 구분은 세 가지다. 전체 체계의 양립 명제는 법칙의 정의에 집어넣기 전에 HYP로 평가한다. 이력 수반과 단일 미래는 각각 다른 양화문이다. 실패 진단은 충실한 독립 기준과 사전 등록한 미관측 조건에서 개선을 확인하는 경우에 한해 강화한다.

독립 검증의 1차에는 원문 구절과 어휘·판정 범위만 제시할 수 있다. 특히 같은 D 및 사건 사영을 유지했는지, 실제 이력 정의에 가능 관계가 포함되지 않았는지, 적용 안 실패가 경계 밖 실패로 바뀌지 않는지, 사용 가능한 시험과 실제 수집 자료를 구분했는지를 질문한다. 2차에서는 이 보고서·원래 Lean 입력·JSON·로그를 열고, 저장소 루트에서 Track B의 `verify_isolated.py`, `check_witnesses.py`, `check_submission.py`를 실행한다. Lean 재실행은 `verification/recheck/`에 별도 기록된다. 심사 판정은 이 제출의 자체 검증과 별도로 남긴다.
