import Phase2CD.Memory

namespace Phase2CD

/-- State may carry a trace, but only key is given to the controller.
Successor lists enumerate physical possibilities even when some are harmful. -/
structure Arena (S K A : Type) where
  initial : List S
  key : S → K
  stopped : S → Bool
  available : S → A → Bool
  out : S → A → List S
  unharmed : S → Bool
  withinBudget : S → Bool
  goal : S → Bool

def Arena.good {S K A : Type} (t : Arena S K A) (s : S) : Prop :=
  t.unharmed s = true ∧ t.withinBudget s = true

/-- An admissible prefix may reach an unsafe state. Its last choice may then
be stuck. Only permitted edges, rather than prospective success, filter it. -/
inductive Arena.Prefix {S K A : Type} (t : Arena S K A) (π : K → A) :
    Nat → List S → S → Prop
  | initial {s : S} : s ∈ t.initial → Prefix t π 0 [s] s
  | step {i : Nat} {h : List S} {s u : S} :
      Prefix t π i h s → t.stopped s = false →
      t.available s (π (t.key s)) = true → u ∈ t.out s (π (t.key s)) →
      Prefix t π (i + 1) (h ++ [u]) u

def Arena.compatible {S K A : Type} (t : Arena S K A) (π : K → A)
    (horizon : Nat) (key : K) (s : S) : Prop :=
  ∃ i ≤ horizon, ∃ h, t.Prefix π i h s ∧ t.key s = key

/-- At the horizon or an explicit stop, the terminal goal is checked.
An unavailable move or an empty successor list before then is failure. -/
def Arena.WinsFrom {S K A : Type} (t : Arena S K A) (π : K → A) :
    Nat → S → Prop
  | 0, s => t.good s ∧ t.goal s = true
  | n + 1, s =>
      t.good s ∧ (if t.stopped s then t.goal s = true else
        let a := π (t.key s)
        t.available s a = true ∧ t.out s a ≠ [] ∧
        ∀ u ∈ t.out s a, t.WinsFrom π n u)

def Arena.Wins {S K A : Type} (t : Arena S K A) (n : Nat) (π : K → A) : Prop :=
  t.initial ≠ [] ∧ ∀ s ∈ t.initial, t.WinsFrom π n s

/-- The trace of states and its local success condition, including failed attempts. -/
inductive Arena.MaxRun {S K A : Type} (t : Arena S K A) (π : K → A) :
    Nat → S → List S → Prop → Prop
  | horizon (s : S) : MaxRun t π 0 s [s] (t.good s ∧ t.goal s = true)
  | stopped {n : Nat} {s : S} : t.stopped s = true →
      MaxRun t π (n + 1) s [s] (t.good s ∧ t.goal s = true)
  | blocked {n : Nat} {s : S} : t.stopped s = false →
      t.available s (π (t.key s)) = false → MaxRun t π (n + 1) s [s] False
  | empty {n : Nat} {s : S} : t.stopped s = false →
      t.available s (π (t.key s)) = true → t.out s (π (t.key s)) = [] →
      MaxRun t π (n + 1) s [s] False
  | step {n : Nat} {s u : S} {tail : List S} {ok : Prop} : t.stopped s = false →
      t.available s (π (t.key s)) = true → u ∈ t.out s (π (t.key s)) →
      MaxRun t π n u tail ok → MaxRun t π (n + 1) s (s :: tail) (t.good s ∧ ok)

theorem Arena.max_run_exists {S K A : Type} (t : Arena S K A) (π : K → A)
    (n : Nat) (s : S) : ∃ h ok, t.MaxRun π n s h ok := by
  induction n generalizing s with
  | zero => exact ⟨_, _, .horizon s⟩
  | succ n ih =>
    cases hs : t.stopped s with
    | true => exact ⟨_, _, .stopped hs⟩
    | false =>
      cases ha : t.available s (π (t.key s)) with
      | false => exact ⟨_, _, .blocked hs ha⟩
      | true =>
        cases ho : t.out s (π (t.key s)) with
        | nil => exact ⟨_, _, .empty hs ha ho⟩
        | cons u us =>
          obtain ⟨h, ok, run⟩ := ih u
          exact ⟨s :: h, _, .step hs ha (ho ▸ List.mem_cons_self) run⟩

