import TrackB.Foundation

namespace TrackB

abbrev FitCell := Cell Unit (Fin 3)

def cellA : Fin 3 := ⟨0, by decide⟩
def cellB : Fin 3 := ⟨1, by decide⟩
def cellC : Fin 3 := ⟨2, by decide⟩

def fitAct : Act Unit (Fin 3) := fun q => q.2 = cellA
def fitPositive : Region FitCell := fun q => q.2 = cellA
def fitExcluded : Region FitCell := fun _ => False

def fitAllow : Allow Unit Unit (Fin 3) :=
  fun _ q => q.2 = cellA ∨ q.2 = cellB

inductive FitRule where
  | aOnly | ac | empty | universal

def fitPred : Pred FitRule Unit (Fin 3) := fun rule q =>
  match rule.code with
  | .aOnly => q.2 = cellA
  | .ac => q.2 = cellA ∨ q.2 = cellC
  | .empty => False
  | .universal => True

theorem record_fit_neither_sound_nor_complete :
    RecordFit fitPositive fitExcluded (fitPred ⟨.ac⟩) ∧
    ¬ SoundOn (fun _ => True) (fitPred ⟨.ac⟩) (fitAllow ⟨()⟩) ∧
    ¬ CompleteOn (fun _ => True) (fitPred ⟨.ac⟩) (fitAllow ⟨()⟩) := by
  refine ⟨⟨fun _ h => Or.inl h, fun _ h => False.elim h⟩, ?_, ?_⟩
  · intro sound
    have h := sound ((), cellC) True.intro (Or.inr rfl)
    exact (by decide : ¬ (cellC = cellA ∨ cellC = cellB)) h
  · intro complete
    have h := complete ((), cellB) True.intro (Or.inr rfl)
    exact (by decide : ¬ (cellB = cellA ∨ cellB = cellC)) h

theorem vacuous_soundness_and_completeness :
    (SoundOn (fun _ => True) (fitPred ⟨.empty⟩) (fitAllow ⟨()⟩) ∧
      ¬ CompleteOn (fun _ => True) (fitPred ⟨.empty⟩) (fitAllow ⟨()⟩) ∧
      ¬ FitPos fitPositive (fitPred ⟨.empty⟩)) ∧
    (CompleteOn (fun _ => True) (fitPred ⟨.universal⟩) (fitAllow ⟨()⟩) ∧
      ¬ SoundOn (fun _ => True) (fitPred ⟨.universal⟩) (fitAllow ⟨()⟩)) := by
  refine ⟨⟨fun _ _ h => False.elim h, ?_, ?_⟩, ⟨fun _ _ _ => True.intro, ?_⟩⟩
  · exact fun h => h ((), cellA) True.intro (Or.inl rfl)
  · exact fun h => h ((), cellA) rfl
  · exact fun h => (by decide : ¬ (cellC = cellA ∨ cellC = cellB))
      (h ((), cellC) True.intro True.intro)

theorem same_record_different_predictions :
    RecordFit fitPositive fitExcluded (fitPred ⟨.aOnly⟩) ∧
    RecordFit fitPositive fitExcluded (fitPred ⟨.ac⟩) ∧
    ¬ ExtEqOn (fun _ => True) (fitPred ⟨.aOnly⟩) (fitPred ⟨.ac⟩) := by
  refine ⟨⟨fun _ h => h, fun _ h => False.elim h⟩,
    record_fit_neither_sound_nor_complete.1, ?_⟩
  exact fun h => (by decide : cellC ≠ cellA) ((h ((), cellC) True.intro).mpr (Or.inr rfl))

theorem explicit_exclusion_is_extra :
    ¬ fitAct ((), cellC) ∧ fitPred ⟨.ac⟩ ((), cellC) ∧
    ¬ RecordFit fitPositive (fun q => q.2 = cellC) (fitPred ⟨.ac⟩) := by
  refine ⟨(by decide : cellC ≠ cellA), Or.inr rfl, ?_⟩
  exact fun h => h.2 ((), cellC) rfl (Or.inr rfl)

/-- A recorded and law-allowed cell and both concrete error modes need three cells. -/
theorem fit_failure_cells_distinct {Q : Type} {positive allow pred : Region Q} {a b c : Q}
    (fit : FitPos positive pred) (aRecorded : positive a) (aAllowed : allow a)
    (bAllowed : allow b) (bMissing : ¬ pred b) (cForbidden : ¬ allow c) :
    a ≠ b ∧ a ≠ c ∧ b ≠ c := by
  refine ⟨?_, ?_, ?_⟩
  · intro eq
    exact bMissing (eq ▸ fit a aRecorded)
  · intro eq
    exact cForbidden (eq ▸ aAllowed)
  · intro eq
    exact cForbidden (eq ▸ bAllowed)

theorem occurrence_and_record_can_disagree :
    fitAct ((), cellA) ∧ ¬ (fun _ : FitCell => False) ((), cellA) ∧
    ¬ FitPos (fun q => q.2 = cellA ∨ q.2 = cellC) fitAct := by
  refine ⟨rfl, fun h => h, ?_⟩
  exact fun h => (by decide : cellC ≠ cellA) (h ((), cellC) (Or.inr rfl))

def rejectingAllow : Allow Unit Unit (Fin 3) :=
  fun _ q => q.2 = cellB

theorem compatibility_and_violation_same_base :
    FitPos fitPositive fitAct ∧
    Compatible fitAct (fitAllow ⟨()⟩) ∧
    (∃ q, fitAct q ∧ ¬ rejectingAllow ⟨()⟩ q) ∧
    ¬ Compatible fitAct (rejectingAllow ⟨()⟩) := by
  have forbidden : ¬ rejectingAllow ⟨()⟩ ((), cellA) :=
    (by decide : cellA ≠ cellB)
  exact ⟨fun _ h => h, fun _ h => Or.inl h, ⟨((), cellA), rfl, forbidden⟩,
    fun h => forbidden (h ((), cellA) rfl)⟩

end TrackB
