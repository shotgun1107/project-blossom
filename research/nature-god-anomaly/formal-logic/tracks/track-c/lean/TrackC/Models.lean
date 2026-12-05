import TrackC.Finite

namespace TrackC

inductive Move where
  | left | right | wait
  deriving DecidableEq, Repr

def oneRecord : Records Unit W := ⟨fun _ => True, fun _ _ => True⟩

theorem oneRecordRealized (w : W) : (oneRecord : Records Unit W).Realized :=
  fun _ _ => ⟨w, True.intro⟩

def boolDecision (wins : W → A → Bool) : Decision W A Bool :=
  ⟨fun _ _ => True, fun w a z => z = wins w a, fun z => z = true⟩

theorem safeBoolDecision (wins : W → A → Bool) (w : W) (a : A) :
    (boolDecision wins).Safe w a ↔ wins w a = true :=
  ⟨fun safe => safe.2.2 (wins w a) rfl,
   fun good => ⟨True.intro, ⟨wins w a, rfl⟩, fun _ allowed => allowed.trans good⟩⟩

def splitWins (w : Bool) : Move → Bool
  | .left => !w
  | .right => w
  | .wait => false

def waitWins (w : Bool) : Move → Bool
  | .left => !w
  | .right => w
  | .wait => true

theorem ceWorldwiseSplit :
    (∀ w, ∃ a, (boolDecision splitWins).Safe w a) ∧
    ¬ (∃ policy, SafePolicy (boolDecision splitWins) oneRecord policy) := by
  constructor
  · intro w
    cases w
    · exact ⟨.left, (safeBoolDecision splitWins false .left).mpr rfl⟩
    · exact ⟨.right, (safeBoolDecision splitWins true .right).mpr rfl⟩
  · intro ⟨policy, safe⟩
    have first := (safeBoolDecision splitWins false (policy ())).mp (safe () trivial false trivial)
    have second := (safeBoolDecision splitWins true (policy ())).mp (safe () trivial true trivial)
    generalize policy () = move at first second
    cases move with
    | left => cases second
    | right => cases first
    | wait => cases first

theorem ceSharedWait : SafePolicy (boolDecision waitWins) oneRecord (fun _ => .wait) ∧
    ¬ (∃ identify : Unit → Bool, ∀ w, identify () = w) :=
  ⟨fun _ _ w _ => (safeBoolDecision waitWins w .wait).mpr rfl,
   fun ⟨_, correct⟩ => Bool.noConfusion ((correct false).symm.trans (correct true))⟩

def splitWorlds : List Bool := [false, true]

def moveOrder : List Move := [.left, .right, .wait]

def boolModelData (wins : Bool → Move → Bool) :
    FiniteData (boolDecision wins) (oneRecord : Records Unit Bool) where
  worlds := splitWorlds
  actions := moveOrder
  outcomes := splitWorlds
  worldMem := fun w => match w with
    | false => .head _
    | true => .tail _ (.head _)
  actionMem := fun a => match a with
    | .left => .head _
    | .right => .tail _ (.head _)
    | .wait => .tail _ (.tail _ (.head _))
  outcomeMem := fun z => match z with
    | false => .head _
    | true => .tail _ (.head _)
  compatDec := fun _ _ => .isTrue True.intro
  availDec := fun _ _ => .isTrue True.intro
  outDec := fun w a z => inferInstanceAs (Decidable (z = wins w a))
  goalDec := fun z => inferInstanceAs (Decidable (z = true))

theorem finiteModelOutputs :
    findSafeAction (boolModelData splitWins) () = none ∧
    findSafeAction (boolModelData waitWins) () = some .wait := ⟨rfl, rfl⟩

def tripleWins (w a : Move) : Bool :=
  match w with
  | .left => !decide (a = .wait)
  | .right => !decide (a = .left)
  | .wait => !decide (a = .right)

theorem ceTriple :
    (∀ w v, ∃ a, (boolDecision tripleWins).Safe w a ∧ (boolDecision tripleWins).Safe v a) ∧
    ¬ (∃ policy, SafePolicy (boolDecision tripleWins) oneRecord policy) := by
  constructor
  · intro w v
    cases w <;> cases v <;>
      first
      | exact ⟨.left, (safeBoolDecision _ _ _).mpr rfl, (safeBoolDecision _ _ _).mpr rfl⟩
      | exact ⟨.right, (safeBoolDecision _ _ _).mpr rfl, (safeBoolDecision _ _ _).mpr rfl⟩
      | exact ⟨.wait, (safeBoolDecision _ _ _).mpr rfl, (safeBoolDecision _ _ _).mpr rfl⟩
  · intro ⟨policy, safe⟩
    have test (w : Move) := (safeBoolDecision tripleWins w (policy ())).mp (safe () trivial w trivial)
    generalize policy () = move at test
    cases move with
    | left => exact Bool.noConfusion (test .right)
    | right => exact Bool.noConfusion (test .wait)
    | wait => exact Bool.noConfusion (test .left)

