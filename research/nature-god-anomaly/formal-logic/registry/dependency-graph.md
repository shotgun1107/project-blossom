# 명제 의존성 그래프 (자동 생성 — 수동 편집 금지)

- **Schema Version**: `1.0.0`
- **Updated At**: `2026-12-06T00:22:33+09:00`
- **Total Propositions**: `110`
- **By Kind**: `AX`=2, `CE`=41, `DEF`=16, `DES`=3, `HYP`=10, `OPEN`=7, `THM`=31
- **By Formal Status**: `finite_search`=1, `kernel_verified`=91, `manual_draft`=2, `planned`=12, `unverified`=4
- **By Review Status**: `independent_pass`=96, `unreviewed`=14
- **By Epistemic Class**: `author_choice`=5, `base_theory_necessary`=21, `conditional_on_extra_premises`=27, `open_question`=7, `refuted_universal_claim`=2, `relatively_possible_model`=48

## 명제 목록 및 의존 관계

| ID@Rev | Kind | Owner | Formal Status | Review Status | Epistemic Class | Uses | Relations |
|---|---|---|---|---|---|---|---|
| `DEF-O-base@1` | `DEF` | Sol A | `kernel_verified` | `independent_pass` | `base_theory_necessary` | - | - |
| `DEF-O-profile@1` | `DEF` | Sol A | `kernel_verified` | `independent_pass` | `base_theory_necessary` | `DEF-O-base@1` | - |
| `DEF-L-event@1` | `DEF` | Track B | `kernel_verified` | `independent_pass` | `base_theory_necessary` | - | - |
| `DEF-L-law@1` | `DEF` | Track B | `kernel_verified` | `independent_pass` | `base_theory_necessary` | `DEF-L-event@1` | - |
| `DEF-C-action@1` | `DEF` | Track C | `planned` | `unreviewed` | `base_theory_necessary` | - | - |
| `DEF-L-fit@1` | `DEF` | Track B | `kernel_verified` | `independent_pass` | `base_theory_necessary` | `DEF-L-event@1`, `DEF-L-law@1` | - |
| `AX-O-serial@1` | `AX` | Track A / Author | `planned` | `unreviewed` | `author_choice` | `DEF-O-base@1` | - |
| `AX-D-reset@1` | `AX` | Track C / Track D / Author | `planned` | `unreviewed` | `author_choice` | `DEF-L-event@1` | - |
| `HYP-A-naive-cap@1` | `HYP` | Sol A | `kernel_verified` | `independent_pass` | `refuted_universal_claim` | `DEF-O-base@1`, `DEF-O-profile@1` | - |
| `CE-A-chain@1` | `CE` | Sol A | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-O-base@1` | - |
| `CE-A-layers@1` | `CE` | Sol A | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-O-base@1`, `DEF-O-profile@1` | - |
| `THM-A-restrict@1` | `THM` | Sol A | `kernel_verified` | `independent_pass` | `base_theory_necessary` | `DEF-O-base@1`, `DEF-O-profile@1` | - |
| `CE-A-count@1` | `CE` | Sol A | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-O-base@1`, `DEF-O-profile@1` | refutes: `HYP-A-naive-cap@1` |
| `THM-A-cap@1` | `THM` | Sol A | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-O-base@1`, `DEF-O-profile@1` | supersedes: `HYP-A-naive-cap@1` |
| `CE-A-joint@1` | `CE` | Sol A | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-O-base@1`, `DEF-O-profile@1` | - |
| `THM-A-sep@1` | `THM` | Sol A | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-O-base@1`, `DEF-O-profile@1` | - |
| `THM-A-color@1` | `THM` | Sol A | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-O-base@1`, `DEF-O-profile@1`, `THM-A-cap@1` | interprets: `THM-A-cap@1` |
| `HYP-A-mono@1` | `HYP` | Sol A | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-O-base@1` | competes_with: `HYP-A-hetero@1` |
| `HYP-A-hetero@1` | `HYP` | Sol A | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-O-base@1` | competes_with: `HYP-A-mono@1` |
| `HYP-A-interface@1` | `HYP` | Sol A | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-O-base@1`, `DEF-O-profile@1` | - |
| `CE-B-fit@1` | `CE` | Sol B | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-L-event@1`, `DEF-L-law@1`, `DEF-L-fit@1` | - |
| `HYP-L-fit@1` | `HYP` | Sol B | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-L-event@1`, `DEF-L-law@1`, `DEF-L-fit@1` | - |
| `CE-B-scope@1` | `CE` | Sol B | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-L-event@1`, `DEF-L-law@1`, `DEF-L-fit@1` | - |
| `THM-B-ext@1` | `THM` | Sol B | `kernel_verified` | `independent_pass` | `base_theory_necessary` | `DEF-L-law@1`, `DEF-L-fit@1` | - |
| `CE-B-int@1` | `CE` | Sol B | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-L-law@1`, `DEF-L-fit@1` | - |
| `HYP-B-hist@1` | `HYP` | Sol B | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-L-event@1`, `DEF-L-law@1` | - |
| `CE-B-branch@1` | `CE` | Sol B | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-L-event@1`, `DEF-L-law@1`, `HYP-B-hist@1` | refutes: `HYP-B-hist@1` |
| `OPEN-B-revise@1` | `OPEN` | Sol B / Track D | `planned` | `unreviewed` | `open_question` | `DEF-L-event@1`, `DEF-L-law@1`, `DEF-L-fit@1` | - |
| `THM-C-policy@1` | `THM` | Sol C | `planned` | `unreviewed` | `conditional_on_extra_premises` | `DEF-C-action@1` | - |
| `CE-C-policy@1` | `CE` | Sol C | `planned` | `unreviewed` | `relatively_possible_model` | `DEF-C-action@1`, `THM-C-policy@1` | - |
| `THM-C-refine@1` | `THM` | Sol C | `planned` | `unreviewed` | `conditional_on_extra_premises` | `DEF-C-action@1`, `THM-C-policy@1` | - |
| `CE-C-cost@1` | `CE` | Sol C | `planned` | `unreviewed` | `relatively_possible_model` | `DEF-C-action@1`, `THM-C-refine@1` | - |
| `OPEN-C-loop@1` | `OPEN` | Sol C (Phase 1 pilot) → Phase 2 | `planned` | `unreviewed` | `open_question` | `DEF-C-action@1`, `THM-C-policy@1`, `CE-C-cost@1` | - |
| `DES-C-scene@1` | `DES` | Author / Jipzzang | `planned` | `unreviewed` | `author_choice` | `DEF-C-action@1`, `THM-C-policy@1`, `CE-C-policy@1` | - |
| `THM-A-coarsen@1` | `THM` | Sol A | `kernel_verified` | `independent_pass` | `base_theory_necessary` | `DEF-O-base@1` | motivates: `CE-A-resolution@1` |
| `CE-A-resolution@1` | `CE` | Sol A | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-O-base@1`, `THM-A-coarsen@1` | - |
| `CE-A-picked-roots@1` | `CE` | Sol A | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-O-base@1`, `THM-A-cap@1` | - |
| `THM-A-min-tests@1` | `THM` | Sol A | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-O-base@1`, `DEF-O-profile@1`, `THM-A-sep@1` | - |
| `THM-A-majority-radius@1` | `THM` | Sol A | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-O-base@1`, `DEF-O-profile@1`, `THM-A-sep@1` | - |
| `OPEN-B-revise@2` | `OPEN` | Sol B / Track D | `unverified` | `independent_pass` | `open_question` | `DEF-L-event@1`, `DEF-L-law@1`, `DEF-L-fit@1`, `CE-B-diagnosis@1`, `THM-B-calibration@1` | supersedes: `OPEN-B-revise@1` |
| `THM-B-fit-cell-bound@1` | `THM` | Sol B | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-L-fit@1`, `CE-B-fit@1` | - |
| `THM-B-hist-factor@1` | `THM` | Sol B | `kernel_verified` | `independent_pass` | `base_theory_necessary` | `HYP-B-hist@1` | - |
| `CE-B-path@1` | `CE` | Sol B | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-L-law@1`, `THM-B-ext@1` | - |
| `THM-B-path-product@1` | `THM` | Sol B | `kernel_verified` | `independent_pass` | `base_theory_necessary` | `DEF-L-law@1`, `CE-B-path@1` | - |
| `CE-B-diagnosis@1` | `CE` | Sol B | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-L-fit@1` | - |
| `THM-B-calibration@1` | `THM` | Sol B | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `CE-B-diagnosis@1` | - |
| `CE-B-retrofit@1` | `CE` | Sol B | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-L-fit@1` | - |
| `THM-B-repair@1` | `THM` | Sol B | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `CE-B-retrofit@1` | - |
| `DEF-C-action@2` | `DEF` | Sol C | `kernel_verified` | `independent_pass` | `base_theory_necessary` | - | supersedes: `DEF-C-action@1` |
| `THM-C-policy@2` | `THM` | Sol C | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-C-action@2` | supersedes: `THM-C-policy@1` |
| `THM-C-finite@1` | `THM` | Sol C | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-C-action@2` | interprets: `THM-C-policy@2` |
| `CE-C-total-default@1` | `CE` | Sol C | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-C-action@2` | refutes: `THM-C-policy@1` |
| `CE-C-policy@2` | `CE` | Sol C | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-C-action@2`, `THM-C-finite@1` | supersedes: `CE-C-policy@1` |
| `THM-C-refine@2` | `THM` | Sol C | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-C-action@2` | supersedes: `THM-C-refine@1` |
| `CE-C-cost@2` | `CE` | Sol C | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-C-action@2`, `THM-C-refine@2` | supersedes: `CE-C-cost@1` |
| `THM-C-transport@1` | `THM` | Sol C | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-C-action@2` | - |
| `OPEN-C-loop@2` | `OPEN` | Sol C | `finite_search` | `independent_pass` | `open_question` | `DEF-C-action@2`, `CE-C-cost@2` | supersedes: `OPEN-C-loop@1` |
| `CE-C-budget@1` | `CE` | Sol C | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-C-action@2` | interprets: `OPEN-C-loop@2` |
| `CE-C-adaptive@1` | `CE` | Sol C | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-C-action@2` | interprets: `OPEN-C-loop@2` |
| `CE-C-goal@1` | `CE` | Sol C | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-C-action@2` | - |
| `THM-C-goal-monotone@1` | `THM` | Sol C | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-C-action@2` | - |
| `DEF-C-profile-record@1` | `DEF` | Sol C | `unverified` | `unreviewed` | `base_theory_necessary` | `DEF-C-action@2` | - |
| `CE-C-profile-joint@1` | `CE` | Sol C | `unverified` | `unreviewed` | `relatively_possible_model` | `DEF-C-profile-record@1` | - |
| `DES-C-scene@2` | `DES` | Author / Jipzzang | `planned` | `unreviewed` | `author_choice` | `THM-C-policy@2`, `CE-C-policy@2`, `CE-C-cost@2`, `CE-C-goal@1` | supersedes: `DES-C-scene@1` |
| `THM-C-transport-primitive@1` | `THM` | Sol C | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-C-action@2`, `THM-C-transport@1` | - |
| `DEF-C-profile-record@2` | `DEF` | Sol C | `kernel_verified` | `independent_pass` | `base_theory_necessary` | `DEF-C-action@2` | supersedes: `DEF-C-profile-record@1` |
| `CE-C-profile-joint@2` | `CE` | Sol C | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-C-profile-record@2` | supersedes: `CE-C-profile-joint@1` |
| `DEF-CD-trace@1` | `DEF` | Sol C · Sol D | `kernel_verified` | `independent_pass` | `base_theory_necessary` | `DEF-C-profile-record@2`, `DEF-C-action@2` | - |
| `DEF-D-utterance@1` | `DEF` | Sol D | `kernel_verified` | `independent_pass` | `base_theory_necessary` | `DEF-CD-trace@1` | - |
| `DEF-D-regime@1` | `DEF` | Sol D | `kernel_verified` | `independent_pass` | `base_theory_necessary` | `DEF-CD-trace@1`, `DEF-D-utterance@1`, `CE-B-int@1` | - |
| `HYP-D-form@1` | `HYP` | Sol D | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-D-regime@1` | competes_with: `HYP-D-direct@1` |
| `HYP-D-mediated@1` | `HYP` | Sol D | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-D-regime@1` | competes_with: `HYP-D-direct@1` |
| `HYP-D-direct@1` | `HYP` | Sol D | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-D-regime@1` | competes_with: `HYP-D-mediated@1` |
| `CE-D-channel@1` | `CE` | Sol D | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-D-regime@1`, `CE-B-int@1` | interprets: `CE-B-int@1` |
| `THM-D-one-test@1` | `THM` | Sol D | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-D-regime@1` | - |
| `CE-D-attribution@1` | `CE` | Sol D | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-D-utterance@1`, `DEF-CD-trace@1` | - |
| `OPEN-CD-revision@1` | `OPEN` | Sol C · Sol D | `unverified` | `independent_pass` | `open_question` | `DEF-D-utterance@1`, `DEF-D-regime@1`, `CE-B-diagnosis@1` | interprets: `OPEN-B-revise@2` |
| `DEF-C-restart@1` | `DEF` | Sol C | `kernel_verified` | `independent_pass` | `base_theory_necessary` | `DEF-CD-trace@1`, `DEF-C-action@2` | interprets: `AX-D-reset@1`; interprets: `OPEN-C-loop@2` |
| `THM-C-memory-policy@1` | `THM` | Sol C | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-C-restart@1`, `THM-C-finite@1` | - |
| `CE-C-memory-merge@1` | `CE` | Sol C | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-C-restart@1`, `CE-C-policy@2` | - |
| `CE-CD-cost-order@1` | `CE` | Sol C · Sol D | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-CD-trace@1`, `DEF-D-regime@1`, `CE-C-cost@2` | interprets: `OPEN-C-loop@2` |
| `THM-CD-path-transfer@1` | `THM` | Sol C · Sol D | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-CD-trace@1`, `DEF-C-restart@1`, `THM-C-transport-primitive@1` | interprets: `THM-C-transport-primitive@1` |
| `DEF-E-denote@1` | `DEF` | Sol E | `kernel_verified` | `independent_pass` | `base_theory_necessary` | `DEF-L-event@1` | - |
| `CE-E-ground@1` | `CE` | Sol E | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-E-denote@1` | - |
| `THM-E-same-ground@1` | `THM` | Sol E | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-E-denote@1` | - |
| `DEF-E-power@1` | `DEF` | Sol E | `kernel_verified` | `independent_pass` | `base_theory_necessary` | `DEF-E-denote@1` | - |
| `HYP-E-suff@1` | `HYP` | Sol E | `kernel_verified` | `independent_pass` | `refuted_universal_claim` | `DEF-E-power@1` | - |
| `CE-E-fork@1` | `CE` | Sol E | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-E-power@1`, `HYP-E-suff@1` | refutes: `HYP-E-suff@1`; interprets: `HYP-E-suff@1` |
| `THM-E-account@1` | `THM` | Sol E | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-E-power@1` | - |
| `DEF-D-convention@1` | `DEF` | Sol D | `kernel_verified` | `independent_pass` | `base_theory_necessary` | `DEF-D-regime@1`, `THM-A-coarsen@1` | - |
| `THM-D-invariant-tests@1` | `THM` | Sol D | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-D-convention@1` | - |
| `CE-D-nature-mask@1` | `CE` | Sol D | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-D-convention@1` | - |
| `OPEN-D-nature-use@1` | `OPEN` | Sol D | `manual_draft` | `independent_pass` | `open_question` | `DEF-D-convention@1` | - |
| `DES-CD-resolution@1` | `DES` | 작가 · 짚짱 검토 | `planned` | `unreviewed` | `author_choice` | - | interprets: `DES-C-scene@2` |
| `THM-C-key-compression@1` | `THM` | Sol C | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-C-restart@1` | - |
| `CE-C-hidden-clock@1` | `CE` | Sol C | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-C-restart@1`, `THM-C-memory-policy@1` | - |
| `CE-CD-shared-diagnosis@1` | `CE` | Sol C | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-CD-trace@1`, `DEF-D-regime@1` | motivates: `OPEN-CD-revision@1` |
| `CE-D-overlap@1` | `CE` | Sol D | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `THM-D-one-test@1` | motivates: `THM-D-one-test@1` |
| `CE-D-survivor-mask@1` | `CE` | Sol D | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-D-regime@1` | motivates: `OPEN-CD-revision@1` |
| `CE-D-diagnostic-alias@1` | `CE` | Sol D | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-D-regime@1`, `DEF-D-utterance@1` | motivates: `OPEN-CD-revision@1` |
| `THM-E-local-ground@1` | `THM` | Sol E | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-E-denote@1`, `THM-E-same-ground@1` | - |
| `CE-E-outside-readings@1` | `CE` | Sol E | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-E-denote@1`, `CE-E-ground@1` | - |
| `CE-E-ref-overlap@1` | `CE` | Sol E | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-E-denote@1` | - |
| `THM-E-four-runs@1` | `THM` | Sol E | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-E-power@1`, `CE-E-fork@1` | - |
| `CE-E-choice-outcome@1` | `CE` | Sol E | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-E-power@1`, `THM-E-account@1` | - |
| `CE-E-broader-account@1` | `CE` | Sol E | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-E-power@1`, `THM-E-account@1` | - |
| `CE-E-norms@1` | `CE` | Sol E | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-E-power@1`, `THM-E-account@1` | - |
| `OPEN-E-access@1` | `OPEN` | Sol E | `manual_draft` | `independent_pass` | `open_question` | `DEF-E-power@1`, `CE-E-broader-account@1` | - |
| `THM-D-cross-support@1` | `THM` | Sol D | `kernel_verified` | `independent_pass` | `conditional_on_extra_premises` | `DEF-D-convention@1` | motivates: `OPEN-D-nature-use@1` |
| `CE-D-restoration@1` | `CE` | Sol D | `kernel_verified` | `independent_pass` | `relatively_possible_model` | `DEF-D-convention@1`, `THM-D-invariant-tests@1` | motivates: `THM-D-invariant-tests@1` |

## 의존성 DAG (Mermaid)

```mermaid
flowchart TD
  DEF_O_base_1["DEF-O-base@1 (kernel_verified)"]
  DEF_O_profile_1["DEF-O-profile@1 (kernel_verified)"]
  DEF_L_event_1["DEF-L-event@1 (kernel_verified)"]
  DEF_L_law_1["DEF-L-law@1 (kernel_verified)"]
  DEF_C_action_1["DEF-C-action@1 (planned)"]
  DEF_L_fit_1["DEF-L-fit@1 (kernel_verified)"]
  AX_O_serial_1["AX-O-serial@1 (planned)"]
  AX_D_reset_1["AX-D-reset@1 (planned)"]
  HYP_A_naive_cap_1["HYP-A-naive-cap@1 (kernel_verified)"]
  CE_A_chain_1["CE-A-chain@1 (kernel_verified)"]
  CE_A_layers_1["CE-A-layers@1 (kernel_verified)"]
  THM_A_restrict_1["THM-A-restrict@1 (kernel_verified)"]
  CE_A_count_1["CE-A-count@1 (kernel_verified)"]
  THM_A_cap_1["THM-A-cap@1 (kernel_verified)"]
  CE_A_joint_1["CE-A-joint@1 (kernel_verified)"]
  THM_A_sep_1["THM-A-sep@1 (kernel_verified)"]
  THM_A_color_1["THM-A-color@1 (kernel_verified)"]
  HYP_A_mono_1["HYP-A-mono@1 (kernel_verified)"]
  HYP_A_hetero_1["HYP-A-hetero@1 (kernel_verified)"]
  HYP_A_interface_1["HYP-A-interface@1 (kernel_verified)"]
  CE_B_fit_1["CE-B-fit@1 (kernel_verified)"]
  HYP_L_fit_1["HYP-L-fit@1 (kernel_verified)"]
  CE_B_scope_1["CE-B-scope@1 (kernel_verified)"]
  THM_B_ext_1["THM-B-ext@1 (kernel_verified)"]
  CE_B_int_1["CE-B-int@1 (kernel_verified)"]
  HYP_B_hist_1["HYP-B-hist@1 (kernel_verified)"]
  CE_B_branch_1["CE-B-branch@1 (kernel_verified)"]
  OPEN_B_revise_1["OPEN-B-revise@1 (planned)"]
  THM_C_policy_1["THM-C-policy@1 (planned)"]
  CE_C_policy_1["CE-C-policy@1 (planned)"]
  THM_C_refine_1["THM-C-refine@1 (planned)"]
  CE_C_cost_1["CE-C-cost@1 (planned)"]
  OPEN_C_loop_1["OPEN-C-loop@1 (planned)"]
  DES_C_scene_1["DES-C-scene@1 (planned)"]
  THM_A_coarsen_1["THM-A-coarsen@1 (kernel_verified)"]
  CE_A_resolution_1["CE-A-resolution@1 (kernel_verified)"]
  CE_A_picked_roots_1["CE-A-picked-roots@1 (kernel_verified)"]
  THM_A_min_tests_1["THM-A-min-tests@1 (kernel_verified)"]
  THM_A_majority_radius_1["THM-A-majority-radius@1 (kernel_verified)"]
  OPEN_B_revise_2["OPEN-B-revise@2 (unverified)"]
  THM_B_fit_cell_bound_1["THM-B-fit-cell-bound@1 (kernel_verified)"]
  THM_B_hist_factor_1["THM-B-hist-factor@1 (kernel_verified)"]
  CE_B_path_1["CE-B-path@1 (kernel_verified)"]
  THM_B_path_product_1["THM-B-path-product@1 (kernel_verified)"]
  CE_B_diagnosis_1["CE-B-diagnosis@1 (kernel_verified)"]
  THM_B_calibration_1["THM-B-calibration@1 (kernel_verified)"]
  CE_B_retrofit_1["CE-B-retrofit@1 (kernel_verified)"]
  THM_B_repair_1["THM-B-repair@1 (kernel_verified)"]
  DEF_C_action_2["DEF-C-action@2 (kernel_verified)"]
  THM_C_policy_2["THM-C-policy@2 (kernel_verified)"]
  THM_C_finite_1["THM-C-finite@1 (kernel_verified)"]
  CE_C_total_default_1["CE-C-total-default@1 (kernel_verified)"]
  CE_C_policy_2["CE-C-policy@2 (kernel_verified)"]
  THM_C_refine_2["THM-C-refine@2 (kernel_verified)"]
  CE_C_cost_2["CE-C-cost@2 (kernel_verified)"]
  THM_C_transport_1["THM-C-transport@1 (kernel_verified)"]
  OPEN_C_loop_2["OPEN-C-loop@2 (finite_search)"]
  CE_C_budget_1["CE-C-budget@1 (kernel_verified)"]
  CE_C_adaptive_1["CE-C-adaptive@1 (kernel_verified)"]
  CE_C_goal_1["CE-C-goal@1 (kernel_verified)"]
  THM_C_goal_monotone_1["THM-C-goal-monotone@1 (kernel_verified)"]
  DEF_C_profile_record_1["DEF-C-profile-record@1 (unverified)"]
  CE_C_profile_joint_1["CE-C-profile-joint@1 (unverified)"]
  DES_C_scene_2["DES-C-scene@2 (planned)"]
  THM_C_transport_primitive_1["THM-C-transport-primitive@1 (kernel_verified)"]
  DEF_C_profile_record_2["DEF-C-profile-record@2 (kernel_verified)"]
  CE_C_profile_joint_2["CE-C-profile-joint@2 (kernel_verified)"]
  DEF_CD_trace_1["DEF-CD-trace@1 (kernel_verified)"]
  DEF_D_utterance_1["DEF-D-utterance@1 (kernel_verified)"]
  DEF_D_regime_1["DEF-D-regime@1 (kernel_verified)"]
  HYP_D_form_1["HYP-D-form@1 (kernel_verified)"]
  HYP_D_mediated_1["HYP-D-mediated@1 (kernel_verified)"]
  HYP_D_direct_1["HYP-D-direct@1 (kernel_verified)"]
  CE_D_channel_1["CE-D-channel@1 (kernel_verified)"]
  THM_D_one_test_1["THM-D-one-test@1 (kernel_verified)"]
  CE_D_attribution_1["CE-D-attribution@1 (kernel_verified)"]
  OPEN_CD_revision_1["OPEN-CD-revision@1 (unverified)"]
  DEF_C_restart_1["DEF-C-restart@1 (kernel_verified)"]
  THM_C_memory_policy_1["THM-C-memory-policy@1 (kernel_verified)"]
  CE_C_memory_merge_1["CE-C-memory-merge@1 (kernel_verified)"]
  CE_CD_cost_order_1["CE-CD-cost-order@1 (kernel_verified)"]
  THM_CD_path_transfer_1["THM-CD-path-transfer@1 (kernel_verified)"]
  DEF_E_denote_1["DEF-E-denote@1 (kernel_verified)"]
  CE_E_ground_1["CE-E-ground@1 (kernel_verified)"]
  THM_E_same_ground_1["THM-E-same-ground@1 (kernel_verified)"]
  DEF_E_power_1["DEF-E-power@1 (kernel_verified)"]
  HYP_E_suff_1["HYP-E-suff@1 (kernel_verified)"]
  CE_E_fork_1["CE-E-fork@1 (kernel_verified)"]
  THM_E_account_1["THM-E-account@1 (kernel_verified)"]
  DEF_D_convention_1["DEF-D-convention@1 (kernel_verified)"]
  THM_D_invariant_tests_1["THM-D-invariant-tests@1 (kernel_verified)"]
  CE_D_nature_mask_1["CE-D-nature-mask@1 (kernel_verified)"]
  OPEN_D_nature_use_1["OPEN-D-nature-use@1 (manual_draft)"]
  DES_CD_resolution_1["DES-CD-resolution@1 (planned)"]
  THM_C_key_compression_1["THM-C-key-compression@1 (kernel_verified)"]
  CE_C_hidden_clock_1["CE-C-hidden-clock@1 (kernel_verified)"]
  CE_CD_shared_diagnosis_1["CE-CD-shared-diagnosis@1 (kernel_verified)"]
  CE_D_overlap_1["CE-D-overlap@1 (kernel_verified)"]
  CE_D_survivor_mask_1["CE-D-survivor-mask@1 (kernel_verified)"]
  CE_D_diagnostic_alias_1["CE-D-diagnostic-alias@1 (kernel_verified)"]
  THM_E_local_ground_1["THM-E-local-ground@1 (kernel_verified)"]
  CE_E_outside_readings_1["CE-E-outside-readings@1 (kernel_verified)"]
  CE_E_ref_overlap_1["CE-E-ref-overlap@1 (kernel_verified)"]
  THM_E_four_runs_1["THM-E-four-runs@1 (kernel_verified)"]
  CE_E_choice_outcome_1["CE-E-choice-outcome@1 (kernel_verified)"]
  CE_E_broader_account_1["CE-E-broader-account@1 (kernel_verified)"]
  CE_E_norms_1["CE-E-norms@1 (kernel_verified)"]
  OPEN_E_access_1["OPEN-E-access@1 (manual_draft)"]
  THM_D_cross_support_1["THM-D-cross-support@1 (kernel_verified)"]
  CE_D_restoration_1["CE-D-restoration@1 (kernel_verified)"]
  DEF_O_base_1 --> DEF_O_profile_1
  DEF_L_event_1 --> DEF_L_law_1
  DEF_L_event_1 --> DEF_L_fit_1
  DEF_L_law_1 --> DEF_L_fit_1
  DEF_O_base_1 --> AX_O_serial_1
  DEF_L_event_1 --> AX_D_reset_1
  DEF_O_base_1 --> HYP_A_naive_cap_1
  DEF_O_profile_1 --> HYP_A_naive_cap_1
  DEF_O_base_1 --> CE_A_chain_1
  DEF_O_base_1 --> CE_A_layers_1
  DEF_O_profile_1 --> CE_A_layers_1
  DEF_O_base_1 --> THM_A_restrict_1
  DEF_O_profile_1 --> THM_A_restrict_1
  DEF_O_base_1 --> CE_A_count_1
  DEF_O_profile_1 --> CE_A_count_1
  CE_A_count_1 -. refutes .-> HYP_A_naive_cap_1
  DEF_O_base_1 --> THM_A_cap_1
  DEF_O_profile_1 --> THM_A_cap_1
  THM_A_cap_1 -. supersedes .-> HYP_A_naive_cap_1
  DEF_O_base_1 --> CE_A_joint_1
  DEF_O_profile_1 --> CE_A_joint_1
  DEF_O_base_1 --> THM_A_sep_1
  DEF_O_profile_1 --> THM_A_sep_1
  DEF_O_base_1 --> THM_A_color_1
  DEF_O_profile_1 --> THM_A_color_1
  THM_A_cap_1 --> THM_A_color_1
  THM_A_color_1 -. interprets .-> THM_A_cap_1
  DEF_O_base_1 --> HYP_A_mono_1
  HYP_A_mono_1 -. competes_with .-> HYP_A_hetero_1
  DEF_O_base_1 --> HYP_A_hetero_1
  HYP_A_hetero_1 -. competes_with .-> HYP_A_mono_1
  DEF_O_base_1 --> HYP_A_interface_1
  DEF_O_profile_1 --> HYP_A_interface_1
  DEF_L_event_1 --> CE_B_fit_1
  DEF_L_law_1 --> CE_B_fit_1
  DEF_L_fit_1 --> CE_B_fit_1
  DEF_L_event_1 --> HYP_L_fit_1
  DEF_L_law_1 --> HYP_L_fit_1
  DEF_L_fit_1 --> HYP_L_fit_1
  DEF_L_event_1 --> CE_B_scope_1
  DEF_L_law_1 --> CE_B_scope_1
  DEF_L_fit_1 --> CE_B_scope_1
  DEF_L_law_1 --> THM_B_ext_1
  DEF_L_fit_1 --> THM_B_ext_1
  DEF_L_law_1 --> CE_B_int_1
  DEF_L_fit_1 --> CE_B_int_1
  DEF_L_event_1 --> HYP_B_hist_1
  DEF_L_law_1 --> HYP_B_hist_1
  DEF_L_event_1 --> CE_B_branch_1
  DEF_L_law_1 --> CE_B_branch_1
  HYP_B_hist_1 --> CE_B_branch_1
  CE_B_branch_1 -. refutes .-> HYP_B_hist_1
  DEF_L_event_1 --> OPEN_B_revise_1
  DEF_L_law_1 --> OPEN_B_revise_1
  DEF_L_fit_1 --> OPEN_B_revise_1
  DEF_C_action_1 --> THM_C_policy_1
  DEF_C_action_1 --> CE_C_policy_1
  THM_C_policy_1 --> CE_C_policy_1
  DEF_C_action_1 --> THM_C_refine_1
  THM_C_policy_1 --> THM_C_refine_1
  DEF_C_action_1 --> CE_C_cost_1
  THM_C_refine_1 --> CE_C_cost_1
  DEF_C_action_1 --> OPEN_C_loop_1
  THM_C_policy_1 --> OPEN_C_loop_1
  CE_C_cost_1 --> OPEN_C_loop_1
  DEF_C_action_1 --> DES_C_scene_1
  THM_C_policy_1 --> DES_C_scene_1
  CE_C_policy_1 --> DES_C_scene_1
  DEF_O_base_1 --> THM_A_coarsen_1
  THM_A_coarsen_1 -. motivates .-> CE_A_resolution_1
  DEF_O_base_1 --> CE_A_resolution_1
  THM_A_coarsen_1 --> CE_A_resolution_1
  DEF_O_base_1 --> CE_A_picked_roots_1
  THM_A_cap_1 --> CE_A_picked_roots_1
  DEF_O_base_1 --> THM_A_min_tests_1
  DEF_O_profile_1 --> THM_A_min_tests_1
  THM_A_sep_1 --> THM_A_min_tests_1
  DEF_O_base_1 --> THM_A_majority_radius_1
  DEF_O_profile_1 --> THM_A_majority_radius_1
  THM_A_sep_1 --> THM_A_majority_radius_1
  DEF_L_event_1 --> OPEN_B_revise_2
  DEF_L_law_1 --> OPEN_B_revise_2
  DEF_L_fit_1 --> OPEN_B_revise_2
  CE_B_diagnosis_1 --> OPEN_B_revise_2
  THM_B_calibration_1 --> OPEN_B_revise_2
  OPEN_B_revise_2 -. supersedes .-> OPEN_B_revise_1
  DEF_L_fit_1 --> THM_B_fit_cell_bound_1
  CE_B_fit_1 --> THM_B_fit_cell_bound_1
  HYP_B_hist_1 --> THM_B_hist_factor_1
  DEF_L_law_1 --> CE_B_path_1
  THM_B_ext_1 --> CE_B_path_1
  DEF_L_law_1 --> THM_B_path_product_1
  CE_B_path_1 --> THM_B_path_product_1
  DEF_L_fit_1 --> CE_B_diagnosis_1
  CE_B_diagnosis_1 --> THM_B_calibration_1
  DEF_L_fit_1 --> CE_B_retrofit_1
  CE_B_retrofit_1 --> THM_B_repair_1
  DEF_C_action_2 -. supersedes .-> DEF_C_action_1
  DEF_C_action_2 --> THM_C_policy_2
  THM_C_policy_2 -. supersedes .-> THM_C_policy_1
  DEF_C_action_2 --> THM_C_finite_1
  THM_C_finite_1 -. interprets .-> THM_C_policy_2
  DEF_C_action_2 --> CE_C_total_default_1
  CE_C_total_default_1 -. refutes .-> THM_C_policy_1
  DEF_C_action_2 --> CE_C_policy_2
  THM_C_finite_1 --> CE_C_policy_2
  CE_C_policy_2 -. supersedes .-> CE_C_policy_1
  DEF_C_action_2 --> THM_C_refine_2
  THM_C_refine_2 -. supersedes .-> THM_C_refine_1
  DEF_C_action_2 --> CE_C_cost_2
  THM_C_refine_2 --> CE_C_cost_2
  CE_C_cost_2 -. supersedes .-> CE_C_cost_1
  DEF_C_action_2 --> THM_C_transport_1
  DEF_C_action_2 --> OPEN_C_loop_2
  CE_C_cost_2 --> OPEN_C_loop_2
  OPEN_C_loop_2 -. supersedes .-> OPEN_C_loop_1
  DEF_C_action_2 --> CE_C_budget_1
  CE_C_budget_1 -. interprets .-> OPEN_C_loop_2
  DEF_C_action_2 --> CE_C_adaptive_1
  CE_C_adaptive_1 -. interprets .-> OPEN_C_loop_2
  DEF_C_action_2 --> CE_C_goal_1
  DEF_C_action_2 --> THM_C_goal_monotone_1
  DEF_C_action_2 --> DEF_C_profile_record_1
  DEF_C_profile_record_1 --> CE_C_profile_joint_1
  THM_C_policy_2 --> DES_C_scene_2
  CE_C_policy_2 --> DES_C_scene_2
  CE_C_cost_2 --> DES_C_scene_2
  CE_C_goal_1 --> DES_C_scene_2
  DES_C_scene_2 -. supersedes .-> DES_C_scene_1
  DEF_C_action_2 --> THM_C_transport_primitive_1
  THM_C_transport_1 --> THM_C_transport_primitive_1
  DEF_C_action_2 --> DEF_C_profile_record_2
  DEF_C_profile_record_2 -. supersedes .-> DEF_C_profile_record_1
  DEF_C_profile_record_2 --> CE_C_profile_joint_2
  CE_C_profile_joint_2 -. supersedes .-> CE_C_profile_joint_1
  DEF_C_profile_record_2 --> DEF_CD_trace_1
  DEF_C_action_2 --> DEF_CD_trace_1
  DEF_CD_trace_1 --> DEF_D_utterance_1
  DEF_CD_trace_1 --> DEF_D_regime_1
  DEF_D_utterance_1 --> DEF_D_regime_1
  CE_B_int_1 --> DEF_D_regime_1
  DEF_D_regime_1 --> HYP_D_form_1
  HYP_D_form_1 -. competes_with .-> HYP_D_direct_1
  DEF_D_regime_1 --> HYP_D_mediated_1
  HYP_D_mediated_1 -. competes_with .-> HYP_D_direct_1
  DEF_D_regime_1 --> HYP_D_direct_1
  HYP_D_direct_1 -. competes_with .-> HYP_D_mediated_1
  DEF_D_regime_1 --> CE_D_channel_1
  CE_B_int_1 --> CE_D_channel_1
  CE_D_channel_1 -. interprets .-> CE_B_int_1
  DEF_D_regime_1 --> THM_D_one_test_1
  DEF_D_utterance_1 --> CE_D_attribution_1
  DEF_CD_trace_1 --> CE_D_attribution_1
  DEF_D_utterance_1 --> OPEN_CD_revision_1
  DEF_D_regime_1 --> OPEN_CD_revision_1
  CE_B_diagnosis_1 --> OPEN_CD_revision_1
  OPEN_CD_revision_1 -. interprets .-> OPEN_B_revise_2
  DEF_CD_trace_1 --> DEF_C_restart_1
  DEF_C_action_2 --> DEF_C_restart_1
  DEF_C_restart_1 -. interprets .-> AX_D_reset_1
  DEF_C_restart_1 -. interprets .-> OPEN_C_loop_2
  DEF_C_restart_1 --> THM_C_memory_policy_1
  THM_C_finite_1 --> THM_C_memory_policy_1
  DEF_C_restart_1 --> CE_C_memory_merge_1
  CE_C_policy_2 --> CE_C_memory_merge_1
  DEF_CD_trace_1 --> CE_CD_cost_order_1
  DEF_D_regime_1 --> CE_CD_cost_order_1
  CE_C_cost_2 --> CE_CD_cost_order_1
  CE_CD_cost_order_1 -. interprets .-> OPEN_C_loop_2
  DEF_CD_trace_1 --> THM_CD_path_transfer_1
  DEF_C_restart_1 --> THM_CD_path_transfer_1
  THM_C_transport_primitive_1 --> THM_CD_path_transfer_1
  THM_CD_path_transfer_1 -. interprets .-> THM_C_transport_primitive_1
  DEF_L_event_1 --> DEF_E_denote_1
  DEF_E_denote_1 --> CE_E_ground_1
  DEF_E_denote_1 --> THM_E_same_ground_1
  DEF_E_denote_1 --> DEF_E_power_1
  DEF_E_power_1 --> HYP_E_suff_1
  DEF_E_power_1 --> CE_E_fork_1
  HYP_E_suff_1 --> CE_E_fork_1
  CE_E_fork_1 -. refutes .-> HYP_E_suff_1
  CE_E_fork_1 -. interprets .-> HYP_E_suff_1
  DEF_E_power_1 --> THM_E_account_1
  DEF_D_regime_1 --> DEF_D_convention_1
  THM_A_coarsen_1 --> DEF_D_convention_1
  DEF_D_convention_1 --> THM_D_invariant_tests_1
  DEF_D_convention_1 --> CE_D_nature_mask_1
  DEF_D_convention_1 --> OPEN_D_nature_use_1
  DES_CD_resolution_1 -. interprets .-> DES_C_scene_2
  DEF_C_restart_1 --> THM_C_key_compression_1
  DEF_C_restart_1 --> CE_C_hidden_clock_1
  THM_C_memory_policy_1 --> CE_C_hidden_clock_1
  DEF_CD_trace_1 --> CE_CD_shared_diagnosis_1
  DEF_D_regime_1 --> CE_CD_shared_diagnosis_1
  CE_CD_shared_diagnosis_1 -. motivates .-> OPEN_CD_revision_1
  THM_D_one_test_1 --> CE_D_overlap_1
  CE_D_overlap_1 -. motivates .-> THM_D_one_test_1
  DEF_D_regime_1 --> CE_D_survivor_mask_1
  CE_D_survivor_mask_1 -. motivates .-> OPEN_CD_revision_1
  DEF_D_regime_1 --> CE_D_diagnostic_alias_1
  DEF_D_utterance_1 --> CE_D_diagnostic_alias_1
  CE_D_diagnostic_alias_1 -. motivates .-> OPEN_CD_revision_1
  DEF_E_denote_1 --> THM_E_local_ground_1
  THM_E_same_ground_1 --> THM_E_local_ground_1
  DEF_E_denote_1 --> CE_E_outside_readings_1
  CE_E_ground_1 --> CE_E_outside_readings_1
  DEF_E_denote_1 --> CE_E_ref_overlap_1
  DEF_E_power_1 --> THM_E_four_runs_1
  CE_E_fork_1 --> THM_E_four_runs_1
  DEF_E_power_1 --> CE_E_choice_outcome_1
  THM_E_account_1 --> CE_E_choice_outcome_1
  DEF_E_power_1 --> CE_E_broader_account_1
  THM_E_account_1 --> CE_E_broader_account_1
  DEF_E_power_1 --> CE_E_norms_1
  THM_E_account_1 --> CE_E_norms_1
  DEF_E_power_1 --> OPEN_E_access_1
  CE_E_broader_account_1 --> OPEN_E_access_1
  DEF_D_convention_1 --> THM_D_cross_support_1
  THM_D_cross_support_1 -. motivates .-> OPEN_D_nature_use_1
  DEF_D_convention_1 --> CE_D_restoration_1
  THM_D_invariant_tests_1 --> CE_D_restoration_1
  CE_D_restoration_1 -. motivates .-> THM_D_invariant_tests_1
```
