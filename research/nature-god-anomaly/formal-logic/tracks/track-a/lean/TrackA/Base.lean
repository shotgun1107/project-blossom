import Init

namespace TrackA

/-- The four layers impose no existence, determinism or calibration constraints. -/
structure FourLayerModel (X O P I Y K B : Type) where
  Orig : X → O → Prop
  Has : X → P → Prop
  Obs : I → X → Y → Prop
  Lab : K → X → B → Prop

abbrev Share (rel : X → A → Prop) (x z : X) := ∃ a, rel x a ∧ rel z a
abbrev EqLayer (rel : X → A → Prop) (x z : X) := ∀ a, rel x a ↔ rel z a
abbrev Disj (rel : X → A → Prop) (x z : X) := ∀ a, rel x a → ¬ rel z a
abbrev NonEmptyOrig (orig : X → O → Prop) (x : X) := ∃ o, orig x o
abbrev EqOrig (orig : X → O → Prop) := EqLayer orig
abbrev EqProp (has : X → P → Prop) := EqLayer has
abbrev ShareProp (has : X → P → Prop) := Share has
abbrev DisjProp (has : X → P → Prop) := Disj has
abbrev EqLab (lab : K → X → B → Prop) (k : K) := EqLayer (lab k)
abbrev ShareLab (lab : K → X → B → Prop) (k : K) := Share (lab k)
abbrev DisjLab (lab : K → X → B → Prop) (k : K) := Disj (lab k)

abbrev TestDomain (I : Type) := I → Prop
abbrev ResponseProfile (I Y : Type) := I → Y → Prop
abbrev profile (obs : I → X → Y → Prop) (x : X) : ResponseProfile I Y := fun i y => obs i x y
abbrev ProfileEqOn (D : TestDomain I) (p q : ResponseProfile I Y) :=
  ∀ i, D i → ∀ y, p i y ↔ q i y
abbrev ObsIndistOn (obs : I → X → Y → Prop) (D : TestDomain I) (x z : X) :=
  ProfileEqOn D (profile obs x) (profile obs z)
abbrev ObsIndistAll (obs : I → X → Y → Prop) (x z : X) :=
  ObsIndistOn obs (fun _ => True) x z

/-- A logging status has no built-in implication about possible responses. -/
inductive Record (Y : Type) where
  | unread
  | noResponse
  | lost
  | read (value : Y)

abbrev SamePossibleSample (obs : I → X → Y → Prop) (i : I) (x z : X) :=
  ∃ y, obs i x y ∧ obs i z y

theorem share_symm {r : X → A → Prop} {x z : X} : Share r x z → Share r z x :=
  fun ⟨a, hx, hz⟩ => ⟨a, hz, hx⟩

theorem share_self_iff {r : X → A → Prop} {x : X} : Share r x x ↔ ∃ a, r x a :=
  ⟨fun ⟨a, h, _⟩ => ⟨a, h⟩, fun ⟨a, h⟩ => ⟨a, h, h⟩⟩

theorem eqLayer_equivalence (r : X → A → Prop) : Equivalence (EqLayer r) :=
  ⟨fun _ _ => Iff.rfl, fun h a => (h a).symm, fun h j a => (h a).trans (j a)⟩

theorem disj_iff_not_share {r : X → A → Prop} {x z : X} : Disj r x z ↔ ¬ Share r x z :=
  ⟨fun h ⟨a, hx, hz⟩ => h a hx hz, fun h a hx hz => h ⟨a, hx, hz⟩⟩

theorem restrict {obs : I → X → Y → Prop} {D E : TestDomain I} {x z : X}
    (sub : ∀ i, D i → E i) (h : ObsIndistOn obs E x z) : ObsIndistOn obs D x z :=
  fun i hi => h i (sub i hi)

def Faithful (has : X → P → Prop) (obs : I → X → Y → Prop) (D : TestDomain I)
    (designated : P → Prop) (probe : P → I × Y) :=
  ∀ p, designated p → D (probe p).1 ∧ ∀ x, has x p ↔ obs (probe p).1 x (probe p).2

theorem faithful_recovers (h : Faithful has obs D designated probe)
    (e : ObsIndistOn obs D x z) : ∀ p, designated p → (has x p ↔ has z p) :=
  fun p hp => let ⟨hd, cal⟩ := h p hp
    (cal x).trans ((e _ hd _).trans (cal z).symm)

abbrev MonoOriginOn (orig : X → O → Prop) (selected : X → Prop) :=
  (∃ x, selected x) ∧ ∃ o, ∀ x, selected x → orig x o

abbrev HeteroOriginOn (orig : X → O → Prop) (selected : X → Prop) :=
  ∃ x z, selected x ∧ selected z ∧ NonEmptyOrig orig x ∧ NonEmptyOrig orig z ∧ Disj orig x z

theorem mono_excludes_hetero {orig : X → O → Prop} {selected : X → Prop}
    (mono : MonoOriginOn orig selected) : ¬ HeteroOriginOn orig selected :=
  fun ⟨x, z, hx, hz, _, _, hd⟩ =>
    let ⟨_, o, root⟩ := mono
    hd o (root x hx) (root z hz)

/-- A strict bound relative to the specified object count. -/
def BoundedInterface (obs : I → Fin n → Y → Prop) :=
  ∃ b, b < n ∧ ∃ (f : Fin n → Fin b) (read : I → Fin b → Y → Prop),
    ∀ i x y, obs i x y ↔ read i (f x) y

theorem interface_fiber {obs : I → X → Y → Prop} {f : X → Z} {read : I → Z → Y → Prop}
    (factor : ∀ i x y, obs i x y ↔ read i (f x) y) {x z : X} (h : f x = f z) :
    ObsIndistAll obs x z := by
  intro i _ y
  change obs i x y ↔ obs i z y
  rw [factor i x y, factor i z y, h]

abbrev TwoSteps (edge : X → X → Prop) (x z : X) := ∃ p, edge x p ∧ edge p z

abbrev Coarsen (f : O → Q) (orig : X → O → Prop) (x : X) (q : Q) :=
  ∃ o, orig x o ∧ f o = q

theorem share_coarsens (f : O → Q) {orig : X → O → Prop} {x z : X}
    (h : Share orig x z) : Share (Coarsen f orig) x z :=
  let ⟨o, hx, hz⟩ := h
  ⟨f o, ⟨o, hx, rfl⟩, ⟨o, hz, rfl⟩⟩

theorem disj_reflects_coarsening (f : O → Q) {orig : X → O → Prop} {x z : X}
    (h : Disj (Coarsen f orig) x z) : Disj orig x z :=
  disj_iff_not_share.2 fun shared => disj_iff_not_share.1 h (share_coarsens f shared)

end TrackA
