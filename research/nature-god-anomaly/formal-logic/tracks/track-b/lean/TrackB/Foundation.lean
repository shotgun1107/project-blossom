namespace TrackB

abbrev Region (Q : Type) := Q → Prop
abbrev Cell (C F : Type) := C × F
abbrev Act (C F : Type) := Region (Cell C F)
abbrev Manifests (X C F : Type) := X → C → F → Prop
abbrev Names (Name X : Type) := Name → X → Prop

structure EventBoundary (H Time Party Event : Type) where
  timeWindow : H → Time → Prop
  parties : H → Party → Prop
  selects : H → Event → Prop

def occurrenceCells {Event C F : Type} (location : Event → Cell C F)
    (occurs : Event → Prop) : Act C F :=
  fun cell => ∃ e, occurs e ∧ location e = cell

structure LawExpr (Syntax : Type) where
  code : Syntax

structure RuleExpr (Syntax : Type) where
  code : Syntax

abbrev Allow (Syntax C F : Type) := LawExpr Syntax → Region (Cell C F)
abbrev Pred (Syntax C F : Type) := RuleExpr Syntax → Region (Cell C F)

/-- Deontic requirements carry a condition and an action, independently of outcomes. -/
structure Prescription (C Action : Type) where
  applies : C → Prop
  requires : C → Action → Prop

def Prescribes {C Action : Type} (p : Prescription C Action) (c : C) (a : Action) : Prop :=
  p.applies c ∧ p.requires c a

def Subset {Q : Type} (p q : Region Q) : Prop :=
  ∀ x, p x → q x

def SubsetOn {Q : Type} (d p q : Region Q) : Prop :=
  ∀ x, d x → p x → q x

def ExtEqOn {Q : Type} (d p q : Region Q) : Prop :=
  ∀ x, d x → (p x ↔ q x)

def FitPos {Q : Type} (positive pred : Region Q) : Prop :=
  Subset positive pred

def FitNeg {Q : Type} (excluded pred : Region Q) : Prop :=
  ∀ q, excluded q → ¬ pred q

def RecordFit {Q : Type} (positive excluded pred : Region Q) : Prop :=
  FitPos positive pred ∧ FitNeg excluded pred

def SoundOn {Q : Type} (d pred allow : Region Q) : Prop :=
  SubsetOn d pred allow

def CompleteOn {Q : Type} (d pred allow : Region Q) : Prop :=
  SubsetOn d allow pred

def Compatible {Q : Type} (act allow : Region Q) : Prop :=
  Subset act allow

theorem occurs_without_manifestation :
    occurrenceCells (fun _ : Unit => ((), ())) (fun _ => True) ((), ()) ∧
      ¬ (∃ x : Empty, (fun (_ : Empty) (_ _ : Unit) => False : Manifests Empty Unit Unit) x () ()) :=
  ⟨⟨(), True.intro, rfl⟩, fun ⟨x, _⟩ => nomatch x⟩

theorem named_without_denotation :
    ¬ (∃ x : Empty, (fun (_ : Unit) (_ : Empty) => False : Names Unit Empty) () x) :=
  fun ⟨x, _⟩ => nomatch x

end TrackB
