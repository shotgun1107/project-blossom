namespace TrackC

universe u v x r s

/-- Terminal actions at one decision time. Outcomes can be nondeterministic. -/
structure Decision (W : Type u) (A : Type v) (Z : Type x) where
  Avail : W → A → Prop
  Out : W → A → Z → Prop
  G : Z → Prop

/-- Records available before the terminal action. -/
structure Records (D : Type r) (W : Type u) where
  Reach : D → Prop
  K : D → W → Prop

def Decision.Safe (m : Decision W A Z) (w : W) (a : A) : Prop :=
  m.Avail w a ∧ (∃ z, m.Out w a z) ∧ (∀ z, m.Out w a z → m.G z)

/-- This condition can be checked against a raw record model. -/
def Records.Realized (R : Records D W) : Prop :=
  ∀ d, R.Reach d → ∃ w, R.K d w

def CommonSafe (m : Decision W A Z) (R : Records D W) (d : D) (a : A) : Prop :=
  ∀ w, R.K d w → m.Safe w a

def LocalSafe (m : Decision W A Z) (R : Records D W) : Prop :=
  ∀ d, R.Reach d → ∃ a, CommonSafe m R d a

def SafePolicy (m : Decision W A Z) (R : Records D W) (policy : D → A) : Prop :=
  ∀ d, R.Reach d → CommonSafe m R d (policy d)

