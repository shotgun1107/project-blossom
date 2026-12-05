# Track A 연구 제출서

Track A는 관측 언어를 고정했을 때 기원 집합의 차이가 언제 관측에서 사라지는지를 검증했다. 모형의 조사 단위는 대상이며, 사건에 적용하려면 사건 토큰과 경계를 별도로 고정해야 한다. 본 제출의 관측 동일성은 두 대상이 가능한 응답을 같은 집합으로 가진다는 뜻이다. 응답의 확률, 인과 기제, 미실시·무응답·기록 유실의 경위는 여기서 결정되지 않는다.

## 기초 어휘와 정의 검사

- `FourLayerModel`은 대상 X, 기원 O, 성질 P, 시험 I, 출력 Y, 분류 체계 K, 라벨 B를 받는다. `Orig`, `Has`, `Obs`, `Lab`의 네 관계 외에는 충실도·결정성·존재 전제가 없다. 성질 어휘는 설계자가 정한다. 시험에는 관찰자·맥락·도구·시점의 조합을 넣을 수 있다.
- `Share`는 공통 원소의 존재, `EqLayer`는 모든 원소에 대한 소속 일치, `Disj`는 교집합의 부재다. `EqOrig`, `ShareProp`, `EqProp`, `DisjProp`, `ShareLab`, `EqLab`, `DisjLab`은 그 관계를 각 층에 적용한다. 라벨은 같은 분류 체계를 고정한다.
- `share_symm`은 공유의 대칭성을, `share_self_iff`는 자기 공유와 비공집합성의 동치를, `eqLayer_equivalence`는 집합 일치의 반사·대칭·추이성을, `disj_iff_not_share`는 서로소와 공유 부재의 동치를 표현한다. 이들은 정의 검사다.
- `TestDomain`, `ResponseProfile`, `profile`, `ProfileEqOn`, `ObsIndistOn`, `ObsIndistAll`은 네 층 모형 없이 독립적으로 쓸 수 있다. 시험 영역은 I 위의 술어다. `Record`는 미실시·무응답·유실·판독값의 합 타입이며 가능 응답 관계와의 연동은 사용처가 명시한다. `taggedObs`는 좌표별 출력 타입을 태그가 붙은 공통 출력 타입에 넣는다. `tagged_profile_iff`는 이 번역이 점별 응답 집합 일치를 보존하고 반영함을 보인다.

## 관계, 측정과 기록의 유한 증인

- `chain_counterexample`의 `{0}, {0,1}, {1}`은 두 인접 공유와 양끝 공유 실패를 준다. 첫 두 집합은 다르지만 겹친다. `label_chain_counterexample`은 같은 표를 고정 분류의 라벨에 적용한다. `triangle_counterexample`의 `{1,2}, {0,2}, {0,1}`은 모든 쌍이 공유해도 전체 공통 뿌리가 없음을 보인다. `empty_origin_counterexample`의 빈 집합 둘은 같으며 서로소이고 아무 원소도 공유하지 않는다.
- `layer_matrix`에서 네 모형은 각각 기원·성질·관측·라벨 가운데 한 층의 일치만 깨뜨린다. `layers_nonimplications`는 임의의 다른 두 층 A, B를 받아 A는 같고 B는 다른 모형을 내므로 12개의 비함축 방향을 모두 채운다. `layer_control`은 어느 층도 바꾸지 않은 대조군이다. 같은 두 시험이 모든 허용 시험인 모형에서도, 비가시 성질이 있으면 관측 일치와 성질 일치는 갈린다.
- `faithful_recovers`는 지정 성질마다 소속과 동치인 시험·출력 쌍을 외부에서 보정하면, 관측 일치가 지정 성질의 점별 일치를 함축한다는 조건부 연결이다. `faithful_contrast`에서는 두 성질과 두 판독이 함께 갈리고, `faithful_agreement_contrast`에서는 지정 성질과 판독이 함께 일치한다. `calibrated_models_faithful` 및 `calibrated_layer_matrix`는 전체 성질 어휘를 보정해도 관측 일치→성질 일치 외의 층간 화살표 11개에는 여전히 반례가 있음을 보인다. 추가 시험은 실제 성질에 반응하지 않는 기기 차이나 맥락차를 담을 수 있다.
- `restrict`는 시험 영역의 포함에 따라 전칭을 제한하는 정의 검사다. `restrict_converse_counterexample`에서 `00`과 `01`은 첫 시험에서만 일치한다. `sample_counterexample`에서 `{0,1}`과 `{1,2}`는 표본 1을 공유하지만, 0과 2는 각 대상만 허용한다.
- `joint_counterexample`의 `{00,11}`과 `{01,10}`은 주변 집합이 모두 `{0,1}`이고, 공동 기록은 서로소이며 두 비트 기록 전체를 덮는다. `joint_sequential_realization`은 첫 판독을 자유롭게 받고 상태로 보존한 뒤 두 번째가 동일 또는 반대가 되는 실행으로 동일 궤적을 재현한다. 두 관측을 독립 투척으로 보는 해석은 이 증인에 들어 있지 않다.

