import TrackC.Models

namespace TrackC

/-- At the action time, the first bit is the origin and the second is the reserve. -/
def reserveDecision : Decision (Bool × Bool) Unit Unit :=
  ⟨fun w _ => w.2 = true, fun w _ _ => w.2 = true, fun _ => True⟩

def inspect (paid : Bool) (w : Bool) : Bool × (Bool × Bool) :=
  (w, (w, !paid))

def inspectionRecord (paid : Bool) : Records Bool (Bool × Bool) :=
  ⟨fun _ => True, fun d v => ∃ w, inspect paid w = (d, v)⟩

def skipRecord : Records Unit (Bool × Bool) :=
  ⟨fun _ => True, fun _ v => v.2 = true⟩

def optionalFreeRecord : Records (Option Bool) (Bool × Bool) where
  Reach := fun _ => True
  K := fun d v => match d with
    | none => skipRecord.K () v
    | some label => (inspectionRecord false).K label v

theorem inspectionRealized (paid : Bool) : (inspectionRecord paid).Realized :=
  fun d _ => ⟨(d, !paid), d, rfl⟩

theorem inspectionIdentifies (paid : Bool) (d : Bool) (v : Bool × Bool) :
    (inspectionRecord paid).K d v → v.1 = d :=
  fun ⟨_, step⟩ =>
    (congrArg (fun p : Bool × (Bool × Bool) => p.2.1) step).symm.trans
      (congrArg Prod.fst step)

theorem costOptionalFree : skipRecord.Realized ∧ optionalFreeRecord.Realized ∧
    SafePolicy reserveDecision skipRecord (fun _ => ()) ∧
    SafePolicy reserveDecision optionalFreeRecord (fun _ => ()) ∧
    optionalFreeRecord.Refines skipRecord (fun _ => ()) := by
  have refineFree : optionalFreeRecord.Refines skipRecord (fun _ => ()) := by
    intro d _
    refine ⟨trivial, ?_⟩
    cases d with
    | none => exact fun _ reserve => reserve
    | some label =>
      intro v compatible
      obtain ⟨w, step⟩ := compatible
      exact (congrArg (fun p : Bool × (Bool × Bool) => p.2.2) step).symm
  have skipSafe : SafePolicy reserveDecision skipRecord (fun _ => ()) :=
    fun _ _ _ reserve => ⟨reserve, ⟨(), reserve⟩, fun _ _ => trivial⟩
  exact ⟨fun _ _ => ⟨(false, true), rfl⟩,
    fun d hit => match d with
      | none => ⟨(false, true), rfl⟩
      | some label => inspectionRealized false label hit,
    skipSafe, thmRefine _ _ _ _ refineFree _ skipSafe, refineFree⟩

theorem ceMandatoryCost : (inspectionRecord true).Realized ∧
    (∀ d v, (inspectionRecord true).K d v → v.1 = d) ∧
    ¬ (inspectionRecord true).Refines skipRecord (fun _ => ()) ∧
    ¬ (∃ policy, SafePolicy reserveDecision (inspectionRecord true) policy) :=
  ⟨inspectionRealized true, inspectionIdentifies true,
   fun refine => Bool.noConfusion ((refine false trivial).2 (false, false) ⟨false, rfl⟩),
   fun ⟨_, safe⟩ =>
    Bool.noConfusion (safe false trivial (false, false) ⟨false, rfl⟩).1⟩

/-- The new terminal outcome also records a receipt carrying the origin bit. -/
def receiptDecision : Decision (Bool × Bool) Unit Bool :=
  ⟨reserveDecision.Avail, fun w a y => reserveDecision.Out w a () ∧ y = w.1, fun _ => True⟩

theorem freeInspectionTransport : (inspectionRecord false).Realized ∧
    SafePolicy receiptDecision (inspectionRecord false) (fun _ => ()) := by
  let transition : (Bool × Bool) → (Bool × Bool) → Prop := Eq
  let outcome : Unit → Bool → Prop := fun _ _ => True
  have primitives : PrimitiveTransport reserveDecision receiptDecision transition
      (fun (_ : Bool) a => a) outcome := by
    refine ⟨?_, ?_, ?_, fun _ _ _ _ => trivial⟩
    · intro _ w v a step available
      change w = v at step
      exact step ▸ available
    · intro _ w v a step ⟨(), allowed⟩
      change w = v at step
      exact ⟨v.1, step ▸ allowed, rfl⟩
    · intro _ w v a y step allowed
      change w = v at step
      exact ⟨(), step.symm ▸ allowed.1, trivial⟩
  refine ⟨inspectionRealized false, thmPolicyTransportPrimitive reserveDecision receiptDecision
    skipRecord (inspectionRecord false) (fun _ => ()) transition (fun _ a => a) outcome
    (fun _ => ()) costOptionalFree.2.2.1 (fun _ _ => trivial) ?_ primitives⟩
  intro d v _ ⟨w, inspected⟩
  exact ⟨(w, true), rfl, congrArg Prod.snd inspected⟩

inductive SceneResult where
  | harmed | sheltered | dispelled | victory
  deriving DecidableEq, Repr

def sceneResult (w : Bool) : Move → SceneResult
  | .left => if w then .harmed else .dispelled
  | .right => if w then .dispelled else .harmed
  | .wait => .sheltered

def scene (goal : SceneResult → Prop) : Decision Bool Move SceneResult :=
  ⟨fun _ _ => True, fun w a z => z = sceneResult w a, goal⟩

theorem sceneSafeExactly (goal : SceneResult → Prop) (w : Bool) (a : Move) :
    (scene goal).Safe w a ↔ goal (sceneResult w a) :=
  ⟨fun h => h.2.2 _ rfl, fun h => ⟨trivial, ⟨_, rfl⟩, fun _ out => out.symm ▸ h⟩⟩

def safeScene : SceneResult → Prop := (· ≠ .harmed)
def dispelScene : SceneResult → Prop := fun z => z = .dispelled ∨ z = .victory
def winScene : SceneResult → Prop := (· = .victory)

def fullRecord : Records Bool Bool := ⟨fun _ => True, fun d w => w = d⟩

theorem ceGoalChange :
    SafePolicy (scene safeScene) oneRecord (fun _ => .wait) ∧
    ¬ (∃ policy, SafePolicy (scene dispelScene) oneRecord policy) ∧
    (∃ policy, SafePolicy (scene dispelScene) fullRecord policy) ∧
    ¬ (∃ policy, SafePolicy (scene winScene) fullRecord policy) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro _ _ w _
    exact (sceneSafeExactly safeScene w .wait).mpr (fun eq => SceneResult.noConfusion eq)
  · intro ⟨policy, safe⟩
    have test (w : Bool) := (sceneSafeExactly dispelScene w (policy ())).mp (safe () trivial w trivial)
    generalize policy () = move at test
    cases move with
    | left => exact (test true).elim SceneResult.noConfusion SceneResult.noConfusion
    | right => exact (test false).elim SceneResult.noConfusion SceneResult.noConfusion
    | wait => exact (test false).elim SceneResult.noConfusion SceneResult.noConfusion
  · let byOrigin : Bool → Move := fun d => if d then .right else .left
    refine ⟨byOrigin, ?_⟩
    intro d _ w compatible
    change w = d at compatible
    subst w
    cases d <;> exact (sceneSafeExactly dispelScene _ _).mpr (Or.inl rfl)
  · intro ⟨policy, safe⟩
    have test := (sceneSafeExactly winScene false (policy false)).mp
      (safe false trivial false rfl)
    generalize policy false = move at test
    cases move <;> exact SceneResult.noConfusion test

end TrackC