def emptyInfo : Records Unit Unit := ⟨fun _ => True, fun _ _ => False⟩

def emptyOut : Decision Unit Unit Unit := ⟨fun _ _ => True, fun _ _ _ => False, fun _ => False⟩

def ignoresExistence (m : Decision W A Z) (w : W) (a : A) : Prop :=
  m.Avail w a ∧ ∀ z, m.Out w a z → m.G z

theorem ceVacuousInfo :
    ¬emptyInfo.Realized ∧ SafePolicy emptyOut emptyInfo (fun _ => ()) ∧ ¬emptyOut.Safe () () :=
  ⟨fun realized => (realized () trivial).elim (fun _ impossible => impossible),
   fun _ _ _ impossible => False.elim impossible,
   fun safe => safe.2.1.elim (fun _ impossible => impossible)⟩

theorem ceVacuousOut : (oneRecord : Records Unit Unit).Realized ∧
    (∀ d, (oneRecord : Records Unit Unit).Reach d → ∀ w, oneRecord.K d w →
      ignoresExistence emptyOut w ()) ∧ ¬ (∃ policy, SafePolicy emptyOut oneRecord policy) :=
  ⟨oneRecordRealized (), fun _ _ _ _ => ⟨True.intro, fun _ impossible => False.elim impossible⟩,
   fun ⟨_, safe⟩ => (safe () trivial () trivial).2.1.elim (fun _ impossible => impossible)⟩

theorem finiteRejectsEmptyInfo :
    let data : FiniteData emptyOut emptyInfo := {
      worlds := [()], actions := [()], outcomes := [()]
      worldMem := fun () => .head _, actionMem := fun () => .head _, outcomeMem := fun () => .head _
      compatDec := fun _ _ => .isFalse id, availDec := fun _ _ => .isTrue trivial
      outDec := fun _ _ _ => .isFalse id, goalDec := fun _ => .isFalse id }
    findSafeAction data () = some () ∧ findRealizedSafeAction data () = none := ⟨rfl, rfl⟩

theorem ceOneGoodOutcomeInsufficient :
    let uncertain : Decision Unit Unit Bool := ⟨fun _ _ => True, fun _ _ _ => True, (· = true)⟩
    (∃ z, uncertain.Out () () z ∧ uncertain.G z) ∧
      ¬ (∃ policy, SafePolicy uncertain oneRecord policy) :=
  ⟨⟨true, True.intro, rfl⟩, fun ⟨_, safe⟩ =>
    Bool.noConfusion ((safe () trivial () trivial).2.2 false trivial)⟩

/-- Refinement cannot add a world that the old policy did not have to protect. -/
theorem ceRefineWithoutInclusion :
    let old : Records Unit Bool := ⟨fun _ => True, fun _ w => w = false⟩
    let m := boolDecision splitWins
    old.Realized ∧ (oneRecord : Records Unit Bool).Realized ∧
    SafePolicy m old (fun _ => .left) ∧ ¬ (∃ policy, SafePolicy m oneRecord policy) :=
  ⟨fun _ _ => ⟨false, rfl⟩, oneRecordRealized false,
   fun _ _ _ compatible => compatible.symm ▸ (safeBoolDecision splitWins false .left).mpr rfl,
   ceWorldwiseSplit.2⟩

/-- An included but formerly unreachable record need not have a working action. -/
theorem ceRefineWithoutReach :
    let old : Records Bool Bool := ⟨fun d => d = false, fun d w => d = true ∨ w = false⟩
    let m := boolDecision splitWins
    old.Realized ∧ (oneRecord : Records Unit Bool).Realized ∧
    (∀ w, (oneRecord : Records Unit Bool).K () w → old.K true w) ∧
    SafePolicy m old (fun _ => .left) ∧ ¬ (∃ policy, SafePolicy m oneRecord policy) :=
  ⟨fun _ _ => ⟨false, Or.inr rfl⟩, oneRecordRealized false, fun _ _ => Or.inl rfl,
   fun _ reach _ compatible => compatible.elim
      (fun yes => False.elim (Bool.noConfusion (reach.symm.trans yes)))
      (fun eq => eq.symm ▸ (safeBoolDecision splitWins false .left).mpr rfl),
   ceWorldwiseSplit.2⟩

end TrackC