## 원안 병목과 수정한 경계

`NaiveCapAt`은 레지스트리의 원안을 `|Y| < |O| → ∃ x z, ObsIndistAll obs x z ∧ ¬ EqOrig orig x z`로 고정한다. 단일 기원 해석에서도 첫 두 반례가 성립한다.

- `count_context_counterexample`은 세 단일 기원 대상의 `00, 01, 10`을, `count_relation_counterexample`은 한 좌표의 `{0}, {1}, {0,1}`을 준다. 각 모형의 출력 어휘는 2이고 전체 프로필은 3종이다.
- `count_unrealized_counterexample`의 기원 정렬에는 세 표지가 있지만 한 표지만 한 대상에서 실현된다. `count_concentrated_counterexample`에서는 같은 대상 하나가 세 표지를 모두 실현한다. 실현된 표지의 개수도 대표 대상의 수나 서로 다른 기원 집합 수를 대체하지 못한다.
- `pigeonhole`은 유한 색 배정에서 충돌을 찾는다. 충돌이 없으면 배정은 단사다. 첫 대표와 그 색을 제거해 같은 문제로 귀납한다. 색 제거는 해당 색 번호와 0을 맞바꾸고 남은 색 번호에서 1을 빼서 구현한다. `decExistsFin`은 유한 인덱스의 존재 여부를 머리에서 꼬리로 계산한다.
- `capacity`는 좌표별 기수의 곱이다. `encode`와 `decode`는 곱 범위에 혼합 기수 코드를 부여하고 복원한다. `encode_congr`는 점별 동일성이 같은 코드를 만든다는 뜻이다. `decode_encode`와 `encode_decode`는 각각 좌표와 코드의 두 왕복 법칙이다. `code_eq_iff`와 `decoded_digits_injective`는 코드 중복과 점별 일치의 대응을 양방향에서 확인한다.
- `representative_collision`에서 좌표 코드 일치가 해당 응답 집합 일치를 보장하고 서로 다른 대표들이 지정한 기원 조건을 만족하면, 대표 수가 곱을 넘을 때 같은 프로필의 두 대표가 나온다. 동일 객체의 중복 인덱스는 기원 조건을 충족할 수 없으므로 이기원 결론에 부당하게 세어지지 않는다.
- `cap_deterministic`, `cap_relational`, `cap_nonempty`는 각각 좌표별 `m_i`, `2^(m_i)`, `2^(m_i)-1`을 쓴다. 결정형은 전함수다. 관계형은 소속의 유한 비트표를 쓴다. 비공형은 각 좌표·대표에 가능한 응답이 있음을 받아 0 마스크를 뺀다. `relationBits_spec`, `cap_decidable_relation`, `cap_decidable_nonempty`는 소속 판정기가 주어진 명제값 관계에도 이 결과를 적용한다.
- `capacity_uniform`, `capacity_uniform_powers`는 균일 기수의 거듭제곱 공식을 보이고 각 `cap_*_uniform`은 `m^k`, `2^(mk)`, `(2^m-1)^k`를 직접 사용하는 판본이다. 좌표가 연동돼 실현 가능한 조합이 줄어드는 경우에는 이 곱을 상한으로 쓸 수 있다.
- `cap_distinct_origin`은 서로 다른 기원 집합의 충돌을 결론으로 얻는다. `cap_disjoint_origin`은 모든 대표의 기원 집합이 비어 있지 않고 서로 다른 대표의 기원이 쌍마다 서로소라고 가정한다. 이 가정은 이 비둘기집 증명에서 선택된 충돌 쌍의 기원이 서로소임을 이끌기 위한 충분조건이다. `singleton_pair`의 단사 단일 기원 배정도 이 조건을 보장한다. 모든 대표가 쌍마다 서로소여야 한다는 전역 필요성은 5순환이 반박한다. `distinct_root_choices_same_set`은 복합 집합 두 개에서 서로 다른 기원 표지를 골라도 집합이 같을 수 있음을 보인다.
- `sharp_deterministic`, `sharp_relational`, `sharp_nonempty`에서 코드별 대표의 프로필은 모두 다르다. `sharp_*_exhaustive`의 세 선언은 해당 모형에서 허용된 모든 좌표 조합을 실제 대표가 갖는다는 뜻이다. `singleton_sharp_origins`는 코드 하나에 다른 단일 뿌리 하나를 붙인다. 따라서 자유 부여에서는 `|R| = B`일 때 충돌을 피하고, 부등식의 엄격성이 필요하다.
- `capacity_no_tests`에서 좌표가 0개면 빈 프로필 하나다. `capacity_zero_digit`에서 기수 0 좌표가 있으면 코드가 없다. `empty_output_boundary`에서 출력 어휘가 빈 좌표는 관계형에서 빈 집합 하나를 남기고, 결정형·비공형에서는 곱을 0으로 만든다. `empty_coordinate_no_serial`은 그런 좌표에서 가능한 응답을 강제하면 대표를 하나도 둘 수 없음을 보인다.
- `over_capacity_control`은 모든 전제가 함께 실현되고 충돌하는 대조다. `dropping_distinct_origins`는 서로 다른 기원 집합 전제를 제거하면 이기원 결론이 사라짐을 보인다. `different_origins_do_not_force_disjoint`는 1개 프로필에 비공의 서로 다른 기원 집합 2개가 충돌해도, 공통 뿌리 때문에 서로소 충돌은 하나도 없는 모형이다. `different_origins_without_disjoint_edges`는 `{a}, {a,b}`와 상수 출력에서 이기원 충돌이 성립하되 `Edge`의 변이 0개임을 명시한다. `shared_origin_collision_counterexample`는 특정 쌍에서 같은 구분을 직접 제시한다. `dropping_seriality`는 `∅`와 `{0}`가 빈 행을 빼서 계산한 상한 1을 넘어도 충돌하지 않음을 보인다. 

