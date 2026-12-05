namespace Phase2E

/-- Runs carry independent input, support, action, and output coordinates.
    Raw comparison edges express feasibility of the specified intervention or alternative. -/
structure RunModel (R A P D B Ch Y : Type) where
  feasible : R → Prop
  decree : R → D
  background : R → B
  grant : R → A → P → Bool
  enable : R → A → P → Bool
  possess : R → A → P → Prop
  exercise : R → A → P → Prop
  choice : R → A → Ch
  outcome : R → Y
  grantAccess : R → R → Prop
  enableAccess : R → R → Prop
  altAccess : R → R → Prop

variable {R A P D B Ch Y : Type}
variable (m : RunModel R A P D B Ch Y)

def ContrastGrant (r s : R) (a : A) (p : P) : Prop :=
  m.feasible r ∧ m.feasible s ∧ m.grantAccess r s ∧
    m.background s = m.background r ∧ m.grant r a p = true ∧
    m.grant s a p = false ∧ m.enable s a p = m.enable r a p

def ContrastEnable (r s : R) (a : A) (p : P) : Prop :=
  m.feasible r ∧ m.feasible s ∧ m.enableAccess r s ∧
    m.background s = m.background r ∧ m.grant r a p = true ∧
    m.grant s a p = m.grant r a p ∧ m.possess r a p ∧ m.possess s a p ∧
    m.enable r a p = true ∧ m.enable s a p = false

/-- The actual run belongs to the comparison whenever it is feasible.
    Only decree and the declared background are fixed. -/
def AltFix (r s : R) : Prop :=
  m.feasible r ∧ m.feasible s ∧ (r = s ∨ m.altAccess r s) ∧
    m.decree s = m.decree r ∧ m.background s = m.background r

def DepPoss (r : R) (a : A) (p : P) : Prop :=
  m.possess r a p ∧ (∃ s, ContrastGrant m r s a p) ∧
    ∀ s, ContrastGrant m r s a p → ¬m.possess s a p

def DepAct (r : R) (a : A) (p : P) : Prop :=
  m.exercise r a p ∧ (∃ s, ContrastEnable m r s a p) ∧
    ∀ s, ContrastEnable m r s a p → ¬m.exercise s a p

def FixedChoice (r : R) (a : A) : Prop :=
  AltFix m r r ∧ ∀ s, AltFix m r s → m.choice s a = m.choice r a

def FixedOutcome (r : R) : Prop :=
  AltFix m r r ∧ ∀ s, AltFix m r s → m.outcome s = m.outcome r

def SupportSuffices : Prop :=
  ∀ r a p, DepPoss m r a p ∧ DepAct m r a p →
    ∀ s, AltFix m r s → m.outcome s = m.outcome r

def SupportedFork (r s : R) (a : A) (p : P) : Prop :=
  DepPoss m r a p ∧ DepAct m r a p ∧ AltFix m r s ∧
    m.possess s a p ∧ m.exercise s a p ∧ m.outcome s ≠ m.outcome r

theorem actual_in_altFix (r : R) (actual : m.feasible r) : AltFix m r r :=
  ⟨actual, actual, Or.inl rfl, rfl, rfl⟩

theorem fork_refutes_sufficiency {r s : R} {a : A} {p : P}
    (fork : SupportedFork m r s a p) : ¬SupportSuffices m := by
  intro h
  exact fork.2.2.2.2.2 (h r a p ⟨fork.1, fork.2.1⟩ s fork.2.2.1)

/-- All four traces in a supported fork must be different, even if raw access edges overlap. -/
theorem supported_fork_four_distinct {r s : R} {a : A} {p : P}
    (fork : SupportedFork m r s a p) :
    ∃ g e, ContrastGrant m r g a p ∧ ContrastEnable m r e a p ∧
      r ≠ s ∧ g ≠ r ∧ g ≠ s ∧ e ≠ r ∧ e ≠ s ∧ g ≠ e := by
  obtain ⟨⟨holds, ⟨g, hg⟩, lost⟩, ⟨acts, ⟨e, he⟩, blocked⟩, _, stillHolds, stillActs, diff⟩ := fork
  refine ⟨g, e, hg, he, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro h
    exact diff (h ▸ rfl)
  · intro h
    exact lost g hg (h.symm ▸ holds)
  · intro h
    exact lost g hg (h.symm ▸ stillHolds)
  · intro h
    exact blocked e he (h.symm ▸ acts)
  · intro h
    exact blocked e he (h.symm ▸ stillActs)
  · intro h
    exact lost g hg (h.symm ▸ he.2.2.2.2.2.2.2.1)

theorem outcome_fixed_of_choice_fixed {r : R} {a : A} (fixed : FixedChoice m r a)
    (choicePreserves : ∀ s, AltFix m r s → m.choice s a = m.choice r a →
      m.outcome s = m.outcome r) : FixedOutcome m r :=
  ⟨fixed.1, fun s hs => choicePreserves s hs (fixed.2 s hs)⟩

theorem choice_fixed_of_outcome_fixed {r : R} {a : A} (fixed : FixedOutcome m r)
    (outcomeReflects : ∀ s, AltFix m r s → m.outcome s = m.outcome r →
      m.choice s a = m.choice r a) : FixedChoice m r a :=
  ⟨fixed.1, fun s hs => outcomeReflects s hs (fixed.2 s hs)⟩

