import TrackB.Foundation

namespace TrackB

theorem mutual_inclusion_iff_ext {Q : Type} (d p q : Region Q) :
    (SubsetOn d p q ∧ SubsetOn d q p) ↔ ExtEqOn d p q :=
  ⟨fun ⟨forward, backward⟩ x inD => ⟨forward x inD, backward x inD⟩,
    fun eq => ⟨fun x inD => (eq x inD).mp, fun x inD => (eq x inD).mpr⟩⟩

def lawExtSetoid {Syntax Q : Type} (d : Region Q) (allow : LawExpr Syntax → Region Q) :
    Setoid (LawExpr Syntax) where
  r l r := ExtEqOn d (allow l) (allow r)
  iseqv := ⟨fun _ _ _ => Iff.rfl,
    fun h x inD => (h x inD).symm,
    fun h k x inD => (h x inD).trans (k x inD)⟩

def lawClass {Syntax Q : Type} (d : Region Q) (allow : LawExpr Syntax → Region Q)
    (l : LawExpr Syntax) : Quotient (lawExtSetoid d allow) :=
  Quotient.mk (lawExtSetoid d allow) l

/-- Quot.sound identifies representatives in the explicitly chosen quotient. -/
theorem ext_implies_class_eq {Syntax Q : Type} (d : Region Q)
    (allow : LawExpr Syntax → Region Q) (l r : LawExpr Syntax)
    (ext : ExtEqOn d (allow l) (allow r)) :
    lawClass d allow l = lawClass d allow r :=
  Quotient.sound ext

def duplicateAllow (_ : LawExpr Bool) : Region Bool := fun y => y = false

theorem same_extension_distinct_syntax :
    ∃ l r : LawExpr Bool, l ≠ r ∧
      ExtEqOn (fun _ : Bool => True) (duplicateAllow l) (duplicateAllow r) := by
  refine ⟨⟨false⟩, ⟨true⟩, ?_, fun _ _ => Iff.rfl⟩
  exact fun eq => Bool.noConfusion (congrArg LawExpr.code eq)

inductive Mechanism where
  | copiesX | readsU

inductive Regime where
  | passive | doX (value : Bool)

abbrev ExperimentCell := Regime × (Bool × Bool)

def response (l : LawExpr Mechanism) (regime : Regime) (u : Bool) : Bool × Bool :=
  let x := match regime with
    | .passive => u
    | .doX v => v
  (x, match l.code with
      | .copiesX => x
      | .readsU => u)

def experimentAllows (l : LawExpr Mechanism) : Region ExperimentCell :=
  fun q => ∃ u, response l q.1 u = q.2

def passiveRegion : Region ExperimentCell := fun q => q.1 = .passive

theorem passive_equal_interventional_split :
    ExtEqOn passiveRegion (experimentAllows ⟨.copiesX⟩) (experimentAllows ⟨.readsU⟩) ∧
    experimentAllows ⟨.readsU⟩ (.doX true, (true, false)) ∧
    ¬ experimentAllows ⟨.copiesX⟩ (.doX true, (true, false)) := by
  refine ⟨?_, ⟨false, rfl⟩, ?_⟩
  · rintro ⟨regime, observed⟩ (passive : regime = .passive)
    cases passive
    exact Iff.rfl
  · rintro ⟨_, h⟩
    exact Bool.noConfusion (congrArg Prod.snd h)

/-- Equality in the passive quotient does not force equality of structural responses. -/
theorem passive_quotient_not_mechanism :
    lawClass passiveRegion experimentAllows ⟨.copiesX⟩ =
      lawClass passiveRegion experimentAllows ⟨.readsU⟩ ∧
    response ⟨.copiesX⟩ (.doX true) false ≠ response ⟨.readsU⟩ (.doX true) false :=
  ⟨ext_implies_class_eq _ _ _ _ passive_equal_interventional_split.1,
    fun h => Bool.noConfusion (congrArg Prod.snd h)⟩

end TrackB
