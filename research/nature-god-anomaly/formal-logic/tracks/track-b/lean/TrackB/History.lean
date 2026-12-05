import TrackB.Foundation

namespace TrackB

inductive State where
  | s | t

/-- The only independent actual primitive is StateAt(n). Actual changes are its adjacent pairs. -/
abbrev ActualHistory := Nat → State
abbrev StepRelation := State → State → Prop
abbrev Route := State × List State

structure HistoryWorld where
  actual : ActualHistory
  criterion : Bool
  next : StepRelation

def Follows (next : StepRelation) (start : State) : List State → Prop
  | [] => True
  | finish :: tail => next start finish ∧ Follows next finish tail

def PermitsPath (w : HistoryWorld) (p : Route) : Prop :=
  Follows w.next p.1 p.2

def RealizesActual (w : HistoryWorld) : Prop :=
  ∀ n, w.next (w.actual n) (w.actual (n + 1))

def actualTail (h : ActualHistory) (start : Nat) : Nat → List State
  | 0 => []
  | length + 1 => h (start + 1) :: actualTail h (start + 1) length

theorem realized_actual_windows_follow (w : HistoryWorld) (realizes : RealizesActual w)
    (start length : Nat) :
    PermitsPath w (w.actual start, actualTail w.actual start length) := by
  induction length generalizing start with
  | zero => exact True.intro
  | succ length ih => exact ⟨realizes start, ih (start + 1)⟩

def HistoryDepends (family : HistoryWorld → Prop) : Prop :=
  ∀ u v, family u → family v → u.actual = v.actual → u.criterion = v.criterion →
    ∀ p, PermitsPath u p ↔ PermitsPath v p

def HistoryGenerated (family : HistoryWorld → Prop) : Prop :=
  ∃ select : ActualHistory → Bool → Region Route,
    ∀ w, family w → ∀ p, PermitsPath w p ↔ select w.actual w.criterion p

/-- The relation-valued selector uses existential image, with empty output on unrealized inputs. -/
theorem history_factorization_iff (family : HistoryWorld → Prop) :
    HistoryDepends family ↔ HistoryGenerated family := by
  constructor
  · intro depends
    refine ⟨fun actual criterion p =>
      ∃ w, family w ∧ w.actual = actual ∧ w.criterion = criterion ∧ PermitsPath w p,
      ?_⟩
    intro w member p
    exact ⟨fun permitted => ⟨w, member, rfl, rfl, permitted⟩,
      fun ⟨v, inFamily, history, criterion, permitted⟩ =>
        (depends v w inFamily member history criterion p).mp permitted⟩
  · rintro ⟨select, factors⟩ u v inU inV history criterion p
    have throughU := factors u inU p
    rw [history, criterion] at throughU
    exact throughU.trans (factors v inV p).symm

def stutterS : ActualHistory := fun _ => .s

def stayedWorld : HistoryWorld :=
  ⟨stutterS, true, fun start finish => finish = start⟩

def branchedWorld : HistoryWorld :=
  ⟨stutterS, true, fun start finish => finish = start ∨ (start = .s ∧ finish = .t)⟩

theorem same_actual_history_different_unrealized_path :
    RealizesActual stayedWorld ∧ RealizesActual branchedWorld ∧
    stayedWorld.actual = branchedWorld.actual ∧ stayedWorld.criterion = branchedWorld.criterion ∧
    (∀ n, branchedWorld.actual n ≠ .t) ∧
    PermitsPath branchedWorld (.s, [.t]) ∧ ¬ PermitsPath stayedWorld (.s, [.t]) :=
  ⟨fun _ => rfl, fun _ => Or.inl rfl, rfl, rfl, fun _ h => State.noConfusion h,
    ⟨Or.inr ⟨rfl, rfl⟩, True.intro⟩, fun h => State.noConfusion h.1⟩

theorem history_dependence_fails_in_realizing_worlds :
    ¬ HistoryDepends RealizesActual := by
  intro depends
  obtain ⟨u, v, history, criterion, _, alternative, forbidden⟩ :=
    same_actual_history_different_unrealized_path
  exact forbidden ((depends stayedWorld branchedWorld u v history criterion (.s, [.t])).mpr alternative)