def ReachableSafePolicy (m : Decision W A Z) (R : Records D W)
    (policy : {d // R.Reach d} → A) : Prop :=
  ∀ d, CommonSafe m R d.val (policy d)

theorem thmPolicyNecessity (m : Decision W A Z) (R : Records D W) :
    (∃ policy, SafePolicy m R policy) → LocalSafe m R :=
  fun ⟨policy, safe⟩ d reachable => ⟨policy d, safe d reachable⟩

/-- Only choice is needed when the domain consists of reachable records. -/
theorem thmPolicyReachableClassical (m : Decision W A Z) (R : Records D W) :
    (∃ policy, ReachableSafePolicy m R policy) ↔ LocalSafe m R :=
  ⟨fun ⟨policy, safe⟩ d reachable => ⟨policy ⟨d, reachable⟩, safe ⟨d, reachable⟩⟩,
   fun localSafe =>
      ⟨fun d => Classical.choose (localSafe d.val d.property),
       fun d => Classical.choose_spec (localSafe d.val d.property)⟩⟩

/-- Extension to every record needs a total default rule and a way to test reachability. -/
theorem thmPolicyClassicalWithDefault (m : Decision W A Z) (R : Records D W)
    (defaultPolicy : D → A) : (∃ policy, SafePolicy m R policy) ↔ LocalSafe m R := by
  classical
  refine ⟨thmPolicyNecessity m R, ?_⟩
  intro localSafe
  obtain ⟨policy, safe⟩ := (thmPolicyReachableClassical m R).mpr localSafe
  refine ⟨fun d => if h : R.Reach d then policy ⟨d, h⟩ else defaultPolicy d, ?_⟩
  intro d reachable
  change CommonSafe m R d (if h : R.Reach d then policy ⟨d, h⟩ else defaultPolicy d)
  rw [dite_eq_left reachable]
  exact safe ⟨d, reachable⟩

/-- For the PI's total domain, an inhabitant of the action type is a sufficient default. -/
theorem thmPolicyClassical (m : Decision W A Z) (R : Records D W) (fallback : A) :
    (∃ policy, SafePolicy m R policy) ↔ LocalSafe m R :=
  thmPolicyClassicalWithDefault m R (fun _ => fallback)

theorem thmPolicyClassicalExact (m : Decision W A Z) (R : Records D W) :
    (∃ policy, SafePolicy m R policy) ↔ (LocalSafe m R ∧ Nonempty (D → A)) :=
  ⟨fun ⟨policy, safe⟩ => ⟨thmPolicyNecessity m R ⟨policy, safe⟩, ⟨policy⟩⟩,
   fun ⟨localSafe, ⟨fallback⟩⟩ => (thmPolicyClassicalWithDefault m R fallback).mpr localSafe⟩

theorem ceTotalWithoutDefault :
    let R : Records Unit Unit := ⟨fun _ => False, fun _ _ => False⟩
    let m : Decision Unit Empty Unit := ⟨fun _ _ => False, fun _ _ _ => False, fun _ => True⟩
    R.Realized ∧ LocalSafe m R ∧ ¬(∃ policy, SafePolicy m R policy) :=
  ⟨fun _ h => False.elim h, fun _ h => False.elim h,
   fun ⟨policy, _⟩ => nomatch policy ()⟩

def Records.Refines (new : Records E W) (old : Records D W) (project : E → D) : Prop :=
  ∀ e, new.Reach e → old.Reach (project e) ∧ ∀ w, new.K e w → old.K (project e) w

theorem thmRefine (m : Decision W A Z) (old : Records D W) (new : Records E W)
    (project : E → D) (refines : new.Refines old project)
    (policy : D → A) (safe : SafePolicy m old policy) :
    SafePolicy m new (fun e => policy (project e)) :=
  fun e reachable w compatible =>
    let projected := refines e reachable
    safe (project e) projected.1 w (projected.2 w compatible)

/-- The chosen action's safety is assumed to transfer along compatible transitions. -/
def PreservesChosenAction (old : Decision W A Z) (new : Decision V B Y)
    (oldR : Records D W) (newR : Records E V) (project : E → D)
    (transition : W → V → Prop) (adapt : E → A → B) (policy : D → A) : Prop :=
  ∀ e w v, newR.Reach e → oldR.K (project e) w → newR.K e v → transition w v →
    old.Safe w (policy (project e)) → new.Safe v (adapt e (policy (project e)))

/-- Composition lemma for an already-established transfer of the chosen action's safety. -/
theorem thmPolicyTransport (old : Decision W A Z) (new : Decision V B Y)
    (oldR : Records D W) (newR : Records E V) (project : E → D)
    (transition : W → V → Prop) (adapt : E → A → B) (policy : D → A)
    (safe : SafePolicy old oldR policy)
    (reachable : ∀ e, newR.Reach e → oldR.Reach (project e))
    (cover : ∀ e v, newR.Reach e → newR.K e v → ∃ w, oldR.K (project e) w ∧ transition w v)
    (preserve : PreservesChosenAction old new oldR newR project transition adapt policy) :
    SafePolicy new newR (fun e => adapt e (policy (project e))) :=
  fun e reach v compatible =>
    let ⟨w, oldCompatible, step⟩ := cover e v reach compatible
    preserve e w v reach oldCompatible compatible step
      (safe (project e) (reachable e reach) w oldCompatible)

/-- Under the other hypotheses, the composition premise is equivalent to the new guarantee. -/
theorem thmPolicyTransportIff (old : Decision W A Z) (new : Decision V B Y)
    (oldR : Records D W) (newR : Records E V) (project : E → D)
    (transition : W → V → Prop) (adapt : E → A → B) (policy : D → A)
    (safe : SafePolicy old oldR policy)
    (reachable : ∀ e, newR.Reach e → oldR.Reach (project e))
    (cover : ∀ e v, newR.Reach e → newR.K e v → ∃ w, oldR.K (project e) w ∧ transition w v) :
    PreservesChosenAction old new oldR newR project transition adapt policy ↔
      SafePolicy new newR (fun e => adapt e (policy (project e))) :=
  ⟨thmPolicyTransport old new oldR newR project transition adapt policy safe reachable cover,
   fun guarantees e _ v reach _ compatible _ _ => guarantees e reach v compatible⟩

/-- Conditions on the underlying relations, applicable before any policy is chosen. -/
structure PrimitiveTransport (old : Decision W A Z) (new : Decision V B Y)
    (transition : W → V → Prop) (adapt : E → A → B) (outcomes : Z → Y → Prop) : Prop where
  avail : ∀ e w v a, transition w v → old.Avail w a → new.Avail v (adapt e a)
  existsOut : ∀ e w v a, transition w v → (∃ z, old.Out w a z) → ∃ y, new.Out v (adapt e a) y
  outBack : ∀ e w v a y, transition w v → new.Out v (adapt e a) y →
    ∃ z, old.Out w a z ∧ outcomes z y
  goal : ∀ z y, outcomes z y → old.G z → new.G y

theorem thmPolicyTransportPrimitive (old : Decision W A Z) (new : Decision V B Y)
    (oldR : Records D W) (newR : Records E V) (project : E → D)
    (transition : W → V → Prop) (adapt : E → A → B) (outcomes : Z → Y → Prop) (policy : D → A)
    (safe : SafePolicy old oldR policy)
    (reachable : ∀ e, newR.Reach e → oldR.Reach (project e))
    (cover : ∀ e v, newR.Reach e → newR.K e v → ∃ w, oldR.K (project e) w ∧ transition w v)
    (primitive : PrimitiveTransport old new transition adapt outcomes) :
    SafePolicy new newR (fun e => adapt e (policy (project e))) := by
  apply thmPolicyTransport old new oldR newR project transition adapt policy safe reachable cover
  intro e w v _ _ _ step oldSafe
  refine ⟨primitive.avail e w v _ step oldSafe.1, primitive.existsOut e w v _ step oldSafe.2.1, ?_⟩
  intro y allowed
  obtain ⟨z, oldAllowed, related⟩ := primitive.outBack e w v _ y step allowed
  exact primitive.goal z y related (oldSafe.2.2 z oldAllowed)

theorem thmGoalMonotone (m : Decision W A Z) (R : Records D W) (goal : Z → Prop)
    (weaken : ∀ z, m.G z → goal z) (policy : D → A) (safe : SafePolicy m R policy) :
    SafePolicy { m with G := goal } R policy :=
  fun d reachable w compatible =>
    let ⟨available, outcome, good⟩ := safe d reachable w compatible
    ⟨available, outcome, fun z allowed => weaken z (good z allowed)⟩

end TrackC
