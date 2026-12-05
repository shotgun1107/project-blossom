import TrackA.Base

namespace TrackA

private def skipZero (a b : Nat) : Nat :=
  if b = a then 0 else if b = 0 then a else b

private theorem skipZero_lt {a b n : Nat} (ha : a < n) (hb : b < n) :
    skipZero a b < n := by unfold skipZero; split <;> (try split) <;> omega

private theorem skipZero_involutive (a b : Nat) : skipZero a (skipZero a b) = b := by
  by_cases ha : a = 0
  · subst a
    by_cases hb : b = 0 <;> simp [skipZero, hb]
  · by_cases h : b = a
    · subst b
      simp [skipZero, Ne.symm ha]
    · by_cases hb : b = 0
      · subst b
        simp [skipZero, Ne.symm ha]
      · simp [skipZero, h, hb]

private theorem fin_injective_le {n b : Nat} (f : Fin n → Fin b)
    (inj : ∀ x z, f x = f z → x = z) : n ≤ b := by
  induction n generalizing b with
  | zero => exact Nat.zero_le _
  | succ n ih =>
    cases b with
    | zero => exact (f 0).elim0
    | succ b =>
      let a := (f 0).val
      have positive (x : Fin n) : 0 < skipZero a (f x.succ).val := by
        have different : (f x.succ).val ≠ a := by
          intro h
          have h' := congrArg Fin.val (inj _ _ (Fin.ext h))
          change x.val + 1 = 0 at h'
          omega
        unfold skipZero
        split
        · contradiction
        · split <;> omega
      let g (x : Fin n) : Fin b :=
        ⟨skipZero a (f x.succ).val - 1, by
          have h : skipZero a (f x.succ).val < b + 1 :=
            skipZero_lt (f 0).isLt (f x.succ).isLt
          have := positive x
          omega⟩
      apply Nat.succ_le_succ
      apply ih g
      intro x z e
      have raw := congrArg Fin.val e
      change skipZero a (f x.succ).val - 1 = skipZero a (f z.succ).val - 1 at raw
      have hx := positive x
      have hz := positive z
      have swapped : skipZero a (f x.succ).val = skipZero a (f z.succ).val := by omega
      have restored := congrArg (skipZero a) swapped
      rw [skipZero_involutive, skipZero_involutive] at restored
      exact Fin.succ_inj.mp (inj _ _ (Fin.ext restored))

/-- Exhaustive existence by testing the head and then the remaining finite indices. -/
def decExistsFin : {n : Nat} → (p : Fin n → Prop) → (∀ i, Decidable (p i)) →
    Decidable (∃ i, p i)
  | 0, _, _ => isFalse fun ⟨i, _⟩ => i.elim0
  | _ + 1, p, test =>
    match test 0 with
    | isTrue h => isTrue ⟨0, h⟩
    | isFalse noHead =>
      match decExistsFin (fun i => p i.succ) (fun i => test i.succ) with
      | isTrue h => isTrue (by
        obtain ⟨i, hi⟩ := h
        exact ⟨i.succ, hi⟩)
      | isFalse noTail => isFalse fun ⟨i, h⟩ =>
        Fin.cases (motive := fun j => p j → False) noHead (fun j e => noTail ⟨j, e⟩) i h

/-- Constructive finite pigeonhole. Delete the first pigeon and its color in the injection case. -/
theorem pigeonhole {n b : Nat} (f : Fin n → Fin b) (h : b < n) :
    ∃ x z, x ≠ z ∧ f x = f z := by
  letI : Decidable (∃ x z, x ≠ z ∧ f x = f z) :=
    decExistsFin _ fun _ => decExistsFin _ fun _ => inferInstance
  by_cases hit : ∃ x z, x ≠ z ∧ f x = f z
  · exact hit
  · have inj : ∀ x z, f x = f z → x = z := by
      intro x z e
      by_cases same : x = z
      · exact same
      · exact False.elim (hit ⟨x, z, same, e⟩)
    exact False.elim (Nat.not_le_of_gt h (fin_injective_le f inj))

def capacity : {k : Nat} → (Fin k → Nat) → Nat
  | 0, _ => 1
  | _ + 1, sizes => sizes 0 * capacity (fun i => sizes i.succ)

private def pack {m n : Nat} (a : Fin m) (b : Fin n) : Fin (m * n) :=
  ⟨a.val + m * b.val, by
    have h := Nat.mul_le_mul_left m (Nat.succ_le_of_lt b.isLt)
    rw [Nat.mul_succ] at h
    have := a.isLt
    omega⟩

private theorem radix_pos {m n : Nat} (v : Fin (m * n)) : 0 < m := by
  by_cases h : m = 0
  · have impossible := v.isLt
    simp [h] at impossible
  · exact Nat.pos_of_ne_zero h