def selectedSteps (h : ActualHistory) (criterion : Bool) : StepRelation :=
  fun start finish =>
    finish = start ∨
    (∃ n, h n = start ∧ h (n + 1) = finish) ∨
    (start = h 0 ∧ finish = (if criterion then .t else .s))

def selectedWorld (h : ActualHistory) (criterion : Bool) : HistoryWorld :=
  ⟨h, criterion, selectedSteps h criterion⟩

def selectedFamily (w : HistoryWorld) : Prop :=
  ∃ h criterion, w = selectedWorld h criterion

theorem selected_family_realizes_actual {w : HistoryWorld} (member : selectedFamily w) :
    RealizesActual w := by
  obtain ⟨_, _, rfl⟩ := member
  exact fun n => Or.inr (Or.inl ⟨n, rfl, rfl⟩)

theorem selected_family_history_generated : HistoryGenerated selectedFamily := by
  refine ⟨fun h criterion p => Follows (selectedSteps h criterion) p.1 p.2, ?_⟩
  intro w member p
  obtain ⟨_, _, rfl⟩ := member
  exact Iff.rfl

def NonUniqueFuture (w : HistoryWorld) : Prop :=
  ∃ n y z, w.next (w.actual n) y ∧ w.next (w.actual n) z ∧ y ≠ z

theorem history_dependence_with_branching :
    HistoryDepends selectedFamily ∧
    ∃ w, selectedFamily w ∧ RealizesActual w ∧ NonUniqueFuture w := by
  refine ⟨(history_factorization_iff selectedFamily).mpr selected_family_history_generated,
    selectedWorld stutterS true, ⟨stutterS, true, rfl⟩, ?_, ?_⟩
  · exact selected_family_realizes_actual ⟨stutterS, true, rfl⟩
  · exact ⟨0, .s, .t, Or.inl rfl, Or.inr (Or.inr ⟨rfl, rfl⟩),
      fun h => State.noConfusion h⟩

theorem selector_varies_with_actual_primitive :
    PermitsPath (selectedWorld stutterS true) (.s, [.t]) ∧
    ¬ PermitsPath (selectedWorld (fun _ => .t) true) (.s, [.t]) := by
  refine ⟨⟨Or.inr (Or.inr ⟨rfl, rfl⟩), True.intro⟩, ?_⟩
  rintro ⟨h | (⟨_, h, _⟩ | ⟨h, _⟩), _⟩ <;> exact State.noConfusion h

/-- Both different next states extend to infinite histories compatible with the same law. -/
theorem selected_branch_has_two_infinite_runs :
    ∃ run : ActualHistory, run 0 = stutterS 0 ∧ run 1 ≠ stutterS 1 ∧
      (∀ n, selectedSteps stutterS true (stutterS n) (stutterS (n + 1))) ∧
      (∀ n, selectedSteps stutterS true (run n) (run (n + 1))) := by
  refine ⟨fun n => if n = 0 then .s else .t, rfl, (fun h => State.noConfusion h), fun _ => Or.inl rfl, ?_⟩
  intro n
  cases n with
  | zero => exact Or.inr (Or.inr ⟨rfl, rfl⟩)
  | succ _ => exact Or.inl rfl

def SerialDeterministic (w : HistoryWorld) : Prop :=
  ∀ start, ∃ finish, w.next start finish ∧ ∀ other, w.next start other → other = finish

def resetWorld : HistoryWorld :=
  ⟨stutterS, true, fun _ finish => finish = .s⟩

def deterministicPair (w : HistoryWorld) : Prop :=
  w = stayedWorld ∨ w = resetWorld

theorem deterministic_pair_history_dependence_fails :
    (∀ w, deterministicPair w → RealizesActual w ∧ SerialDeterministic w) ∧
    ¬ HistoryDepends deterministicPair := by
  constructor
  · intro w member
    cases member with
    | inl eq =>
      cases eq
      exact ⟨fun _ => rfl, fun start => ⟨start, rfl, fun _ h => h⟩⟩
    | inr eq =>
      cases eq
      exact ⟨fun _ => rfl, fun _ => ⟨.s, rfl, fun _ h => h⟩⟩
  · intro depends
    have eq := depends stayedWorld resetWorld (Or.inl rfl) (Or.inr rfl) rfl rfl (.t, [.s])
    have impossible := (eq.mpr ⟨rfl, True.intro⟩).1
    exact State.noConfusion impossible

end TrackB