## 색칠, 시험 선택 및 보정

- `Edge`의 변은 서로 다른 비공 기원 대상 중 서로소인 쌍이다. `color_forces_collision`과 `root_color_forces_collision`은 B색 적법 칠하기가 불가능하면 모든 B색 배정에 같은 색의 변이 있음을 증명한다. 유한 쌍 열거를 위해 변의 판정기가 필요하다. `profile_color_forces_collision`은 혼합 기수 프로필로 그 결론을 옮긴다.
- `free_coloring_iff`는 팔레트 색을 판독하는 결정적 시험을 자유롭게 구성할 수 있을 때 적법 색칠과 무충돌 관측 모형의 존재가 동치임을 보인다. `constrained_palette_counterexample`에서는 3색 팔레트가 있어도 장치를 한 색 출력으로 고정하면 충돌한다. 실제 허용 부여의 제약을 제거할 수 있을 때만 역방향이 성립한다.
- `cycle_nonempty`와 `cycle_clique_max_two`는 5순환의 모든 기원 집합이 비공이고 서로소 쌍은 있지만 서로소 삼중항은 없음을 보인다. `cycle_no_two_colors`는 `0–2–4–1–3–0`을 따라 색이 교대로 뒤집혀 마지막 변에서 모순이 남는다는 증명이다. `cycle_three_colors`의 대상 순서별 배정은 `0,1,1,2,0`이다. `cycle_two_profile_collision`은 임의의 이진 프로필 배정의 서로소 충돌로 옮긴다. 크기가 B보다 큰 쌍별 서로소 대표군은 B색으로 칠할 수 없는 클리크이므로 `cap_disjoint_origin`의 서로소 충돌 충분조건은 색칠 기준에 포함된다. 5순환에서는 `ω=2`지만 `χ=3`이다. 이 일반화의 범위는 서로소 충돌 특수판이다. 이기원 충돌의 프로필 곱 상한과 등호 예리함은 `THM-A-cap@1`의 별도 결과다. 제출안은 이 관계를 `THM-A-color@1`의 `interprets`로 기록한다.
- `deterministic_readings`는 결정적 판독값의 일치와 응답 관계 그래프의 외연 일치를 연결한다. `hitting_iff_recovers`는 기원이 다른 각 보정 쌍에 대해 선택한 시험 중 다른 값을 내는 시험이 있어야 하고, 그것으로 충분하다는 뜻이다. 보정 표본 안에서 달성한 결과다. `empty_separator_impossible`은 모든 시험에서 같은 값을 내는 이기원 쌍이 있으면 어느 선택도 복원할 수 없음을 보인다. `reached_lookup_unique`는 도달한 기록마다 양립 기원 집합이 존재하며 외연으로 유일하다는 관계형 조회 판본이다.
- `minimumTests`는 가능한 시험 마스크를 모두 열거하고, 모든 이기원 쌍을 가르는 후보 중 크기 최소를 반환한다. `testMask_spec`은 판정 가능한 시험 집합을 비트마스크로 옮기고, `count_tests_congr`는 외연 일치가 개수를 보존함을 보인다. `minimum_tests_optimal`은 전역 최소성, `minimum_tests_none`은 허용 시험 전체가 실패할 때에 한해 결과가 없음을 준다. 탐색 대상은 정적인 시험 부분집합이며 비용 가중치나 적응 순서를 최적화하지 않는다.
- `sample_minimum_tests`의 보정 표에는 두 유효 시험과 한 상수 시험이 있다. 여덟 부분집합 중 `{0,1}`과 `{0,1,2}`만 성공하고 최소는 `{0,1}`이다. `sample_search_result`에서 마스크 3은 이 집합을 뜻한다. `sample_removal_witnesses`에서 시험 0을 빼면 대상 0과 2가, 시험 1을 빼면 대상 0과 1이 다시 합쳐진다.
- `majority_recovers`는 `000`과 `111`을 외부에서 보정하고 반전 수가 1 이하일 때 다수결로 기원을 복원한다. `majority_label_origin`은 이 조건에서 같은 라벨이 같은 기원을 함축함을 보인다. `majority_two_errors`는 `000→110`과 `111→111`이 같은 라벨을 받음을 보인다. 더 강하게 `majority_radius_two_impossible`는 `110` 자체가 `000`에서 반전 2회, `111`에서 반전 1회로 나올 수 있으므로 어느 복호기도 두 기원을 항상 가르지 못한다고 증명한다.

