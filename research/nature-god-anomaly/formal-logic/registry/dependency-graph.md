# 명제 의존성 그래프 (자동 생성 — 수동 편집 금지)

- **Schema Version**: `1.0.0`
- **Updated At**: `2026-12-05T22:09:52+09:00`
- **Total Propositions**: `67`
- **By Kind**: `AX`=2, `CE`=23, `DEF`=9, `DES`=2, `HYP`=6, `OPEN`=4, `THM`=21
- **By Formal Status**: `finite_search`=1, `kernel_verified`=52, `planned`=11, `unverified`=3
- **By Review Status**: `independent_pass`=54, `unreviewed`=13
- **By Epistemic Class**: `author_choice`=4, `base_theory_necessary`=14, `conditional_on_extra_premises`=17, `open_question`=4, `refuted_universal_claim`=1, `relatively_possible_model`=27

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
```
