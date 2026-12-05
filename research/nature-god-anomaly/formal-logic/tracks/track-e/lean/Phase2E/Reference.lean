namespace Phase2E

/-- Licensed expressions, descriptive extension and actual reference are independent. -/
structure Discourse (C N X : Type) where
  licensed : C → N → Prop
  extension : C → N → X → Prop
  ref : C → N → X → Prop

variable {C N X K : Type}

def Denotes (d : Discourse C N X) (c : C) (n : N) : Prop :=
  ∃ x, d.ref c n x

def EmptyExtension (d : Discourse C N X) (c : C) (n : N) : Prop :=
  ∀ x, ¬d.extension c n x

def Ambiguous (d : Discourse C N X) (c : C) (n : N) : Prop :=
  ∃ x y, d.ref c n x ∧ d.ref c n y ∧ x ≠ y

def UniqueRef (d : Discourse C N X) (c : C) (n : N) (x : X) : Prop :=
  d.ref c n x ∧ ∀ y, d.ref c n y → y = x

/-- A shared referent, possibly among several. The existential is essential. -/
def CoRef (d : Discourse C N X) (c : C) (n g : N) : Prop :=
  ∃ x, d.ref c n x ∧ d.ref c g x

def UniqueCoRef (d : Discourse C N X) (c : C) (n g : N) : Prop :=
  ∃ x, UniqueRef d c n x ∧ UniqueRef d c g x

def OutsideNumeric (n h : X) : Prop := n ≠ h

def OutsideMember (member : X → X → Prop) (n h : X) : Prop := ¬member h n

def TotalAt (member : X → X → Prop) (n : X) : Prop := ∀ x, member x n

def NamedGround (d : Discourse C N X) (dep : K → X → X → Prop)
    (c : C) (n h : N) (k : K) : Prop :=
  ∃ x y, UniqueRef d c n x ∧ UniqueRef d c h y ∧ dep k x y

theorem no_ref_no_coref (d : Discourse C N X) (c : C) (n g : N)
    (missing : ¬Denotes d c n) : ¬CoRef d c n g := by
  intro ⟨x, nr, _⟩
  exact missing ⟨x, nr⟩

theorem coref_of_unique (d : Discourse C N X) (c : C) (n g : N)
    (shared : UniqueCoRef d c n g) : CoRef d c n g := by
  obtain ⟨x, hn, hg⟩ := shared
  exact ⟨x, hn.1, hg.1⟩

theorem unique_ref_transfer (d : Discourse C N X) (c : C) (n g : N)
    (shared : UniqueCoRef d c n g) (x : X) :
    UniqueRef d c n x ↔ UniqueRef d c g x := by
  obtain ⟨y, hn, hg⟩ := shared
  constructor
  · intro hx
    cases hn.2 x hx.1
    exact hg
  · intro hx
    cases hg.2 x hx.1
    exact hn