/-- A stronger accessibility relation can destroy uniqueness; restriction preserves it. -/
theorem fixed_choice_under_restriction (m' : RunModel R A P D B Ch Y) (r : R) (a : A)
    (fixed : FixedChoice m r a) (actual : m'.feasible r)
    (subset : ∀ s, AltFix m' r s → AltFix m r s)
    (sameChoice : ∀ s, m'.choice s a = m.choice s a) : FixedChoice m' r a := by
  refine ⟨actual_in_altFix m' r actual, fun s hs => ?_⟩
  exact (sameChoice s).trans ((fixed.2 s (subset s hs)).trans (sameChoice r).symm)

inductive TrialRun where
  | actual | noGrant | noEnable | alternative

/-- false choice = open the gate, true = close it.
    false outcome = no injury, true = injury. -/
def trial (otherChoice otherOutcome allowAlternative : Bool) :
    RunModel TrialRun Bool Unit Bool Unit Bool Bool where
  feasible := fun _ => True
  decree := fun _ => true
  background := fun _ => ()
  grant := fun r _ _ => match r with
    | .actual => true
    | .noGrant => false
    | .noEnable => true
    | .alternative => true
  enable := fun r _ _ => match r with
    | .actual => true
    | .noGrant => true
    | .noEnable => false
    | .alternative => true
  possess := fun r _ _ => r ≠ .noGrant
  exercise := fun r _ _ => r ≠ .noGrant ∧ r ≠ .noEnable
  choice := fun r _ => match r with
    | .actual => false
    | .noGrant => false
    | .noEnable => false
    | .alternative => otherChoice
  outcome := fun r => match r with
    | .actual => false
    | .noGrant => true
    | .noEnable => false
    | .alternative => otherOutcome
  grantAccess := fun r s => r = .actual ∧ s = .noGrant
  enableAccess := fun r s => r = .actual ∧ s = .noEnable
  altAccess := fun r s => r = .actual ∧ s = .alternative ∧ allowAlternative = true

theorem trial_supports (c y allow a : Bool) :
    DepPoss (trial c y allow) .actual a () ∧ DepAct (trial c y allow) .actual a () := by
  constructor
  · refine ⟨TrialRun.noConfusion, ⟨.noGrant, True.intro, True.intro, ⟨rfl, rfl⟩, rfl,
      rfl, rfl, rfl⟩, ?_⟩
    intro s hs
    cases hs.2.2.1.2
    exact fun impossible => impossible rfl
  · refine ⟨⟨TrialRun.noConfusion, TrialRun.noConfusion⟩,
      ⟨.noEnable, True.intro, True.intro, ⟨rfl, rfl⟩, rfl, rfl, rfl,
        TrialRun.noConfusion, TrialRun.noConfusion, rfl, rfl⟩, ?_⟩
    intro s hs
    cases hs.2.2.1.2
    exact fun impossible => impossible.2 rfl

theorem trial_alternative (c y : Bool) : AltFix (trial c y true) .actual .alternative :=
  ⟨True.intro, True.intro, Or.inr ⟨rfl, rfl, rfl⟩, rfl, rfl⟩

theorem fork_witness : SupportedFork (trial true true true) .actual .alternative false () :=
  ⟨(trial_supports true true true false).1, (trial_supports true true true false).2,
    trial_alternative true true, TrialRun.noConfusion, ⟨TrialRun.noConfusion, TrialRun.noConfusion⟩,
    Bool.noConfusion⟩

theorem support_sufficiency_refuted : ¬SupportSuffices (trial true true true) :=
  fork_refutes_sufficiency _ fork_witness

theorem support_sufficiency_realized : SupportSuffices (trial true false true) := by
  intro r _ _ _ s hs
  cases hs.2.2.1 with
  | inl h => exact h.symm ▸ rfl
  | inr h =>
    cases h.1
    cases h.2.1
    rfl

theorem fixed_outcome_choice_branches :
    FixedOutcome (trial true false true) .actual ∧ ¬FixedChoice (trial true false true) .actual false := by
  refine ⟨⟨actual_in_altFix _ _ True.intro, ?_⟩, ?_⟩
  · intro s hs
    exact support_sufficiency_realized .actual false () (trial_supports true false true false) s hs
  · intro fixed
    exact Bool.noConfusion (fixed.2 .alternative (trial_alternative true false))

theorem fixed_choice_outcome_branches :
    FixedChoice (trial false true true) .actual false ∧ ¬FixedOutcome (trial false true true) .actual := by
  refine ⟨⟨actual_in_altFix _ _ True.intro, ?_⟩, ?_⟩
  · intro s _
    cases s <;> rfl
  · intro fixed
    exact Bool.noConfusion (fixed.2 .alternative (trial_alternative false true))

theorem access_restriction_hides_branch :
    FixedChoice (trial true true false) .actual false ∧
    FixedOutcome (trial true true false) .actual :=
  have onlyActual : ∀ s, AltFix (trial true true false) .actual s → s = .actual := by
    intro s hs
    cases hs.2.2.1 with
    | inl h => exact h.symm
    | inr h => exact Bool.noConfusion h.2.2
  ⟨⟨actual_in_altFix _ _ True.intro, fun s hs => onlyActual s hs ▸ rfl⟩,
   ⟨actual_in_altFix _ _ True.intro, fun s hs => onlyActual s hs ▸ rfl⟩⟩

end Phase2E