theorem Arena.max_run_iff {S K A : Type} (t : Arena S K A) (π : K → A)
    (n : Nat) (s : S) : t.WinsFrom π n s ↔ ∀ h ok, t.MaxRun π n s h ok → ok := by
  constructor
  · intro win h ok run
    induction run with
    | horizon _ => exact win
    | stopped hs => simpa only [Arena.WinsFrom, hs, ite_true] using win
    | blocked hs ha => simp [Arena.WinsFrom, hs, ha] at win
    | empty hs _ ho => simp [Arena.WinsFrom, hs, ho] at win
    | step hs _ hu _ ih =>
      simp only [Arena.WinsFrom, hs, Bool.false_eq_true, ite_false] at win
      exact ⟨win.1, ih (win.2.2.2 _ hu)⟩
  · intro all
    induction n generalizing s with
    | zero => exact all _ _ (.horizon s)
    | succ n ih =>
      cases hs : t.stopped s with
      | true => simpa only [Arena.WinsFrom, hs, ite_true] using all _ _ (.stopped hs)
      | false =>
        simp only [Arena.WinsFrom, hs, Bool.false_eq_true, ite_false]
        have ha : t.available s (π (t.key s)) = true := by
          cases h : t.available s (π (t.key s)) with
          | true => rfl
          | false => exact (all _ _ (.blocked hs h)).elim
        have ho : t.out s (π (t.key s)) ≠ [] := fun h => all _ _ (.empty hs ha h)
        obtain ⟨u, hu⟩ := List.exists_mem_of_ne_nil _ ho
        obtain ⟨h, ok, run⟩ := t.max_run_exists π n u
        refine ⟨(all _ _ (.step hs ha hu run)).1, ha, ho, ?_⟩
        exact fun v hv => ih v (fun y p suffix => (all _ _ (.step hs ha hv suffix)).2)

def Arena.acceptsFrom {S K A : Type} (t : Arena S K A) (π : K → A) :
    Nat → S → Bool
  | 0, s => t.unharmed s && t.withinBudget s && t.goal s
  | n + 1, s =>
      t.unharmed s && t.withinBudget s &&
      (if t.stopped s then t.goal s else
        let a := π (t.key s)
        t.available s a && !(t.out s a).isEmpty &&
        (t.out s a).all (t.acceptsFrom π n))

theorem Arena.acceptsFrom_iff {S K A : Type} (t : Arena S K A) (π : K → A)
    (n : Nat) (s : S) : t.acceptsFrom π n s = true ↔ t.WinsFrom π n s := by
  induction n generalizing s with
  | zero => simp [Arena.acceptsFrom, Arena.WinsFrom, Arena.good, and_assoc]
  | succ n ih =>
    cases hs : t.stopped s <;>
      simp [Arena.acceptsFrom, Arena.WinsFrom, Arena.good, hs, List.all_eq_true,
        ih, and_assoc]

def Arena.accepts {S K A : Type} (t : Arena S K A) (n : Nat) (π : K → A) : Bool :=
  !t.initial.isEmpty && t.initial.all (t.acceptsFrom π n)

theorem Arena.accepts_iff {S K A : Type} (t : Arena S K A) (n : Nat) (π : K → A) :
    t.accepts n π = true ↔ t.Wins n π := by
  simp [Arena.accepts, Arena.Wins, List.all_eq_true, Arena.acceptsFrom_iff]

def tables {K A : Type} [DecidableEq K] (choices : List A) (fallback : A) :
    List K → List (K → A)
  | [] => [fun _ => fallback]
  | k :: ks => (tables choices fallback ks).flatMap fun tail =>
      choices.map fun a => fun q => if q = k then a else tail q

