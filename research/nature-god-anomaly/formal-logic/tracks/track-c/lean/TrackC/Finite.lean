import TrackC.Foundations

namespace TrackC

universe u v x r
variable {W : Type u} {A : Type v} {Z : Type x} {D : Type r}
variable {m : Decision W A Z} {R : Records D W}

/-- Ordered exhaustive lists and executable tests for the primitive relations. -/
structure FiniteData (m : Decision W A Z) (R : Records D W) where
  worlds : List W
  actions : List A
  outcomes : List Z
  worldMem : ∀ w, w ∈ worlds
  actionMem : ∀ a, a ∈ actions
  outcomeMem : ∀ z, z ∈ outcomes
  compatDec : (d : D) → (w : W) → Decidable (R.K d w)
  availDec : (w : W) → (a : A) → Decidable (m.Avail w a)
  outDec : (w : W) → (a : A) → (z : Z) → Decidable (m.Out w a z)
  goalDec : (z : Z) → Decidable (m.G z)

private def decideAll (p : T → Prop) (test : (t : T) → Decidable (p t)) :
    (xs : List T) → Decidable (∀ t ∈ xs, p t)
  | [] => .isTrue (fun _ member => nomatch member)
  | t :: ts =>
    match test t, decideAll p test ts with
    | .isFalse no, _ => .isFalse (fun yes => no (yes t (.head _)))
    | .isTrue _, .isFalse no => .isFalse (fun yes => no (fun x member => yes x (.tail _ member)))
    | .isTrue head, .isTrue tail => .isTrue (fun _ member =>
      match member with
      | .head _ => head
      | .tail _ rest => tail _ rest)

private def decideSome (p : T → Prop) (test : (t : T) → Decidable (p t)) :
    (xs : List T) → Decidable (∃ t, t ∈ xs ∧ p t)
  | [] => .isFalse (fun ⟨_, member, _⟩ => nomatch member)
  | t :: ts =>
    match test t with
    | .isTrue yes => .isTrue ⟨t, .head _, yes⟩
    | .isFalse no =>
      match decideSome p test ts with
      | .isTrue found => .isTrue (found.elim fun x ⟨mem, yes⟩ => ⟨x, .tail _ mem, yes⟩)
      | .isFalse noTail => .isFalse (fun ⟨x, mem, yes⟩ =>
        match mem with
        | .head _ => no yes
        | .tail _ rest => noTail ⟨x, rest, yes⟩)

private def decideSafe (f : FiniteData m R) (w : W) (a : A) : Decidable (m.Safe w a) :=
  match f.availDec w a with
  | .isFalse no => .isFalse (fun safe => no safe.1)
  | .isTrue available =>
    match decideSome (m.Out w a) (f.outDec w a) f.outcomes with
    | .isFalse no => .isFalse (fun ⟨_, ⟨z, out⟩, _⟩ => no ⟨z, f.outcomeMem z, out⟩)
    | .isTrue found =>
      let test := fun y =>
        letI := f.outDec w a y
        letI := f.goalDec y
        inferInstanceAs (Decidable (m.Out w a y → m.G y))
      match decideAll (fun y => m.Out w a y → m.G y) test f.outcomes with
      | .isFalse no => .isFalse (fun safe => no (fun y _ => safe.2.2 y))
      | .isTrue good => .isTrue ⟨available, found.elim fun z h => ⟨z, h.2⟩,
          fun y => good y (f.outcomeMem y)⟩

private def decideCommon (f : FiniteData m R) (d : D) (a : A) : Decidable (CommonSafe m R d a) :=
  let test := fun w =>
    letI := f.compatDec d w
    letI := decideSafe f w a
    inferInstanceAs (Decidable (R.K d w → m.Safe w a))
  match decideAll (fun w => R.K d w → m.Safe w a) test f.worlds with
  | .isFalse no => .isFalse (fun good => no (fun w _ => good w))
  | .isTrue yes => .isTrue (fun w => yes w (f.worldMem w))

private def firstPassing (p : T → Prop) (test : (t : T) → Decidable (p t)) : List T → Option T
  | [] => none
  | t :: ts =>
    match test t with
    | .isTrue _ => some t
    | .isFalse _ => firstPassing p test ts

private theorem firstPassingSound (p : T → Prop) (test : (t : T) → Decidable (p t))
    (xs : List T) (a : T) : firstPassing p test xs = some a → p a := by
  induction xs with
  | nil => intro found; cases found
  | cons t ts ih =>
    unfold firstPassing
    cases test t with
    | isTrue yes => exact fun found => Option.some.inj found ▸ yes
    | isFalse _ => exact ih

private theorem firstPassingYes (p : T → Prop) (test : (t : T) → Decidable (p t))
    (t : T) (ts : List T) (yes : p t) : firstPassing p test (t :: ts) = some t := by
  unfold firstPassing
  cases test t with
  | isTrue _ => rfl
  | isFalse no => exact False.elim (no yes)

