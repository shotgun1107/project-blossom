import Phase2E.Dependence

namespace Phase2E

variable {R A P D B Ch Y Act Norm : Type}

def CanChooseOtherwise (access : R → R → Prop) (choice : R → A → Ch)
    (r : R) (a : A) : Prop :=
  ∃ s, access r s ∧ choice s a ≠ choice r a

def AlternativeNorm (resp : R → A → Act → Norm → Prop)
    (access : R → R → Prop) (choice : R → A → Ch)
    (r : R) (a : A) (act : Act) (norm : Norm) : Prop :=
  resp r a act norm → CanChooseOtherwise access choice r a

def ReasonsNorm (resp : R → A → Act → Norm → Prop)
    (ownReasons intentional : R → A → Act → Prop)
    (r : R) (a : A) (act : Act) (norm : Norm) : Prop :=
  ownReasons r a act ∧ intentional r a act → resp r a act norm

def DeciderNorm (resp : R → A → Act → Norm → Prop)
    (decides permits : R → A → Act → Prop)
    (r : R) (d : A) (act : Act) (norm : Norm) : Prop :=
  decides r d act ∨ permits r d act → resp r d act norm

theorem account_excluded (m : RunModel R A P D B Ch Y)
    (resp : R → A → Act → Norm → Prop) (r : R) (a : A) (act : Act) (norm : Norm)
    (fixed : FixedChoice m r a) (rule : AlternativeNorm resp (AltFix m) m.choice r a act norm) :
    ¬resp r a act norm := by
  intro attributed
  obtain ⟨s, eligible, changed⟩ := rule attributed
  exact changed (fixed.2 s eligible)

/-- If both responsibility and a broader norm are retained, a choice-changing
    alternative must fall outside the decree-fixed comparison. -/
theorem account_needs_outside_altfix (m : RunModel R A P D B Ch Y)
    (resp : R → A → Act → Norm → Prop) (access : R → R → Prop)
    (r : R) (a : A) (act : Act) (norm : Norm)
    (fixed : FixedChoice m r a) (rule : AlternativeNorm resp access m.choice r a act norm)
    (attributed : resp r a act norm) :
    ∃ s, access r s ∧ ¬AltFix m r s ∧ m.choice s a ≠ m.choice r a := by
  obtain ⟨s, hs, changed⟩ := rule attributed
  exact ⟨s, hs, fun h => changed (fixed.2 s h), changed⟩

inductive GateAct where
  | openGate | authorizeOpening

inductive GateNorm where
  | alternatives | reasons | authority

/-- The operator and authority are distinct (false and true respectively).
    Norms index different attributions even in the very same run. -/
def gateResponsibility (alternativeAccount : Prop)
    (r : TrialRun) (a : Bool) (act : GateAct) (norm : GateNorm) : Prop :=
  let operatorOpening := fun p : Prop =>
    Bool.rec (motive := fun _ => Prop) (GateAct.rec p False act) False a
  let authorityPermitting :=
    Bool.rec (motive := fun _ => Prop) False (GateAct.rec False True act) a
  let actualClaim := GateNorm.rec (motive := fun _ => Prop)
    (operatorOpening alternativeAccount) (operatorOpening True) authorityPermitting norm
  TrialRun.rec (motive := fun _ => Prop) actualClaim False False False r

def gateOwnReasons (r : TrialRun) (a : Bool) (act : GateAct) : Prop :=
  r = .actual ∧ a = false ∧ act = .openGate

def gateIntentional (r : TrialRun) (a : Bool) (act : GateAct) : Prop :=
  r = .actual ∧ a = false ∧ act = .openGate

def gatePermits (r : TrialRun) (a : Bool) (act : GateAct) : Prop :=
  r = .actual ∧ a = true ∧ act = .authorizeOpening

theorem fixed_choice_other_norms :
    FixedChoice (trial false true true) .actual false ∧
    AlternativeNorm (gateResponsibility False) (AltFix (trial false true true))
      (trial false true true).choice .actual false .openGate .alternatives ∧
    ¬gateResponsibility False .actual false .openGate .alternatives ∧
    gateResponsibility False .actual false .openGate .reasons ∧
    gateResponsibility False .actual true .authorizeOpening .authority ∧
    ¬gateResponsibility False .actual false .authorizeOpening .authority ∧
    (gateOwnReasons .actual false .openGate ∧ gateIntentional .actual false .openGate) ∧
    ReasonsNorm (gateResponsibility False) gateOwnReasons gateIntentional .actual false
      .openGate .reasons ∧
    gatePermits .actual true .authorizeOpening ∧
    DeciderNorm (gateResponsibility False) (fun _ _ _ => False) gatePermits .actual true
      .authorizeOpening .authority :=
  ⟨fixed_choice_outcome_branches.1, False.elim, id, True.intro, True.intro, id,
    ⟨⟨rfl, rfl, rfl⟩, ⟨rfl, rfl, rfl⟩⟩, (fun _ => True.intro),
    ⟨rfl, rfl, rfl⟩, fun _ => True.intro⟩

theorem fixed_outcome_alt_account :
    FixedOutcome (trial true false true) .actual ∧
    AlternativeNorm (gateResponsibility True) (AltFix (trial true false true))
      (trial true false true).choice .actual false .openGate .alternatives ∧
    gateResponsibility True .actual false .openGate .alternatives := by
  exact ⟨fixed_outcome_choice_branches.1, (fun _ =>
    ⟨.alternative, trial_alternative true false, Bool.noConfusion⟩), True.intro⟩

theorem account_without_alternative_norm :
    FixedChoice (trial false true true) .actual false ∧
    gateResponsibility True .actual false .openGate .alternatives ∧
    ¬AlternativeNorm (gateResponsibility True) (AltFix (trial false true true))
      (trial false true true).choice .actual false .openGate .alternatives := by
  refine ⟨fixed_choice_outcome_branches.1, True.intro, fun rule => ?_⟩
  exact account_excluded _ _ _ _ _ _ fixed_choice_outcome_branches.1 rule True.intro

theorem broader_alternative_norm_realized :
    FixedChoice (trial true true false) .actual false ∧
    AlternativeNorm (gateResponsibility True) (AltFix (trial true true true))
      (trial true true false).choice .actual false .openGate .alternatives ∧
    gateResponsibility True .actual false .openGate .alternatives := by
  exact ⟨access_restriction_hides_branch.1, (fun _ =>
    ⟨.alternative, trial_alternative true true, Bool.noConfusion⟩), True.intro⟩

end Phase2E