private theorem table_agrees {K A : Type} [DecidableEq K] (choices : List A)
    (complete : ∀ a, a ∈ choices) (fallback : A) (π : K → A) (keys : List K) :
    ∃ σ ∈ tables choices fallback keys, ∀ k ∈ keys, σ k = π k := by
  induction keys with
  | nil => exact ⟨fun _ => fallback, by simp [tables], by simp⟩
  | cons k ks ih =>
    obtain ⟨σ, hσ, agree⟩ := ih
    refine ⟨fun q => if q = k then π k else σ q, ?_, ?_⟩
    · exact List.mem_flatMap.mpr ⟨σ, hσ, List.mem_map.mpr ⟨π k, complete _, rfl⟩⟩
    · intro q hq
      by_cases same : q = k
      · simp [same]
      · have tail : q ∈ ks := (List.mem_cons.mp hq).resolve_left same
        simp [same, agree q tail]

def Arena.findTable {S K A : Type} [DecidableEq K] (t : Arena S K A) (n : Nat)
    (keys : List K) (choices : List A) (fallback : A) : Option (K → A) :=
  (tables choices fallback keys).find? (t.accepts n)

theorem Arena.findTable_iff {S K A : Type} [DecidableEq K] (t : Arena S K A) (n : Nat)
    (keys : List K) (choices : List A) (fallback : A)
    (allKeys : ∀ k, k ∈ keys) (allMoves : ∀ a, a ∈ choices) :
    t.findTable n keys choices fallback ≠ none ↔ ∃ π, t.Wins n π := by
  constructor
  · intro found
    unfold Arena.findTable at found
    cases h : (tables choices fallback keys).find? (t.accepts n) with
    | none => exact False.elim (found h)
    | some π => exact ⟨π, (t.accepts_iff n π).mp (List.find?_some h)⟩
  · rintro ⟨π, win⟩
    obtain ⟨σ, hσ, agree⟩ := table_agrees choices allMoves fallback π keys
    have same : σ = π := funext fun k => agree k (allKeys k)
    unfold Arena.findTable
    intro missing
    exact List.find?_eq_none.mp missing σ hσ ((t.accepts_iff n σ).mpr (same ▸ win))

theorem Arena.findTable_runs_iff {S K A : Type} [DecidableEq K] (t : Arena S K A) (n : Nat)
    (keys : List K) (choices : List A) (fallback : A)
    (allKeys : ∀ k, k ∈ keys) (allMoves : ∀ a, a ∈ choices) :
    t.findTable n keys choices fallback ≠ none ↔
      ∃ π, t.initial ≠ [] ∧ ∀ s ∈ t.initial, ∀ h ok, t.MaxRun π n s h ok → ok := by
  rw [t.findTable_iff n keys choices fallback allKeys allMoves]
  simp only [Arena.Wins, Arena.max_run_iff]

/-- Local path transfer on a fixed step clock. Every new successor is matched
from the same old state carried from the preceding step. -/
structure PathTransfer {S S' K K' A : Type} (old : Arena S K A)
    (new : Arena S' K' A) (q : K' → K) (rel : S → S' → Prop) where
  initial : ∀ u ∈ new.initial, ∃ s ∈ old.initial, rel s u
  observe : ∀ s u, rel s u → q (new.key u) = old.key s
  stop : ∀ s u, rel s u → new.stopped u = old.stopped s
  available : ∀ s u a, rel s u → old.available s a = true → new.available u a = true
  progress : ∀ s u a, rel s u → old.out s a ≠ [] → new.out u a ≠ []
  back : ∀ s u a, rel s u → ∀ v ∈ new.out u a, ∃ r ∈ old.out s a, rel r v
  harm : ∀ s u, rel s u → old.unharmed s = true → new.unharmed u = true
  budget : ∀ s u, rel s u → old.withinBudget s = true → new.withinBudget u = true
  goal : ∀ s u, rel s u → old.goal s = true → new.goal u = true

