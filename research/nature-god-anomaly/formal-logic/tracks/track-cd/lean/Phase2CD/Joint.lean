import Phase2CD.Policy
import Phase2CD.Intervention

namespace Phase2CD
namespace Joint

set_option maxRecDepth 10000

inductive Observer where
  | protector
  deriving DecidableEq

inductive Move where
  | test | seal | answer (direct : Bool)
  deriving DecidableEq

inductive Key where
  | before | informed (harm : Bool) | noReading | terminal
  deriving DecidableEq

inductive State where
  | before (direct : Bool)
  | after (direct : Bool) (reading : Reading Bool) (residentHurt sealed : Bool) (reserve : Nat)
  | terminal (correct secured : Bool)

inductive Aim where
  | identify | protect | both
  deriving DecidableEq

structure Setup where
  screened : Bool
  cost : Nat

def channel (direct : Bool) : WarningChannel :=
  if direct then .direct else .mediated

def readout (direct : Bool) (test : WarningTest) : Readout Observer WarningTest Bool :=
  match test with
  | .passive => warningReadout .protector test 0 (.received (warningHarm (channel direct) passiveSafeInput))
  | .meaningShift =>
    warningReadout .protector test 1 (.received (warningHarm (channel direct) controlledMeaningInput))
  | _ => warningReadout .protector test 1 .notRun

def receivedKey (reading : Reading Bool) : Key :=
  match reading with
  | .received b => .informed b
  | _ => .noReading

def available (configuration : Setup) : State → Move → Bool
  | .before _, .test => decide (configuration.cost ≤ 1)
  | .before _, .seal => true
  | .after .., .answer _ => true
  | _, _ => false

def out (configuration : Setup) : State → Move → List State
  | .before direct, .test =>
    let observation := (readout direct .meaningShift).reading
    let harm := observation = .received true
    [.after direct observation (!configuration.screened && decide harm) false (1 - configuration.cost)]
  | .before direct, .seal => [.after direct .notRun false true 0]
  | .after direct _ _ sealed reserve, .answer guessed =>
    [.terminal (decide (guessed = direct)) (sealed || (reserve > 0))]
  | _, _ => []

/-- The diagnostic apparatus reports a physical bit. Screening changes its
impact on residents, not its recorded output. Reserve 1 funds sealing. -/
def arena (configuration : Setup) (aim : Aim) : Arena State Key Move where
  initial := [.before false, .before true]
  key
    | .before _ => .before
    | .after _ reading .. => receivedKey reading
    | .terminal .. => .terminal
  stopped
    | .terminal .. => true
    | _ => false
  available := available configuration
  out := out configuration
  unharmed
    | .after _ _ hurt .. => decide (aim = .identify) || !hurt
    | _ => true
  withinBudget := fun _ => true
  goal
    | .terminal correct secured =>
      (decide (aim = .protect) || correct) && (decide (aim = .identify) || secured)
    | _ => false

theorem importsWarning :
    readout false .passive = readout true .passive ∧
    (warningExperiment true).support .mediated .meaningShift false ∧
    (warningExperiment true).support .direct .meaningShift true :=
  ⟨rfl, common_meaning_test_splits.1, common_meaning_test_splits.2.1⟩

theorem meaning_readout_iff (direct y : Bool) :
    (readout direct .meaningShift).reading = .received y ↔
      (warningExperiment true).support (channel direct) .meaningShift y := by
  change Reading.received (warningHarm (channel direct) controlledMeaningInput) =
    Reading.received y ↔ (warningExperiment true).support (channel direct) .meaningShift y
  constructor
  · intro h
    exact ⟨by simp [warningExperiment, warningEnabled],
      ⟨(controlledMeaningInput, y), ⟨by simp [warningInputs], Reading.received.inj h⟩, rfl⟩⟩
  · rintro ⟨_, ⟨⟨i, output⟩, ⟨mem, harm⟩, same⟩⟩
    have exactInput : i = controlledMeaningInput := List.mem_singleton.mp mem
    subst i
    exact congrArg Reading.received (harm.trans same)

theorem recordSensitivity :
    let recorded := readout false .meaningShift
    let r : Record Observer WarningTest Bool := ⟨1, [recorded]⟩
    let relabel := { r with trackingId := 2 }
    let flipped := { r with entries := [{ recorded with reading := .received true }] }
    r.view .protector = relabel.view .protector ∧
    (r.view .protector).map (receivedKey ∘ Readout.reading) ≠
      (flipped.view .protector).map (receivedKey ∘ Readout.reading) ∧
    receivedKey (.received false) ≠ receivedKey .lost := by decide

private def keys : List Key := [.before, .informed false, .informed true, .noReading, .terminal]
private def moves : List Move := [.test, .seal, .answer false, .answer true]

private theorem find_iff (configuration : Setup) (aim : Aim) :
    ((arena configuration aim).findTable 2 keys moves .seal).isSome = true ↔
      ∃ π, (arena configuration aim).Wins 2 π := by
  rw [← Arena.findTable_iff _ _ keys moves .seal
    (by rintro (_ | (_ | _) | _ | _) <;> decide)
    (by rintro (_ | _ | (_ | _)) <;> decide)]
  cases (arena configuration aim).findTable 2 keys moves .seal <;> simp

theorem jointPositive : ∃ π, (arena ⟨true, 0⟩ .both).Wins 2 π :=
  (find_iff _ _).mp (by decide)

theorem jointExposure :
    (∃ π, (arena ⟨false, 0⟩ .identify).Wins 2 π) ∧
    (∃ π, (arena ⟨false, 0⟩ .protect).Wins 2 π) ∧
    ¬ ∃ π, (arena ⟨false, 0⟩ .both).Wins 2 π := by
  exact ⟨(find_iff _ _).mp (by decide), (find_iff _ _).mp (by decide),
    fun win => Bool.noConfusion ((find_iff _ _).mpr win)⟩

theorem jointCost :
    (∃ π, (arena ⟨true, 1⟩ .identify).Wins 2 π) ∧
    (∃ π, (arena ⟨true, 1⟩ .protect).Wins 2 π) ∧
    ¬ ∃ π, (arena ⟨true, 1⟩ .both).Wins 2 π := by
  exact ⟨(find_iff _ _).mp (by decide), (find_iff _ _).mp (by decide),
    fun win => Bool.noConfusion ((find_iff _ _).mpr win)⟩

inductive Fault where
  | instrument | interpretation | mechanism
  deriving DecidableEq

/-- Nominal: form=false, meaning=true, behavior follows meaning, and the
mediated channel is used. The fault mutates one element of that process. -/
def diagnosisPhysical (fault : Fault) : Bool :=
  let understood := decide (fault ≠ .interpretation)
  let mechanism := if fault = .mechanism then WarningChannel.surface else .mediated
  warningHarm mechanism ⟨false, understood, understood⟩

def diagnosisLogged (fault : Fault) : Reading Bool :=
  let physical := diagnosisPhysical fault
  .received (if fault = .instrument then !physical else physical)

theorem same_failure_transcript :
    (∀ fault, diagnosisLogged fault = .received true) ∧
    diagnosisPhysical .instrument ≠ diagnosisPhysical .mechanism ∧
    diagnosisPhysical .interpretation = diagnosisPhysical .mechanism := by
  exact ⟨by intro fault; cases fault <;> rfl, by decide, rfl⟩

end Joint
end Phase2CD
