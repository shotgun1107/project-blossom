import TrackA.Models
import TrackA.Capacity

namespace TrackA

abbrev SameReadings (read : I → R → Y) (S : I → Prop) (x z : R) :=
  ∀ i, S i → read i x = read i z
abbrev Hits (orig : R → O → Prop) (read : I → R → Y) (S : I → Prop) :=
  ∀ x z, ¬ EqOrig orig x z → ∃ i, S i ∧ read i x ≠ read i z
abbrev Recovers (orig : R → O → Prop) (read : I → R → Y) (S : I → Prop) :=
  ∀ x z, SameReadings read S x z → EqOrig orig x z

theorem deterministic_readings (read : I → R → Y) (S : TestDomain I) (x z : R) :
    SameReadings read S x z ↔ ObsIndistOn (fun i r y => read i r = y) S x z :=
  ⟨fun h i hi y => by change read i x = y ↔ read i z = y; rw [h i hi],
    fun h i hi => ((h i hi (read i x)).mp rfl).symm⟩

theorem hitting_iff_recovers (orig : R → O → Prop) (read : Fin k → R → Y)
    [DecidableEq Y] [∀ x z, Decidable (EqOrig orig x z)] (S : Fin k → Prop)
    [DecidablePred S] : Hits orig read S ↔ Recovers orig read S := by
  constructor
  · intro hit x z same
    by_cases o : EqOrig orig x z
    · exact o
    · obtain ⟨i, hi, ne⟩ := hit x z o
      exact False.elim (ne (same i hi))
  · intro rec x z ne
    letI : Decidable (∃ i, S i ∧ read i x ≠ read i z) := decExistsFin _ fun _ => inferInstance
    by_cases sep : ∃ i, S i ∧ read i x ≠ read i z
    · exact sep
    · apply False.elim
      apply ne
      apply rec
      intro i hi
      by_cases e : read i x = read i z
      · exact e
      · exact False.elim (sep ⟨i, hi, e⟩)

theorem empty_separator_impossible {orig : R → O → Prop} {read : I → R → Y} (ne : ¬ EqOrig orig x z)
    (blind : ∀ i, read i x = read i z) (S : I → Prop) : ¬ Recovers orig read S :=
  fun recover => ne (recover x z fun i _ => blind i)

/-- The graph of a well-defined origin lookup on reached records. -/
abbrev CompatibleOrigin (orig : R → O → Prop) (read : I → R → Y) (S : I → Prop)
    (record : I → Y) (value : O → Prop) :=
  ∃ x, (∀ i, S i → read i x = record i) ∧ ∀ o, value o ↔ orig x o

theorem reached_lookup_unique (orig : R → O → Prop) (read : I → R → Y) (S : I → Prop)
    (recover : Recovers orig read S) (record : I → Y)
    (reached : ∃ x, ∀ i, S i → read i x = record i) :
    (∃ value, CompatibleOrigin orig read S record value) ∧
    ∀ a b, CompatibleOrigin orig read S record a → CompatibleOrigin orig read S record b →
      ∀ o, a o ↔ b o := by
  obtain ⟨x, hx⟩ := reached
  refine ⟨⟨orig x, x, hx, fun _ => Iff.rfl⟩, ?_⟩
  rintro a b ⟨u, hu, au⟩ ⟨v, hv, bv⟩ o
  exact (au o).trans ((recover u v (fun i hi => (hu i hi).trans (hv i hi).symm) o).trans (bv o).symm)

abbrev sepRead (i x : Fin 3) : Fin 2 :=
  if (i = 0 ∧ x = 2) ∨ (i = 1 ∧ x = 1) then 1 else 0

abbrev sepSample : Fin 3 → Fin 3 → Prop := singletonOrig
abbrev selectedTests (i : Fin 3) : Prop := i = 0 ∨ i = 1

theorem sample_minimum_tests (S : Fin 3 → Prop) : Hits sepSample sepRead S ↔ S 0 ∧ S 1 := by
  have needsZero : ∀ i : Fin 3, sepRead i 0 ≠ sepRead i 2 → i = 0 := by decide
  have needsOne : ∀ i : Fin 3, sepRead i 0 ≠ sepRead i 1 → i = 1 := by decide
  constructor
  · intro hit
    obtain ⟨a, ha, da⟩ := hit 0 2 (by decide)
    obtain ⟨b, hb, db⟩ := hit 0 1 (by decide)
    exact ⟨needsZero a da ▸ ha, needsOne b db ▸ hb⟩
  · intro ⟨h0, h1⟩ x z ne
    have covered : Hits sepSample sepRead selectedTests := by decide
    obtain ⟨i, hi, diff⟩ := covered x z ne
    exact ⟨i, hi.elim (fun e => e.symm ▸ h0) (fun e => e.symm ▸ h1), diff⟩

theorem sample_removal_witnesses :
    Recovers sepSample sepRead selectedTests ∧
    (SameReadings sepRead (fun i => selectedTests i ∧ i ≠ 0) 0 2 ∧ ¬ EqOrig sepSample 0 2) ∧
    (SameReadings sepRead (fun i => selectedTests i ∧ i ≠ 1) 0 1 ∧ ¬ EqOrig sepSample 0 1) := by
  decide

abbrev wordBit (word : Fin 8) (i : Fin 3) : Fin 2 :=
  ⟨(word.val / 2 ^ i.val) % 2, Nat.mod_lt _ (by decide)⟩