theorem PathTransfer.from_state {S S' K K' A : Type} {old : Arena S K A}
    {new : Arena S' K' A} {q : K' → K} {rel : S → S' → Prop}
    (sim : PathTransfer old new q rel) (π : K → A) (n : Nat) {s : S} {u : S'}
    (hrel : rel s u) (win : old.WinsFrom π n s) : new.WinsFrom (π ∘ q) n u := by
  have good : ∀ {s u}, rel s u → old.good s → new.good u :=
    fun hr hg => ⟨sim.harm _ _ hr hg.1, sim.budget _ _ hr hg.2⟩
  induction n generalizing s u with
  | zero => exact ⟨good hrel win.1, sim.goal _ _ hrel win.2⟩
  | succ n ih =>
    cases hs : old.stopped s with
    | true =>
      have hu : new.stopped u = true := (sim.stop _ _ hrel).trans hs
      simp only [Arena.WinsFrom, hs, hu, ite_true] at win ⊢
      exact ⟨good hrel win.1, sim.goal _ _ hrel win.2⟩
    | false =>
      have hu : new.stopped u = false := (sim.stop _ _ hrel).trans hs
      simp only [Arena.WinsFrom, hs, hu, Bool.false_eq_true, ite_false,
        Function.comp_apply, sim.observe _ _ hrel] at win ⊢
      refine ⟨good hrel win.1, sim.available _ _ _ hrel win.2.1,
        sim.progress _ _ _ hrel win.2.2.1, ?_⟩
      intro v hv
      obtain ⟨r, hr, next⟩ := sim.back _ _ _ hrel v hv
      exact ih next (win.2.2.2 r hr)

theorem PathTransfer.wins {S S' K K' A : Type} {old : Arena S K A}
    {new : Arena S' K' A} {q : K' → K} {rel : S → S' → Prop}
    (sim : PathTransfer old new q rel) (realized : new.initial ≠ [])
    (π : K → A) (n : Nat) (win : old.Wins n π) : new.Wins n (π ∘ q) :=
  ⟨realized, fun u hu => by
    obtain ⟨s, hs, hrel⟩ := sim.initial u hu
    exact sim.from_state π n hrel (win.2 s hs)⟩

/-- A complete-state planner may choose anew at every state and depth. -/
def Arena.Solvable {S K A : Type} (t : Arena S K A) : Nat → S → Prop
  | 0, s => t.good s ∧ t.goal s = true
  | n + 1, s =>
      t.good s ∧ (if t.stopped s then t.goal s = true else
        ∃ a, t.available s a = true ∧ t.out s a ≠ [] ∧
          ∀ u ∈ t.out s a, t.Solvable n u)

def Arena.ClockWinsFrom {S K A : Type} (t : Arena S K A) (π : Nat → K → A) :
    Nat → S → Prop
  | 0, s => t.good s ∧ t.goal s = true
  | n + 1, s =>
      t.good s ∧ (if t.stopped s then t.goal s = true else
        let a := π (n + 1) (t.key s)
        t.available s a = true ∧ t.out s a ≠ [] ∧
          ∀ u ∈ t.out s a, t.ClockWinsFrom π n u)

/-- Ordered successor multiplicity and identity may vary; support in public
keys, move permissions and the immediate tests on a state must agree. -/
structure Compression {S K A : Type} (t : Arena S K A) where
  harm : ∀ s u, t.key s = t.key u → t.unharmed s = t.unharmed u
  budget : ∀ s u, t.key s = t.key u → t.withinBudget s = t.withinBudget u
  goal : ∀ s u, t.key s = t.key u → t.goal s = t.goal u
  stop : ∀ s u, t.key s = t.key u → t.stopped s = t.stopped u
  available : ∀ s u a, t.key s = t.key u → t.available s a = t.available u a
  follow : ∀ s u a, t.key s = t.key u →
    ∀ r ∈ t.out s a, ∃ v ∈ t.out u a, t.key r = t.key v

private def Viable {S K A : Type} (t : Arena S K A) (n : Nat) (s : S) (a : A) : Prop :=
  t.available s a = true ∧ t.out s a ≠ [] ∧ ∀ u ∈ t.out s a, t.Solvable n u

private theorem Compression.move {S K A : Type} {t : Arena S K A} (c : Compression t)
    {n : Nat} {s u : S} {a : A} (same : t.key s = t.key u)
    (transfer : ∀ r v, t.key r = t.key v → t.Solvable n r → t.Solvable n v)
    (win : Viable t n s a) : Viable t n u a := by
  refine ⟨(c.available _ _ _ same).symm.trans win.1, ?_, ?_⟩
  · obtain ⟨r, hr⟩ := List.exists_mem_of_ne_nil _ win.2.1
    obtain ⟨v, hv, _⟩ := c.follow _ _ _ same r hr
    intro empty
    simp [empty] at hv
  · intro v hv
    obtain ⟨r, hr, eq⟩ := c.follow _ _ _ same.symm v hv
    exact transfer r v eq.symm (win.2.2 r hr)

theorem Compression.solvable {S K A : Type} {t : Arena S K A} (c : Compression t)
    (n : Nat) (s u : S) (same : t.key s = t.key u) (win : t.Solvable n s) :
    t.Solvable n u := by
  have good : ∀ s u, t.key s = t.key u → t.good s → t.good u := by
    intro s u same h
    simpa only [Arena.good, c.harm _ _ same, c.budget _ _ same] using h
  induction n generalizing s u with
  | zero => exact ⟨good s u same win.1, (c.goal _ _ same).symm.trans win.2⟩
  | succ n ih =>
    have stop := c.stop _ _ same
    cases hs : t.stopped s with
    | true =>
      have hu := stop.symm.trans hs
      simp only [Arena.Solvable, hs, hu, ite_true] at win ⊢
      exact ⟨good s u same win.1, (c.goal _ _ same).symm.trans win.2⟩
    | false =>
      have hu := stop.symm.trans hs
      simp only [Arena.Solvable, hs, hu, Bool.false_eq_true, ite_false] at win ⊢
      obtain ⟨a, ha⟩ := win.2
      exact ⟨good s u same win.1, a, c.move same (fun r v h w => ih r v h w) ha⟩

theorem Compression.clock_policy {S K A : Type} {t : Arena S K A} (c : Compression t)
    (fallback : A) : ∃ π : Nat → K → A, ∀ n s, t.Solvable n s → t.ClockWinsFrom π n s := by
  classical
  let witness (n : Nat) (k : K) := ∃ s, t.key s = k ∧ t.good s ∧
    t.stopped s = false ∧ ∃ a, Viable t n s a
  let π : Nat → K → A := fun n k =>
    match n with
    | 0 => fallback
    | m + 1 => if h : witness m k then Classical.choose (Classical.choose_spec h).2.2.2
      else fallback
  refine ⟨π, ?_⟩
  intro n
  induction n with
  | zero => exact fun _ win => win
  | succ n ih =>
    intro s win
    cases hs : t.stopped s with
    | true => simpa only [Arena.ClockWinsFrom, Arena.Solvable, hs, ite_true] using win
    | false =>
      simp only [Arena.ClockWinsFrom, Arena.Solvable, hs, Bool.false_eq_true, ite_false] at win ⊢
      have present : witness n (t.key s) := ⟨s, rfl, win.1, hs, win.2⟩
      have selected : Viable t n (Classical.choose present) (π (n + 1) (t.key s)) := by
        simp only [π, dite_eq_left present]
        exact Classical.choose_spec (Classical.choose_spec present).2.2.2
      have viable := c.move (Classical.choose_spec present).1 (c.solvable n) selected
      exact ⟨win.1, viable.1, viable.2.1, fun u hu => ih u (viable.2.2 u hu)⟩

theorem Arena.clock_sound {S K A : Type} (t : Arena S K A) (π : Nat → K → A)
    (n : Nat) (s : S) (win : t.ClockWinsFrom π n s) : t.Solvable n s := by
  induction n generalizing s with
  | zero => exact win
  | succ n ih =>
    cases hs : t.stopped s with
    | true => simpa only [Arena.ClockWinsFrom, Arena.Solvable, hs, ite_true] using win
    | false =>
      simp only [Arena.ClockWinsFrom, Arena.Solvable, hs, Bool.false_eq_true, ite_false] at win ⊢
      exact ⟨win.1, π (n + 1) (t.key s), win.2.1, win.2.2.1,
        fun u hu => ih u (win.2.2.2 u hu)⟩

theorem Compression.policy_iff {S K A : Type} {t : Arena S K A} (c : Compression t)
    (fallback : A) (n : Nat) :
    (∃ π, ∀ s ∈ t.initial, t.ClockWinsFrom π n s) ↔ ∀ s ∈ t.initial, t.Solvable n s := by
  constructor
  · rintro ⟨π, win⟩ s hs
    exact t.clock_sound π n s (win s hs)
  · intro win
    obtain ⟨π, works⟩ := c.clock_policy fallback
    exact ⟨π, fun s hs => works n s (win s hs)⟩

namespace Merge

inductive Move where
  | restart | protect (bit : Bool)
  deriving DecidableEq

inductive Key where
  | before (bit : Bool) | after (reading : Reading Bool) | terminal

inductive State where
  | before (bit : Bool) | after (bit : Bool) | terminal (success : Bool)

/-- A recorded bit is truthful before restart; only the current memory changes.
No inspect action is provided after restart, and all moves have zero cost. -/
def arena (retain : Bool) : Arena State Key Move where
  initial := [.before false, .before true]
  key
    | .before bit => .before bit
    | .after bit => .after (restartReading retain (.received bit))
    | .terminal _ => .terminal
  stopped
    | .terminal _ => true
    | _ => false
  available
    | .before _, .restart | .after _, .protect _ => true
    | _, _ => false
  out
    | .before bit, .restart => [.after bit]
    | .after bit, .protect answer => [.terminal (decide (bit = answer))]
    | _, _ => []
  unharmed := fun _ => true
  withinBudget := fun _ => true
  goal
    | .terminal success => success
    | _ => false

def retainPolicy : Key → Move
  | .after (.received bit) => .protect bit
  | _ => .restart

private theorem needs_bit (π : Key → Move) (bit : Bool)
    (win : (arena false).WinsFrom π 2 (.before bit)) : π (.after .lost) = .protect bit := by
  cases first : π (.before bit) with
  | protect _ => simp [arena, Arena.WinsFrom, first] at win
  | restart =>
    cases next : π (.after .lost) with
    | restart => simp [arena, Arena.WinsFrom, restartReading, first, next] at win
    | protect answer =>
      have same : bit = answer := by
        simpa [arena, Arena.WinsFrom, Arena.good, restartReading, first, next] using win
      rw [same]

theorem mergeLosesPolicy : (arena true).Wins 2 retainPolicy ∧ ¬ ∃ π, (arena false).Wins 2 π := by
  constructor
  · refine ⟨by simp [arena], ?_⟩
    simp [arena, Arena.WinsFrom, Arena.good, retainPolicy, restartReading]
  · rintro ⟨π, _, win⟩
    have left := needs_bit π false (win (.before false) (by simp [arena]))
    have right := needs_bit π true (win (.before true) (by simp [arena]))
    exact Move.noConfusion (left.symm.trans right) (fun impossible => Bool.noConfusion impossible)

/-- The equivalent decision problem with one clockless key. Its only
successful sequence is restart and then protect. -/
def unclocked : Arena State Unit Move :=
  { arena true with initial := [.before false], key := fun _ => () }

theorem clockMatters :
    (∃ π, unclocked.ClockWinsFrom π 2 (.before false)) ∧ ¬ ∃ π, unclocked.Wins 2 π := by
  constructor
  · exact ⟨fun n _ => if n = 2 then .restart else .protect false, by
      simp [unclocked, arena, Arena.ClockWinsFrom, Arena.good]⟩
  · rintro ⟨π, _, h⟩
    have win := h (.before false) (by simp [unclocked])
    cases hm : π () <;> simp [unclocked, arena, Arena.WinsFrom, hm] at win

end Merge

end Phase2CD
