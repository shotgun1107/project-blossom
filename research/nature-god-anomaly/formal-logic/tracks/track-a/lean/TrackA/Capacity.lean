import TrackA.Finite

namespace TrackA

variable {k : Nat} {m : Fin k → Nat}

abbrev ResponseEq (obs : (i : Fin k) → R → Fin (m i) → Prop) (x z : R) :=
  ∀ i y, obs i x y ↔ obs i z y

/-- A representative can be an object, or an index into a chosen list of objects. -/
abbrev Collision (obs : (i : Fin k) → R → Fin (m i) → Prop) (claim : R → R → Prop) :=
  ∃ x z, x ≠ z ∧ ResponseEq obs x z ∧ claim x z

theorem representative_collision (radix : Fin k → Nat)
    (obs : (i : Fin k) → Fin n → Fin (m i) → Prop) (claim : Fin n → Fin n → Prop)
    (digits : (i : Fin k) → Fin n → Fin (radix i))
    (sound : ∀ i x z, digits i x = digits i z → ∀ y, obs i x y ↔ obs i z y)
    (distinct : ∀ x z, x ≠ z → claim x z) (large : capacity radix < n) :
    Collision obs claim := by
  obtain ⟨x, z, ne, eq⟩ := pigeonhole (fun x => encode radix fun i => digits i x) large
  exact ⟨x, z, ne, fun i => sound i x z (code_eq_iff radix |>.mp eq i), distinct x z ne⟩

abbrev GraphObs (out : (i : Fin k) → R → Fin (m i)) (i : Fin k) (x : R) (y : Fin (m i)) :=
  out i x = y

theorem cap_deterministic (out : (i : Fin k) → Fin n → Fin (m i)) (claim : Fin n → Fin n → Prop)
    (distinct : ∀ x z, x ≠ z → claim x z) (large : capacity m < n) :
    Collision (GraphObs out) claim :=
  representative_collision m (GraphObs out) claim out
    (fun i x z e y => by change out i x = y ↔ out i z = y; rw [e]) distinct large

private def bitRank {m : Nat} (bits : Fin m → Fin 2) : Fin (2 ^ m) :=
  (encode (fun _ : Fin m => 2) bits).cast (capacity_uniform m 2)

def bitAt {m : Nat} (rank : Fin (2 ^ m)) (i : Fin m) : Fin 2 :=
  decode (fun _ : Fin m => 2) (rank.cast (capacity_uniform m 2).symm) i

private theorem bitAt_rank {m : Nat} (bits : Fin m → Fin 2) (i : Fin m) :
    bitAt (bitRank bits) i = bits i := decode_encode _ bits i

private theorem rank_bitAt {m : Nat} (rank : Fin (2 ^ m)) : bitRank (bitAt rank) = rank := by
  apply Fin.ext
  change (encode (fun _ : Fin m => 2) (decode _ (rank.cast _))).val = rank.val
  rw [encode_decode]
  rfl

private theorem bitRank_congr {m : Nat} {a b : Fin m → Fin 2} (h : ∀ i, a i = b i) :
    bitRank a = bitRank b :=
  congrArg (fun v => v.cast (capacity_uniform m 2)) (encode_congr (fun _ => 2) h)

private theorem bit_one_iff_eq {a b : Fin 2} (h : a = 1 ↔ b = 1) : a = b := by
  have all : ∀ a b : Fin 2, (a = 1 ↔ b = 1) → a = b := by decide
  exact all a b h

private def zeroMask (m : Nat) : Fin (2 ^ m) := ⟨0, Nat.pow_pos (by decide)⟩

private theorem zero_rank (m : Nat) : bitRank (fun _ : Fin m => 0) = zeroMask m := by
  have zeroEncode (k : Nat) : (encode (fun _ : Fin k => 2) (fun _ => 0)).val = 0 := by
    induction k with
    | zero => rfl
    | succ k ih =>
      change 0 + 2 * (encode (fun _ : Fin k => 2) fun _ => 0).val = 0
      rw [ih]
  exact Fin.ext (zeroEncode m)

private theorem zero_bit {m : Nat} (i : Fin m) : bitAt (zeroMask m) i = 0 := by
  rw [← zero_rank, bitAt_rank]