## 경쟁 설명과 기원 해상도

- `MonoOriginOn`은 라벨 외연이 실현되며 하나의 공유 뿌리가 있음을, `HeteroOriginOn`은 그 외연에서 서로소 비공 기원 쌍이 있음을 뜻한다. `mono_excludes_hetero`는 두 가설의 양립 불가를 보인다. `mono_model`, `hetero_model`, `neither_model`은 `(참,거짓)`, `(거짓,참)`, `(거짓,거짓)`의 증인이다. `competing_one_label`은 그 외연을 실제로 한 라벨 관계에서 뽑는다. 미분류나 빈 라벨 외연에 기대지 않는다.
- `BoundedInterface`는 유한 대상 `Fin n`과 관측 관계 `obs`에 대해 `∃ b<n, ∃ f : Fin n → Fin b, ∃ read : I → Fin b → Y → Prop`로 양화한다. 그 뒤 모든 `i, x, y`에 대해 `obs i x y ↔ read i (f x) y`를 요구한다. `interface_fiber`는 상태 일치가 프로필 일치를 함축한다는 인수분해의 직접 귀결이다. `interface_model`은 2대상·1상태, `interface_nonconstant`는 3대상·2상태의 비상수 실현이다. `mono_with_interface`와 `hetero_with_interface`는 똑같은 1상태 장치를 단일 뿌리 및 서로소 기원 모형에 결합한다. `no_strict_interface`는 2대상을 전부 구별하는 관측에는 엄격히 더 작은 상태 공간이 없음을 보인다.
- **대안 의미론, 미검증.** 유한 장치 `(Z, f, read)`를 사전에 지정하고, 독립적으로 측정한 사상 `f`를 포함한 그 고정 장치에서 인수분해가 성립하는지 묻는 것은 별도의 가설이다. `interface_nonconstant`의 관측은 3대상에서 두 프로필을 가져 2상태를 존재 양화하면 인수분해된다. 사전 지정한 1상태 장치로는 두 프로필을 구별할 수 없으므로 같은 관측을 인수분해할 수 없다. 이 대조는 양화 범위의 차이를 설명하며, 고정 장치 판본의 일반 검증은 별도 과제로 둔다.
- `share_coarsens`는 같은 사상으로 기원 표지를 묶으면 공유가 보존된다는 증인 사상 정리다. `disj_reflects_coarsening`은 묶은 뒤에도 서로소면 처음에도 서로소라는 방향이다. `origin_resolution_counterexample`에서 두 대상의 부모는 2와 3으로 다르지만 양쪽의 두 단계 조상은 4다. 부모 표지 자체를 한 종류로 합치면 역시 공유가 나온다. 계보 거슬러 올라가기와 표지 사상은 서로 다른 해상도 변경이다.