abbrev correctWord (root : Fin 2) : Fin 8 := if root = 0 then 0 else 7
abbrev errors (root : Fin 2) (word : Fin 8) : Nat :=
  (if wordBit word 0 = wordBit (correctWord root) 0 then 0 else 1) +
  (if wordBit word 1 = wordBit (correctWord root) 1 then 0 else 1) +
  (if wordBit word 2 = wordBit (correctWord root) 2 then 0 else 1)
abbrev majority (word : Fin 8) : Fin 2 :=
  if (2 : Nat) ≤ errors 0 word then 1 else 0

theorem majority_recovers : ∀ root word, errors root word ≤ 1 → majority word = root := by decide

theorem majority_label_origin (hx : errors x a ≤ 1) (hz : errors z b ≤ 1)
    (label : majority a = majority b) : x = z :=
  (majority_recovers x a hx).symm.trans (label.trans (majority_recovers z b hz))

theorem majority_two_errors : errors 0 6 = 2 ∧ errors 1 7 = 0 ∧
    majority 6 = majority 7 ∧ (0 : Fin 2) ≠ 1 := by decide

/-- A decoder seeing only the word 110 cannot work for both roots at radius two. -/
theorem majority_radius_two_impossible :
    ¬ ∃ decodeWord : Fin 8 → Fin 2, ∀ root word, errors root word ≤ 2 → decodeWord word = root := by
  rintro ⟨decodeWord, good⟩
  exact (by decide : (0 : Fin 2) ≠ 1) ((good 0 6 (by decide)).symm.trans (good 1 6 (by decide)))

abbrev MaskTests (mask : Fin (2 ^ k)) (i : Fin k) : Prop := bitAt mask i = 1

def countTests (S : Fin k → Prop) [DecidablePred S] : Nat :=
  ((List.finRange k).filter (fun i => decide (S i))).length

theorem count_tests_congr (S T : Fin k → Prop) [DecidablePred S] [DecidablePred T]
    (same : ∀ i, S i ↔ T i) : countTests S = countTests T := by
  unfold countTests
  congr 1
  apply List.filter_congr
  intro i _
  by_cases h : S i
  · simp [h, (same i).mp h]
  · have ht : ¬ T i := fun t => h ((same i).mpr t)
    simp [h, ht]

private def hittingMasks (orig : Fin n → O → Prop) (read : Fin k → Fin n → Y)
    [DecidableEq Y] [∀ x z, Decidable (EqOrig orig x z)] : List (Fin (2 ^ k)) :=
  (List.finRange (2 ^ k)).filter (fun mask => decide (Hits orig read (MaskTests mask)))

def minimumTests (orig : Fin n → O → Prop) (read : Fin k → Fin n → Y)
    [DecidableEq Y] [∀ x z, Decidable (EqOrig orig x z)] : Option (Fin (2 ^ k)) :=
  (hittingMasks orig read).minOn? (fun mask => countTests (MaskTests mask))

theorem minimum_tests_optimal (orig : Fin n → O → Prop) (read : Fin k → Fin n → Y)
    [DecidableEq Y] [∀ x z, Decidable (EqOrig orig x z)]
    (mask : Fin (2 ^ k)) (out : minimumTests orig read = some mask) :
    Hits orig read (MaskTests mask) ∧
    ∀ (S : Fin k → Prop) [DecidablePred S], Hits orig read S →
      countTests (MaskTests mask) ≤ countTests S := by
  have member : mask ∈ hittingMasks orig read := List.minOn?_mem out
  refine ⟨of_decide_eq_true (List.mem_filter.mp member).2, ?_⟩
  intro S _ h
  have hmask : Hits orig read (MaskTests (testMask S)) := by
    intro x z ne
    obtain ⟨i, hi, hz⟩ := h x z ne
    exact ⟨i, (testMask_spec S i).mpr hi, hz⟩
  have mem : testMask S ∈ hittingMasks orig read :=
    List.mem_filter.mpr ⟨List.mem_finRange _, decide_eq_true hmask⟩
  have optimal := List.apply_get_minOn?_le_of_mem
    (f := fun v => countTests (MaskTests v)) mem
  have same : countTests (MaskTests (testMask S)) = countTests S :=
    count_tests_congr _ _ (testMask_spec S)
  unfold minimumTests at out
  simpa [out, same] using optimal

theorem minimum_tests_none (orig : Fin n → O → Prop) (read : Fin k → Fin n → Y)
    [DecidableEq Y] [∀ x z, Decidable (EqOrig orig x z)] :
    minimumTests orig read = none ↔ ¬ Hits orig read (fun _ => True) := by
  constructor
  · intro out all
    have hit : Hits orig read (MaskTests (testMask (fun _ : Fin k => True))) := by
      intro x z ne
      obtain ⟨i, _, h⟩ := all x z ne
      exact ⟨i, (testMask_spec _ i).mpr trivial, h⟩
    have mem : testMask (fun _ : Fin k => True) ∈ hittingMasks orig read :=
      List.mem_filter.mpr ⟨List.mem_finRange _, decide_eq_true hit⟩
    have someResult := List.isSome_minOn?_of_mem
      (f := fun v => countTests (MaskTests v)) mem
    change (minimumTests orig read).isSome = true at someResult
    rw [out] at someResult
    contradiction
  · intro blind
    cases e : minimumTests orig read with
    | none => rfl
    | some mask =>
      exact False.elim (blind fun x z ne =>
        let ⟨i, _, hi⟩ := (minimum_tests_optimal orig read mask e).1 x z ne
        ⟨i, trivial, hi⟩)

theorem sample_search_result : minimumTests sepSample sepRead = some 3 := by decide

end TrackA