private theorem nonzero_rank {m : Nat} (bits : Fin m → Fin 2) (nonempty : ∃ i, bits i = 1) :
    0 < (bitRank bits).val := by
  obtain ⟨i, hi⟩ := nonempty
  apply Nat.pos_of_ne_zero
  intro h
  have e : bitRank bits = zeroMask m := Fin.ext h
  have ez := congrArg (fun v => bitAt v i) e
  rw [bitAt_rank, zero_bit, hi] at ez
  exact (by decide : (1 : Fin 2) ≠ 0) ez

private def eraseZero {m : Nat} (v : Fin (2 ^ m)) (hpos : 0 < v.val) : Fin (2 ^ m - 1) :=
  ⟨v.val - 1, by have h := v.isLt; omega⟩

/-- The shift matches the nonempty masks with ranks starting at zero. -/
def nonemptyMask {m : Nat} (v : Fin (2 ^ m - 1)) : Fin (2 ^ m) :=
  ⟨v.val + 1, by have h := v.isLt; omega⟩

private theorem restore_nonzero {m : Nat} (v : Fin (2 ^ m)) (h : 0 < v.val) :
    nonemptyMask (eraseZero v h) = v := Fin.ext (by change v.val - 1 + 1 = v.val; omega)

private theorem mask_nonempty {m : Nat} (v : Fin (2 ^ m - 1)) : ∃ i, bitAt (nonemptyMask v) i = 1 := by
  letI : Decidable (∃ i, bitAt (nonemptyMask v) i = 1) := decExistsFin _ fun _ => inferInstance
  by_cases h : ∃ i, bitAt (nonemptyMask v) i = 1
  · exact h
  · have zeros (i : Fin m) : bitAt (nonemptyMask v) i = 0 := by
      have all : ∀ b : Fin 2, b ≠ 1 → b = 0 := by decide
      exact all _ (fun h' => h ⟨i, h'⟩)
    have e := bitRank_congr zeros
    rw [rank_bitAt, zero_rank] at e
    have he := congrArg Fin.val e
    change v.val + 1 = 0 at he
    omega

abbrev BitObs (bits : (i : Fin k) → R → Fin (m i) → Fin 2)
    (i : Fin k) (x : R) (y : Fin (m i)) :=
  bits i x y = 1

/-- A relation with supplied pointwise decidability is covered without classical selection. -/
def relationBits (obs : (i : Fin k) → R → Fin (m i) → Prop)
    [∀ i x y, Decidable (obs i x y)] (i : Fin k) (x : R) (y : Fin (m i)) : Fin 2 :=
  if obs i x y then 1 else 0

theorem relationBits_spec (obs : (i : Fin k) → R → Fin (m i) → Prop)
    [∀ i x y, Decidable (obs i x y)] (i : Fin k) (x : R) (y : Fin (m i)) :
    BitObs (relationBits obs) i x y ↔ obs i x y := by
  by_cases h : obs i x y
  · simp [BitObs, relationBits, h]
  · simp [BitObs, relationBits, h]

theorem cap_relational (bits : (i : Fin k) → Fin n → Fin (m i) → Fin 2)
    (claim : Fin n → Fin n → Prop) (distinct : ∀ x z, x ≠ z → claim x z)
    (large : capacity (fun i => 2 ^ m i) < n) : Collision (BitObs bits) claim := by
  apply representative_collision (fun i => 2 ^ m i) (BitObs bits) claim
    (fun i x => bitRank (bits i x)) ?_ distinct large
  intro i x z e y
  have h := congrArg (fun v => bitAt v y) e
  rw [bitAt_rank, bitAt_rank] at h
  change bits i x y = 1 ↔ bits i z y = 1
  rw [h]