## PI와 독립 Astra 인계

- 원안의 보편문은 반박하고, `THM-A-cap`은 실현 대표와 프로필 곱을 사용하는 별도 조건부 명제로 등록한다. `CE-A-count` 증인 자체의 인식 지위는 상대적으로 가능한 모형이고, 반박 판정의 대상은 `HYP-A-naive-cap`의 보편문이다.
- 신규 제안은 `THM-A-coarsen@1`, `CE-A-resolution@1`, `CE-A-picked-roots@1`, `THM-A-min-tests@1`, `THM-A-majority-radius@1`이다. 색칠은 기원 집합의 겹침 구조를, 최소 판독은 보정 표본의 쌍별 차이를 쓴다. 두 결과 모두 기원 정렬을 셌던 원안보다 가정과 결론을 구체화한다.
- `restrict`, `eqLayer_equivalence`, `interface_fiber`, 자유 팔레트의 색칠 대응은 정의나 표현을 확인하는 보조 결과다. 실질 결과는 비함축·잘못된 보편문에 대한 유한 반례, 상한과 등호 예리함, 5순환 경계, 전체 시험 부분집합 중 최소성, 반전 2회에서 모든 복호기의 실패다.
- 비교의 기원 표지와 조사 단위 식별자는 고정했다. 첫째와 둘째가 각각 같은 단일 뿌리를 갖는 모형과 서로소 단일 뿌리 모형은 공통 교집합 유무가 달라 기원명 치환으로 서로 동형이 될 수 없다. 관측 언어 자체를 바꿀 때에는 `tagged_profile_iff`처럼 양방향 비교를 명시해야 한다.
- 보정 범위 바깥의 대상, 확률 분포 및 적응형 시험의 식별은 미확인이다. 좌표 간 제약이 있는 장치에서는 자유 프로필 수를 실제 실현 수로 채택할 수 없다. 유한 그래프 충돌과 응답 동등성으로 네크로폴리스의 기원·설정이나 특정 행동의 성공을 판정할 수는 없다. 독립 Astra의 2차 감사에서 기존 209개 수학 선언이 재현 통과했다. 본 수정본은 A-1의 문장과 관계, A-2의 양화 범위를 반영했다.

