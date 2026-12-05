import TrackB.Foundation

namespace TrackB

structure ScopedLaw (C F : Type) where
  applies : C → Prop
  permits : Region (Cell C F)

def ScopedAllows {C F : Type} (p : ScopedLaw C F) (q : Cell C F) : Prop :=
  p.applies q.1 → p.permits q

def ViolatesScoped {C F : Type} (act : Act C F) (p : ScopedLaw C F) : Prop :=
  ∃ q, act q ∧ p.applies q.1 ∧ ¬ p.permits q

def EntailsScoped {C F : Type} (total : Region (Cell C F)) (p : ScopedLaw C F) : Prop :=
  Subset total (ScopedAllows p)

theorem outside_scope_cannot_violate {C F : Type} {p : ScopedLaw C F} {q : Cell C F}
    (outside : ¬ p.applies q.1) : ScopedAllows p q :=
  fun applies => False.elim (outside applies)

theorem entailed_violation_rejects_total {C F : Type} {act : Act C F}
    {p : ScopedLaw C F} {total : Region (Cell C F)}
    (entails : EntailsScoped total p) (violation : ViolatesScoped act p) :
    ¬ Compatible act total := by
  intro compatible
  obtain ⟨q, active, applicable, forbidden⟩ := violation
  exact forbidden (entails q (compatible q active) applicable)

abbrev RegimeCell := Cell Bool Bool

def regimeActual : Act Bool Bool := fun q => q.1 = q.2

def regimeTotal : Region RegimeCell := fun q => q.1 = q.2

def normalLaw : ScopedLaw Bool Bool :=
  ⟨fun c => c = false, fun q => q.2 = false⟩

def extrapolatedLaw : ScopedLaw Bool Bool :=
  ⟨fun _ => True, fun q => q.2 = false⟩

theorem outside_scope_witness :
    regimeActual (true, true) ∧ ¬ normalLaw.applies true ∧
    ¬ normalLaw.permits (true, true) ∧ ¬ ViolatesScoped regimeActual normalLaw := by
  refine ⟨rfl, Bool.noConfusion, Bool.noConfusion, ?_⟩
  rintro ⟨q, active, applicable, forbidden⟩
  exact forbidden (active.symm.trans applicable)

theorem extrapolation_failure_rescued :
    ViolatesScoped regimeActual extrapolatedLaw ∧ Compatible regimeActual regimeTotal ∧
    ¬ EntailsScoped regimeTotal extrapolatedLaw :=
  ⟨⟨(true, true), rfl, True.intro, Bool.noConfusion⟩, fun _ h => h,
    fun h => Bool.noConfusion (h (true, true) rfl True.intro)⟩

theorem entails_normal_law : EntailsScoped regimeTotal normalLaw :=
  fun _ allowed applicable => allowed.symm.trans applicable

theorem actual_entailment_counterexample {C F : Type}
    {act : Act C F} {p : ScopedLaw C F} {total : Region (Cell C F)}
    (compatible : Compatible act total) (violation : ViolatesScoped act p) :
    ∃ q, total q ∧ p.applies q.1 ∧ ¬ p.permits q := by
  obtain ⟨q, active, applicable, forbidden⟩ := violation
  exact ⟨q, compatible q active, applicable, forbidden⟩

def EveryLawViolated {I C F : Type} (act : Act C F) (laws : I → ScopedLaw C F) : Prop :=
  ∀ i, ViolatesScoped act (laws i)

def SomeLawViolated {I C F : Type} (act : Act C F) (laws : I → ScopedLaw C F) : Prop :=
  ∃ i, ViolatesScoped act (laws i)

def OneEventViolatesAll {I C F : Type} (act : Act C F)
    (laws : I → ScopedLaw C F) : Prop :=
  ∃ q, act q ∧ ∀ i, (laws i).applies q.1 ∧ ¬ (laws i).permits q

theorem every_to_some_of_index {I C F : Type} {act : Act C F} {laws : I → ScopedLaw C F}
    (i : I) (all : EveryLawViolated act laws) : SomeLawViolated act laws :=
  ⟨i, all i⟩

theorem some_law_violation_not_every :
    SomeLawViolated regimeActual (fun i : Bool => if i then extrapolatedLaw else normalLaw) ∧
    ¬ EveryLawViolated regimeActual (fun i : Bool => if i then extrapolatedLaw else normalLaw) :=
  ⟨⟨true, extrapolation_failure_rescued.1⟩, fun h => outside_scope_witness.2.2.2 (h false)⟩

def oppositeLaws (i : Bool) : ScopedLaw Bool Bool :=
  ⟨fun _ => True, fun q => q.2 = i⟩

theorem per_law_witnesses_need_not_share_event :
    EveryLawViolated regimeActual oppositeLaws ∧
    ¬ OneEventViolatesAll regimeActual oppositeLaws := by
  refine ⟨?_, ?_⟩
  · intro i
    cases i with
    | false => exact ⟨(true, true), rfl, True.intro, Bool.noConfusion⟩
    | true => exact ⟨(false, false), rfl, True.intro, Bool.noConfusion⟩
  · rintro ⟨q, _, all⟩
    exact (all q.2).2 rfl

end TrackB