theorem cap_nonempty (bits : (i : Fin k) → Fin n → Fin (m i) → Fin 2)
    (serial : ∀ i x, ∃ y, BitObs bits i x y)
    (claim : Fin n → Fin n → Prop) (distinct : ∀ x z, x ≠ z → claim x z)
    (large : capacity (fun i => 2 ^ m i - 1) < n) : Collision (BitObs bits) claim := by
  let digits := fun i x => eraseZero (bitRank (bits i x)) (nonzero_rank _ (serial i x))
  apply representative_collision (fun i => 2 ^ m i - 1) (BitObs bits) claim digits ?_ distinct large
  intro i x z e y
  have h := congrArg (fun v => bitAt (nonemptyMask v) y) e
  change bitAt (nonemptyMask (eraseZero (bitRank (bits i x)) (nonzero_rank _ (serial i x)))) y =
    bitAt (nonemptyMask (eraseZero (bitRank (bits i z)) (nonzero_rank _ (serial i z)))) y at h
  rw [restore_nonzero _ (nonzero_rank _ (serial i x)), bitAt_rank,
    restore_nonzero _ (nonzero_rank _ (serial i z)), bitAt_rank] at h
  change bits i x y = 1 ↔ bits i z y = 1
  rw [h]

theorem cap_distinct_origin (radix : Fin k → Nat)
    (obs : (i : Fin k) → Fin n → Fin (m i) → Prop) (orig : Fin n → O → Prop)
    (digits : (i : Fin k) → Fin n → Fin (radix i))
    (sound : ∀ i x z, digits i x = digits i z → ∀ y, obs i x y ↔ obs i z y)
    (origins : ∀ x z, x ≠ z → ¬ EqOrig orig x z) (large : capacity radix < n) :
    Collision obs (fun x z => ¬ EqOrig orig x z) :=
  representative_collision radix obs _ digits sound origins large

theorem cap_disjoint_origin (radix : Fin k → Nat)
    (obs : (i : Fin k) → Fin n → Fin (m i) → Prop) (orig : Fin n → O → Prop)
    (digits : (i : Fin k) → Fin n → Fin (radix i))
    (sound : ∀ i x z, digits i x = digits i z → ∀ y, obs i x y ↔ obs i z y)
    (live : ∀ x, NonEmptyOrig orig x)
    (origins : ∀ x z, x ≠ z → Disj orig x z) (large : capacity radix < n) :
    Collision obs (fun x z => NonEmptyOrig orig x ∧ NonEmptyOrig orig z ∧ Disj orig x z) :=
  representative_collision radix obs _ digits sound
    (fun x z ne => ⟨live x, live z, origins x z ne⟩) large

theorem singleton_pair {root : R → O} (inj : ∀ x z, root x = root z → x = z) :
    (∀ x, NonEmptyOrig (fun r o => root r = o) x) ∧
    (∀ x z, x ≠ z → Disj (fun r o => root r = o) x z) :=
  ⟨fun x => ⟨root x, rfl⟩, fun x z ne _ hx hz => ne (inj x z (hx.trans hz.symm))⟩

abbrev SharpDet (m : Fin k → Nat) (i : Fin k) (v : Fin (capacity m)) :=
  decode m v i
abbrev SharpRel (m : Fin k → Nat) (i : Fin k) (v : Fin (capacity (fun j => 2 ^ m j)))
    (y : Fin (m i)) :=
  bitAt (decode (fun j => 2 ^ m j) v i) y
abbrev SharpLive (m : Fin k → Nat) (i : Fin k) (v : Fin (capacity (fun j => 2 ^ m j - 1)))
    (y : Fin (m i)) :=
  bitAt (nonemptyMask (decode (fun j => 2 ^ m j - 1) v i)) y

theorem sharp_deterministic (m : Fin k → Nat) {x z : Fin (capacity m)}
    (h : ResponseEq (GraphObs (SharpDet m)) x z) : x = z :=
  decoded_digits_injective m (fun i => (h i _).mpr rfl)

theorem sharp_relational (m : Fin k → Nat) {x z : Fin (capacity (fun i => 2 ^ m i))}
    (h : ResponseEq (BitObs (SharpRel m)) x z) : x = z := by
  apply decoded_digits_injective
  intro i
  have e := bitRank_congr (fun y => bit_one_iff_eq (h i y))
  rwa [rank_bitAt, rank_bitAt] at e