## 재현과 공리 감사

아래 명령은 Lean 4.36.0, Lake 5.0.0-src+611c117에서 종료값 0을 반환했다. 공용 검사기는 저장소 루트 아래 `build/formal-logic`에 감사 파일을 생성한다. 쓰기 경계를 지키기 위해 `verify_isolated.py`가 공용 검사기를 그대로 복제하고 Track A 안에 임시 재현 루트를 만들어 그 루트에서 아래 명령을 실행했다. 원래 Lean 파일과 복제본의 바이트 지문을 대조했다. 공용 스크립트와 감사할 명제 목록은 실행 중 변경하지 않았다.

```text
python research/nature-god-anomaly/formal-logic/scripts/verify_lean.py --track track-a --clean
```

- `lake build`는 0, 선언 감사도 0이다. 공개 정리 104개를 포함해 210개 선언을 감사했다. 소스 금지 토큰 또는 전역 공리 선언, 선언 누락, 금지 공리 의존, `Classical.choice` 의존은 각각 0건이다.
- 무공리 77개, `propext`만 68개, `propext`와 `Quot.sound` 65개다. `axiom-summary.json`에 선언마다 목록과 의존 이유를 적었다. `CoreDependencies.lean`과 그 로그는 `Fin.cases`, `Nat.mod_add_div`, 명제 재작성과 목록 보조정리에서 명제 외연성이 전이되는 경로를 확인한다. 유한 존재 판정·목록 최소 선택 및 `omega`의 자연수 산술 확인에서 표준 몫 공리가 전이될 수 있다. 반면 직접 정의한 유한 존재 검사 `decExistsFin`에는 `Quot.sound`가 없다. `pigeonhole`의 삭제 귀납은 산술을 확인하는 `omega`를 사용한다. 유한 표의 `decide`와 시험 마스크 열거는 커널에서 검사되며 외부 오라클을 호출하지 않는다.
- 소스 지문은 `913f54dd1cb980748c2ccc67a091cde37277468af14e1cc18ae98d310b9ebf2c`다. 공용 검사 로그 SHA-256은 `50341ea561017cd25f8febae3daa161df9f0088d4f674be3560481b633377817`다. `evidence/verification-run.json`은 실제 실행 위치·명령·검사기 해시를, `lean-verification.json`은 도구체인·빌드와 감사 출력·소스별 해시를 담는다.
- Python 3.14로 10개 연구 증인의 의미를 표에서 다시 계산했고, Lean에 유한 관계의 참·거짓과 기수 경계 1,250개를 대조했다. 색칠은 2색 부여 32개와 3색 부여 243개를, 최소 시험은 보정 표본의 부분집합 8개를 전부 검사했다. 확률이나 더 큰 범위에 대한 경험적 추정은 하지 않았다. `check_witnesses.py`로 재현할 수 있으며, 생성된 검사 소스 및 결과는 `evidence/WitnessCrosscheck.lean`과 `evidence/witness-check.json`에 있다.

위 기록은 A-1·A-2 수정본에 대한 Sol A의 기계 검증이다. 독립 Astra의 209개 선언 재현 통과는 수정 전 판본의 결과다. 수정한 문장과 관계 및 추가 대조 정리 한 건의 독립 재검토는 남아 있다.