/-- Unique names can be substituted at either extensional slot. -/
theorem named_ground_substitution (d : Discourse C N X) (dep : K → X → X → Prop)
    (c : C) (n n' h h' : N) (k : K)
    (agentNames : UniqueCoRef d c n n') (groundNames : UniqueCoRef d c h h') :
    NamedGround d dep c n h k ↔ NamedGround d dep c n' h' k := by
  constructor
  · intro ⟨x, y, hn, hh, edge⟩
    exact ⟨x, y, (unique_ref_transfer d c n n' agentNames x).mp hn,
      (unique_ref_transfer d c h h' groundNames y).mp hh, edge⟩
  · intro ⟨x, y, hn, hh, edge⟩
    exact ⟨x, y, (unique_ref_transfer d c n n' agentNames x).mpr hn,
      (unique_ref_transfer d c h h' groundNames y).mpr hh, edge⟩

theorem numeric_same_ground (n h : X) (same : n = h)
    (outside : OutsideNumeric n h) : False :=
  outside same

theorem total_excludes_outside_member (member : X → X → Prop) (n h : X)
    (total : TotalAt member n) (outside : OutsideMember member n h) : False :=
  outside (total h)

theorem same_ground_local (dep : K → X → X → Prop) (k : K) (n g : X)
    (identity : n = g) (edge : dep k n g) (noSelf : ¬dep k n n) : False := by
  cases identity
  exact noSelf edge

theorem same_ground_irreflexive (dep : K → X → X → Prop) (k : K) (n g : X)
    (identity : n = g) (edge : dep k n g) (irreflexive : ∀ x, ¬dep k x x) : False :=
  same_ground_local dep k n g identity edge (irreflexive n)

theorem named_same_ground_local (d : Discourse C N X) (dep : K → X → X → Prop)
    (c : C) (n g h : N) (k : K) (x : X) (natural : UniqueRef d c n x)
    (god : UniqueRef d c g x) (ground : UniqueCoRef d c g h)
    (edge : NamedGround d dep c n h k) (noSelf : ¬dep k x x) : False := by
  obtain ⟨y, z, ny, hz, depYZ⟩ := edge
  have gz := (unique_ref_transfer d c g h ground z).mpr hz
  have yn := natural.2 y ny.1
  have zg := god.2 z gz.1
  subst y
  subst z
  exact noSelf depYZ

inductive Term where
  | nature | god | alias | ground | poly | emptyConcept | failedName

def localDiscourse : Discourse Unit Term Bool :=
  let extension := fun (_ : Unit) (n : Term) (x : Bool) =>
    Term.rec (motive := fun _ => Prop) (x = false) (x = false) (x = false)
      (x = true) True False False n
  { licensed := fun _ n => Term.rec (motive := fun _ => Prop) True True True True True True False n
    extension := extension
    ref := extension }

def localDep : Unit → Bool → Bool → Prop :=
  fun _ x y => x = false ∧ y = true

theorem blank_extension_and_ambiguity :
    localDiscourse.licensed () .emptyConcept ∧
    ¬localDiscourse.licensed () .failedName ∧
    EmptyExtension localDiscourse () .emptyConcept ∧
    EmptyExtension localDiscourse () .failedName ∧
    ¬CoRef localDiscourse () .emptyConcept .failedName ∧
    CoRef localDiscourse () .nature .poly ∧
    Ambiguous localDiscourse () .poly ∧
    ¬UniqueCoRef localDiscourse () .nature .poly := by
  refine ⟨True.intro, id, (fun _ h => h), (fun _ h => h), ?_,
    ⟨false, rfl, True.intro⟩, ⟨false, true, True.intro, True.intro, Bool.noConfusion⟩, ?_⟩
  · exact no_ref_no_coref localDiscourse () .emptyConcept .failedName (fun ⟨_, h⟩ => h)
  · intro ⟨x, hn, hp⟩
    exact Bool.noConfusion ((hp.2 true True.intro).trans hn.1)

theorem ground_witness :
    UniqueCoRef localDiscourse () .nature .god ∧
    UniqueRef localDiscourse () .ground true ∧
    OutsideNumeric false true ∧ NamedGround localDiscourse localDep () .nature .ground () ∧
    (∀ x, ¬localDep () x x) := by
  refine ⟨⟨false, ⟨rfl, fun _ h => h⟩, ⟨rfl, fun _ h => h⟩⟩,
    ⟨rfl, fun _ h => h⟩, Bool.noConfusion,
    ⟨false, true, ⟨rfl, fun _ h => h⟩, ⟨rfl, fun _ h => h⟩, rfl, rfl⟩, ?_⟩
  intro x ⟨hf, ht⟩
  exact Bool.noConfusion (hf.symm.trans ht)

theorem self_ground_witness :
    UniqueCoRef localDiscourse () .nature .god ∧
    NamedGround localDiscourse (fun (_ : Unit) x y => x = y) () .nature .god () :=
  ⟨ground_witness.1, false, false, ⟨rfl, fun _ h => h⟩, ⟨rfl, fun _ h => h⟩, rfl⟩

theorem local_ban_strictly_weaker :
    ∃ dep : Unit → Bool → Bool → Prop, ¬dep () false false ∧ dep () true true ∧
      NamedGround localDiscourse dep () .nature .ground () :=
  ⟨(fun _ _ y => y = true), Bool.noConfusion, rfl,
    false, true, ⟨rfl, fun _ h => h⟩, ⟨rfl, fun _ h => h⟩, rfl⟩

theorem outside_readings_split :
    (OutsideNumeric false true ∧
      ¬OutsideMember (fun (_ _ : Bool) => True) false true) ∧
    (OutsideMember (fun (_ _ : Bool) => False) false false ∧
      ¬OutsideNumeric false false) :=
  ⟨⟨Bool.noConfusion, fun h => h True.intro⟩, ⟨id, fun h => h rfl⟩⟩

end Phase2E