theorem sharp_nonempty (m : Fin k → Nat) :
    (∀ i x, ∃ y, BitObs (SharpLive m) i x y) ∧
    (∀ x z, ResponseEq (BitObs (SharpLive m)) x z → x = z) := by
  refine ⟨fun i x => mask_nonempty (decode _ x i), fun x z h => ?_⟩
  apply decoded_digits_injective
  intro i
  have e := bitRank_congr (fun y => bit_one_iff_eq (h i y))
  rw [rank_bitAt, rank_bitAt] at e
  have he := congrArg Fin.val e
  apply Fin.ext
  change (decode (fun j => 2 ^ m j - 1) x i).val + 1 =
    (decode (fun j => 2 ^ m j - 1) z i).val + 1 at he
  exact Nat.add_right_cancel he

theorem sharp_deterministic_exhaustive (m : Fin k → Nat)
    (requested : (i : Fin k) → Fin (m i)) :
    ∃ v, ∀ i, SharpDet m i v = requested i :=
  ⟨encode m requested, decode_encode m requested⟩

theorem sharp_relational_exhaustive (m : Fin k → Nat)
    (requested : (i : Fin k) → Fin (m i) → Fin 2) :
    ∃ v, ∀ i y, SharpRel m i v y = requested i y := by
  let sizes := fun i => 2 ^ m i
  let digits := fun i => bitRank (requested i)
  refine ⟨encode sizes digits, fun i y => ?_⟩
  change bitAt (decode sizes (encode sizes digits) i) y = _
  rw [decode_encode]
  exact bitAt_rank _ _

theorem sharp_nonempty_exhaustive (m : Fin k → Nat)
    (requested : (i : Fin k) → Fin (m i) → Fin 2)
    (serial : ∀ i, ∃ y, requested i y = 1) :
    ∃ v, ∀ i y, SharpLive m i v y = requested i y := by
  let sizes := fun i => 2 ^ m i - 1
  let digits := fun i => eraseZero (bitRank (requested i)) (nonzero_rank _ (serial i))
  refine ⟨encode sizes digits, fun i y => ?_⟩
  change bitAt (nonemptyMask (decode sizes (encode sizes digits) i)) y = _
  rw [decode_encode]
  change bitAt (nonemptyMask (eraseZero (bitRank (requested i)) (nonzero_rank _ (serial i)))) y = _
  rw [restore_nonzero _ (nonzero_rank _ (serial i)), bitAt_rank]

theorem cap_deterministic_uniform {m : Nat} (out : Fin k → Fin n → Fin m) (c : Fin n → Fin n → Prop)
    (distinct : ∀ x z, x ≠ z → c x z) (large : m ^ k < n) : Collision (GraphObs out) c :=
  cap_deterministic out c distinct (capacity_uniform k m ▸ large)

theorem cap_relational_uniform {m : Nat} (bits : Fin k → Fin n → Fin m → Fin 2)
    (c : Fin n → Fin n → Prop) (distinct : ∀ x z, x ≠ z → c x z)
    (large : 2 ^ (m * k) < n) : Collision (BitObs bits) c :=
  cap_relational bits c distinct (capacity_uniform_powers k m ▸ large)

theorem cap_nonempty_uniform {m : Nat} (bits : Fin k → Fin n → Fin m → Fin 2)
    (serial : ∀ i x, ∃ y, BitObs bits i x y) (c : Fin n → Fin n → Prop)
    (distinct : ∀ x z, x ≠ z → c x z) (large : (2 ^ m - 1) ^ k < n) :
    Collision (BitObs bits) c :=
  cap_nonempty bits serial c distinct (capacity_uniform k (2 ^ m - 1) ▸ large)

theorem empty_output_boundary (m : Fin k → Nat) (i : Fin k) (h : m i = 0) :
    capacity m = 0 ∧ capacity (fun j => 2 ^ m j - 1) = 0 ∧ 2 ^ m i = 1 :=
  ⟨capacity_zero_digit m i h, capacity_zero_digit _ i (by simp [h]), by simp [h]⟩

theorem empty_coordinate_no_serial (obs : (i : Fin k) → R → Fin (m i) → Prop)
    (i : Fin k) (zero : m i = 0) (serial : ∀ i x, ∃ y, obs i x y) : R → False := by
  intro x
  obtain ⟨y, _⟩ := serial i x
  exact (y.cast zero).elim0

