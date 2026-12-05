import TrackB.Foundation

namespace TrackB

def InitialSupport {S : Type} (paths : Region (S × S)) : Region S :=
  fun x => ∃ y, paths (x, y)

def FinalSupport {S : Type} (paths : Region (S × S)) : Region S :=
  fun y => ∃ x, paths (x, y)

def MarginalClosure {S : Type} (paths : Region (S × S)) : Region (S × S) :=
  fun p => InitialSupport paths p.1 ∧ FinalSupport paths p.2

theorem paths_embedded_in_marginal_closure {S : Type} (paths : Region (S × S)) :
    Subset paths (MarginalClosure paths) :=
  fun p allowed => ⟨⟨p.2, allowed⟩, ⟨p.1, allowed⟩⟩

theorem marginals_recover_exactly_when_mix_closed {S : Type} (paths : Region (S × S)) :
    Subset (MarginalClosure paths) paths ↔
      ∀ x y x' y', paths (x, y) → paths (x', y') → paths (x, y') := by
  constructor
  · intro closure x y x' y' first second
    exact closure (x, y') ⟨⟨y, first⟩, ⟨x', second⟩⟩
  · rintro mixed ⟨x, y⟩ ⟨⟨y', first⟩, ⟨x', second⟩⟩
    exact mixed x y' x' y first second

def keepPath : Region (Bool × Bool) := fun p => p.2 = p.1
def flipPath : Region (Bool × Bool) := fun p => p.2 = !p.1

theorem equal_point_support_different_paths :
    (∀ x, InitialSupport keepPath x ∧ InitialSupport flipPath x) ∧
    (∀ y, FinalSupport keepPath y ∧ FinalSupport flipPath y) ∧
    keepPath (false, false) ∧ ¬ flipPath (false, false) ∧
    flipPath (false, true) ∧ ¬ keepPath (false, true) := by
  refine ⟨fun x => ⟨⟨x, rfl⟩, ⟨!x, rfl⟩⟩, ?_, rfl, Bool.noConfusion, rfl, Bool.noConfusion⟩
  intro y
  exact ⟨⟨y, rfl⟩, ⟨!y, (Bool.not_not y).symm⟩⟩

end TrackB