private def headDigit {m n : Nat} (v : Fin (m * n)) : Fin m :=
  ⟨v.val % m, Nat.mod_lt _ (radix_pos v)⟩

private def tailCode {m n : Nat} (v : Fin (m * n)) : Fin n :=
  ⟨v.val / m, (Nat.div_lt_iff_lt_mul (radix_pos v)).2
    (Nat.mul_comm m n ▸ v.isLt)⟩

private theorem head_pack (a : Fin m) (b : Fin n) : headDigit (pack a b) = a := by
  apply Fin.ext
  change (a.val + m * b.val) % m = a.val
  rw [Nat.add_mul_mod_self_left, Nat.mod_eq_of_lt a.isLt]

private theorem tail_pack (a : Fin m) (b : Fin n) : tailCode (pack a b) = b := by
  apply Fin.ext
  change (a.val + m * b.val) / m = b.val
  rw [Nat.add_mul_div_left _ _ (Nat.zero_lt_of_lt a.isLt), Nat.div_eq_of_lt a.isLt,
    Nat.zero_add]

private theorem pack_head_tail (v : Fin (m * n)) : pack (headDigit v) (tailCode v) = v :=
  Fin.ext (Nat.mod_add_div v.val m)

def encode : {k : Nat} → (sizes : Fin k → Nat) →
    ((i : Fin k) → Fin (sizes i)) → Fin (capacity sizes)
  | 0, _, _ => ⟨0, Nat.zero_lt_succ 0⟩
  | _ + 1, sizes, digits =>
    pack (digits 0) (encode (fun i => sizes i.succ) (fun i => digits i.succ))

def decode : {k : Nat} → (sizes : Fin k → Nat) →
    Fin (capacity sizes) → (i : Fin k) → Fin (sizes i)
  | 0, _, _ => fun i => i.elim0
  | _ + 1, sizes, v =>
    Fin.cases (headDigit v) (decode (fun i => sizes i.succ) (tailCode v))

theorem encode_congr (sizes : Fin k → Nat) {a b : (i : Fin k) → Fin (sizes i)}
    (h : ∀ i, a i = b i) : encode sizes a = encode sizes b := by
  induction k with
  | zero => rfl
  | succ k ih =>
    change pack (a 0) (encode _ _) = pack (b 0) (encode _ _)
    rw [h 0, ih _ fun i => h i.succ]

theorem decode_encode (sizes : Fin k → Nat) (digits : (i : Fin k) → Fin (sizes i))
    (i : Fin k) : decode sizes (encode sizes digits) i = digits i := by
  induction k with
  | zero => exact i.elim0
  | succ k ih =>
    refine Fin.cases ?_ (fun j => ?_) i
    · exact head_pack _ _
    · change decode _ (tailCode (pack _ _)) j = _
      rw [tail_pack]
      exact ih _ _ _

theorem encode_decode (sizes : Fin k → Nat) (v : Fin (capacity sizes)) :
    encode sizes (decode sizes v) = v := by
  induction k with
  | zero => exact Fin.ext (by have h := v.isLt; change v.val < 1 at h; change 0 = v.val; omega)
  | succ k ih =>
    change pack (headDigit v) (encode _ (decode _ (tailCode v))) = v
    rw [ih]
    exact pack_head_tail v

theorem code_eq_iff (sizes : Fin k → Nat) {a b : (i : Fin k) → Fin (sizes i)} :
    encode sizes a = encode sizes b ↔ ∀ i, a i = b i := by
  refine ⟨fun h i => ?_, encode_congr sizes⟩
  have e := congrArg (fun v => decode sizes v i) h
  rwa [decode_encode, decode_encode] at e

theorem decoded_digits_injective (sizes : Fin k → Nat) {a b : Fin (capacity sizes)}
    (h : ∀ i, decode sizes a i = decode sizes b i) : a = b := by
  have e := encode_congr sizes h
  rwa [encode_decode, encode_decode] at e

theorem capacity_uniform (k m : Nat) : capacity (fun _ : Fin k => m) = m ^ k := by
  induction k with
  | zero => rfl
  | succ k ih =>
    change m * capacity (fun _ : Fin k => m) = m ^ (k + 1)
    rw [ih, Nat.pow_succ, Nat.mul_comm]

theorem capacity_uniform_powers (k m : Nat) :
    capacity (fun _ : Fin k => 2 ^ m) = 2 ^ (m * k) := by
  rw [capacity_uniform, Nat.pow_mul]

theorem capacity_no_tests (sizes : Fin 0 → Nat) : capacity sizes = 1 := rfl

theorem capacity_zero_digit (sizes : Fin k → Nat) (i : Fin k) (h : sizes i = 0) :
    capacity sizes = 0 := by
  by_cases e : capacity sizes = 0
  · exact e
  · have impossible := (decode sizes ⟨0, Nat.pos_of_ne_zero e⟩ i).isLt
    simp [h] at impossible

end TrackA