theorem singleton_sharp_origins (n : Nat) :
    ∀ x z : Fin n, x ≠ z → ¬ EqOrig (fun r o : Fin n => r = o) x z :=
  fun x _ ne h => ne ((h x).mp rfl).symm

/-- Distinct root assignments can point into the very same compound origin set. -/
theorem distinct_root_choices_same_set :
    ∃ (orig : Fin 2 → Fin 2 → Prop) (pick : Fin 2 → Fin 2),
      (∀ x, orig x (pick x)) ∧ pick 0 ≠ pick 1 ∧ EqOrig orig 0 1 :=
  ⟨fun _ _ => True, id, fun _ => trivial, by decide, fun _ => Iff.rfl⟩

theorem cap_decidable_relation (obs : (i : Fin k) → Fin n → Fin (m i) → Prop)
    [∀ i x y, Decidable (obs i x y)] (claim : Fin n → Fin n → Prop)
    (distinct : ∀ x z, x ≠ z → claim x z) (large : capacity (fun i => 2 ^ m i) < n) :
    Collision obs claim := by
  obtain ⟨x, z, ne, eq, result⟩ := cap_relational (relationBits obs) claim distinct large
  exact ⟨x, z, ne, fun i y =>
    (relationBits_spec obs i x y).symm.trans ((eq i y).trans (relationBits_spec obs i z y)), result⟩

theorem cap_decidable_nonempty (obs : (i : Fin k) → Fin n → Fin (m i) → Prop)
    [∀ i x y, Decidable (obs i x y)] (serial : ∀ i x, ∃ y, obs i x y)
    (claim : Fin n → Fin n → Prop) (distinct : ∀ x z, x ≠ z → claim x z)
    (large : capacity (fun i => 2 ^ m i - 1) < n) : Collision obs claim := by
  have live i x : ∃ y, BitObs (relationBits obs) i x y :=
    let ⟨y, hy⟩ := serial i x
    ⟨y, (relationBits_spec obs i x y).mpr hy⟩
  obtain ⟨x, z, ne, eq, result⟩ := cap_nonempty (relationBits obs) live claim distinct large
  exact ⟨x, z, ne, fun i y =>
    (relationBits_spec obs i x y).symm.trans ((eq i y).trans (relationBits_spec obs i z y)), result⟩

/-- Embed variable output alphabets in the common profile interface using tagged outputs. -/
def taggedObs (obs : (i : Fin k) → R → Fin (m i) → Prop)
    (i : Fin k) (x : R) (tag : (j : Fin k) × Fin (m j)) : Prop :=
  ∃ y, (⟨i, y⟩ : (j : Fin k) × Fin (m j)) = tag ∧ obs i x y

theorem tagged_profile_iff (obs : (i : Fin k) → R → Fin (m i) → Prop) (x z : R) :
    ObsIndistAll (taggedObs obs) x z ↔ ResponseEq obs x z := by
  constructor
  · intro h i y
    have spec (r : R) : taggedObs obs i r ⟨i, y⟩ ↔ obs i r y := by
      refine ⟨fun ⟨v, e, hv⟩ => ?_, fun hy => ⟨y, rfl, hy⟩⟩
      have same := Sigma.mk.inj e
      exact (eq_of_heq same.2) ▸ hv
    exact (spec x).symm.trans ((h i trivial ⟨i, y⟩).trans (spec z))
  · intro h i _ tag
    exact ⟨fun ⟨y, e, hy⟩ => ⟨y, e, (h i y).mp hy⟩,
      fun ⟨y, e, hy⟩ => ⟨y, e, (h i y).mpr hy⟩⟩

def testMask (S : Fin k → Prop) [DecidablePred S] : Fin (2 ^ k) :=
  bitRank (fun i => if S i then 1 else 0)

theorem testMask_spec (S : Fin k → Prop) [DecidablePred S] (i : Fin k) :
    bitAt (testMask S) i = 1 ↔ S i := by
  unfold testMask
  rw [bitAt_rank]
  by_cases h : S i <;> simp [h]

end TrackA