private theorem firstPassingNo (p : T → Prop) (test : (t : T) → Decidable (p t))
    (t : T) (ts : List T) (no : ¬p t) : firstPassing p test (t :: ts) = firstPassing p test ts := by
  change (match test t with
    | .isTrue _ => some t
    | .isFalse _ => firstPassing p test ts) = firstPassing p test ts
  cases test t with
  | isTrue yes => exact False.elim (no yes)
  | isFalse _ => rfl

private theorem firstPassingComplete (p : T → Prop) (test : (t : T) → Decidable (p t))
    (xs : List T) (a : T) : a ∈ xs → p a → ∃ b, firstPassing p test xs = some b := by
  intro mem yes
  induction mem with
  | head ts => exact ⟨a, firstPassingYes p test a ts yes⟩
  | tail t _ ih =>
    match test t with
    | .isTrue good => exact ⟨t, firstPassingYes p test t _ good⟩
    | .isFalse no => exact ih.elim fun b found => ⟨b, (firstPassingNo p test t _ no).trans found⟩

/-- First action in the supplied order that is safe in every compatible world. -/
def findSafeAction (f : FiniteData m R) (d : D) : Option A :=
  firstPassing (CommonSafe m R d) (decideCommon f d) f.actions

theorem thmFiniteSound (f : FiniteData m R) (d : D) (a : A)
    (found : findSafeAction f d = some a) : CommonSafe m R d a :=
  firstPassingSound (CommonSafe m R d) (decideCommon f d) f.actions a found

theorem thmFiniteComplete (f : FiniteData m R) (d : D)
    (safe : ∃ a, CommonSafe m R d a) : ∃ a, findSafeAction f d = some a :=
  let ⟨a, good⟩ := safe
  firstPassingComplete (CommonSafe m R d) (decideCommon f d) f.actions a (f.actionMem a) good

theorem thmFiniteNone (f : FiniteData m R) (d : D) :
    findSafeAction f d = none ↔ ¬ ∃ a, CommonSafe m R d a := by
  constructor
  · intro missing existsSafe
    obtain ⟨a, found⟩ := thmFiniteComplete f d existsSafe
    have impossible : (none : Option A) = some a := missing.symm.trans found
    cases impossible
  · intro noSafe
    cases found : findSafeAction f d with
    | none => rfl
    | some a => exact False.elim (noSafe ⟨a, thmFiniteSound f d a found⟩)

def finitePolicy (f : FiniteData m R) (fallback : A) (d : D) : A :=
  (findSafeAction f d).getD fallback

theorem thmPolicyFinite (f : FiniteData m R) (fallback : A) :
    (∃ policy, SafePolicy m R policy) ↔ LocalSafe m R := by
  refine ⟨thmPolicyNecessity m R, fun localSafe => ⟨finitePolicy f fallback, ?_⟩⟩
  intro d reachable
  obtain ⟨a, found⟩ := thmFiniteComplete f d (localSafe d reachable)
  unfold finitePolicy
  rw [found]
  exact thmFiniteSound f d a found

def finiteReachablePolicy (f : FiniteData m R) (localSafe : LocalSafe m R)
    (d : {d // R.Reach d}) : A :=
  (findSafeAction f d.val).get ((thmFiniteComplete f d.val (localSafe d.val d.property)).elim
    fun _ found => Option.isSome_of_eq_some found)

theorem thmPolicyFiniteReachable (f : FiniteData m R) :
    (∃ policy, ReachableSafePolicy m R policy) ↔ LocalSafe m R := by
  refine ⟨fun ⟨policy, safe⟩ d reachable => ⟨policy ⟨d, reachable⟩, safe ⟨d, reachable⟩⟩, ?_⟩
  intro localSafe
  refine ⟨finiteReachablePolicy f localSafe, fun d => ?_⟩
  exact thmFiniteSound f d.val _ (Option.some_get _).symm

/-- For callers with unvalidated records, reject records without any compatible world. -/
def findRealizedSafeAction (f : FiniteData m R) (d : D) : Option A :=
  match decideSome (R.K d) (f.compatDec d) f.worlds with
  | .isFalse _ => none
  | .isTrue _ => findSafeAction f d

theorem thmFiniteRealizedSound (f : FiniteData m R) (d : D) (a : A) :
    findRealizedSafeAction f d = some a → (∃ w, R.K d w) ∧ CommonSafe m R d a := by
  unfold findRealizedSafeAction
  cases decideSome (R.K d) (f.compatDec d) f.worlds with
  | isFalse _ => intro found; cases found
  | isTrue realized =>
    exact fun found => ⟨realized.elim fun w mem => ⟨w, mem.2⟩, thmFiniteSound f d a found⟩

theorem thmFiniteRealizedComplete (f : FiniteData m R) (d : D)
    (realized : ∃ w, R.K d w) (safe : ∃ a, CommonSafe m R d a) :
    ∃ a, findRealizedSafeAction f d = some a := by
  unfold findRealizedSafeAction
  cases decideSome (R.K d) (f.compatDec d) f.worlds with
  | isTrue _ => exact thmFiniteComplete f d safe
  | isFalse empty =>
    exact False.elim (empty (realized.elim fun w compatible => ⟨w, f.worldMem w, compatible⟩))

end TrackC
