import Phase2CD.Trace

namespace Phase2CD

/-- Permission and execution existence are separate. The observer's only input is read. -/
structure Experiment (World Test Run Output : Type) where
  enabled : World → Test → Prop
  runs : World → Test → Run → Prop
  read : Run → Output

def Experiment.support {W J H Y : Type} (e : Experiment W J H Y)
    (w : W) (j : J) (y : Y) : Prop :=
  e.enabled w j ∧ ∃ h, e.runs w j h ∧ e.read h = y

def SharedTest {J Y : Type} (enabled : Bool → J → Prop) (support : Bool → J → Y → Prop)
    (j : J) : Prop :=
  enabled false j ∧ enabled true j ∧ (∃ y, support false j y) ∧ ∃ y, support true j y

def Separates {J Y : Type} (support : Bool → J → Y → Prop) (j : J) : Prop :=
  ∀ y, support false j y → support true j y → False

theorem one_test_iff {J Y : Type} (enabled : Bool → J → Prop)
    (support : Bool → J → Y → Prop) [∀ j y, Decidable (support false j y)] :
    (∃ j, SharedTest enabled support j ∧
      ∃ decode : Y → Bool, ∀ w y, support w j y → decode y = w) ↔
    ∃ j, SharedTest enabled support j ∧ Separates support j := by
  constructor
  · rintro ⟨j, shared, decode, correct⟩
    exact ⟨j, shared, fun y left right =>
      Bool.noConfusion ((correct false y left).symm.trans (correct true y right))⟩
  · rintro ⟨j, shared, separate⟩
    refine ⟨j, shared, fun y => if support false j y then false else true, ?_⟩
    intro w y hy
    cases w
    · exact ite_eq_left hy
    · exact ite_eq_right (fun hl => separate y hl hy)

theorem unequal_support_not_one_test :
    ∃ supports : Bool → Unit → Bool → Prop,
      (∃ j y, supports false j y ∧ ¬supports true j y) ∧
      (∀ j, SharedTest (fun _ _ => True) supports j) ∧
      ¬∃ j, Separates supports j := by
  refine ⟨fun w _ y => w = false ∨ y = false, ⟨(), true, Or.inl rfl, by decide⟩,
    fun _ => ⟨trivial, trivial, ⟨false, Or.inr rfl⟩, ⟨false, Or.inr rfl⟩⟩, ?_⟩
  rintro ⟨j, separate⟩
  exact separate false (Or.inr rfl) (Or.inr rfl)

inductive WarningChannel where
  | surface | mediated | direct
  deriving DecidableEq, Repr

structure WarningInput where
  form : Bool
  meaning : Bool
  action : Bool
  deriving DecidableEq, Repr

def warningHarm (channel : WarningChannel) (input : WarningInput) : Bool :=
  match channel with
  | .surface => !input.form
  | .mediated => !input.action
  | .direct => !input.meaning

inductive WarningTest where
  | passive | meaningShift | naturalMeaningShift | formShift | unsampled
  deriving DecidableEq, Repr

def passiveSafeInput : WarningInput := ⟨true, true, true⟩
def controlledMeaningInput : WarningInput := ⟨true, false, true⟩

/-- The background excludes the manipulable interpretation register. When it is locked,
the intended meaning shift has no permission. An unsampled trial is permitted but has no run. -/
def warningEnabled (adjustable : Bool) (j : WarningTest) : Prop :=
  (j = .meaningShift ∨ j = .naturalMeaningShift) → adjustable = true

def warningInputs : WarningTest → List WarningInput
  | .passive => [passiveSafeInput, ⟨false, false, false⟩]
  | .meaningShift => [controlledMeaningInput]
  | .naturalMeaningShift => [⟨true, false, false⟩]
  | .formShift => [⟨false, true, true⟩]
  | .unsampled => []

def warningReadout {O T : Type} (observer : O) (test : T) (step : Nat)
    (reading : Reading Bool) : Readout O T Bool :=
  ⟨step, .record, observer, test, reading⟩

def warningExperiment (adjustable : Bool) :
    Experiment WarningChannel WarningTest (WarningInput × Bool) Bool where
  enabled _ j := warningEnabled adjustable j
  runs w j h := h.1 ∈ warningInputs j ∧ warningHarm w h.1 = h.2
  read h := h.2

def eligibleInput (adjustable : Bool) (i : WarningInput) : Prop :=
  ∃ j, warningEnabled adjustable j ∧ i ∈ warningInputs j

def warningResponse (channel : WarningChannel) (input : WarningInput) (output : Bool) : Prop :=
  warningHarm channel input = output

/-- The fixed background is implicit in eligible; the factor is shared across the family. -/
def FormOnly (eligible : WarningInput → Prop) (channel : WarningChannel) : Prop :=
  ∃ factor : Bool → Bool → Prop,
    ∀ i, eligible i → ∀ y, warningResponse channel i y ↔ factor i.form y

def MediatedInvariance (eligible : WarningInput → Prop) (channel : WarningChannel) : Prop :=
  ∀ i j, eligible i → eligible j → i.form = j.form → i.action = j.action →
    ∀ y, warningResponse channel i y ↔ warningResponse channel j y

def DirectContrast (eligible : WarningInput → Prop) (channel : WarningChannel) : Prop :=
  ∃ i j, eligible i ∧ eligible j ∧ i.form = j.form ∧ i.action = j.action ∧
    i.meaning ≠ j.meaning ∧ ∃ y, warningResponse channel i y ∧ ¬warningResponse channel j y

theorem surface_factors (eligible : WarningInput → Prop) : FormOnly eligible .surface :=
  ⟨fun f y => (!f) = y, fun _ _ _ => Iff.rfl⟩

theorem mediated_invariant (eligible : WarningInput → Prop) :
    MediatedInvariance eligible .mediated := by
  intro i j _ _ _ sameAction y
  change ((!i.action) = y) ↔ ((!j.action) = y)
  rw [sameAction]

/-- The total-effect comparison changes meaning at fixed form with natural action A=M. -/
theorem mediated_total_effect :
    ∃ i j, eligibleInput true i ∧ eligibleInput true j ∧ i.form = j.form ∧ i.meaning ≠ j.meaning ∧
      i.action = i.meaning ∧ j.action = j.meaning ∧
      warningHarm .mediated i ≠ warningHarm .mediated j := by
  exact ⟨passiveSafeInput, ⟨true, false, false⟩,
    ⟨.passive, fun _ => rfl, List.Mem.head _⟩,
    ⟨.naturalMeaningShift, fun _ => rfl, List.Mem.head _⟩,
    rfl, by decide, rfl, rfl, by decide⟩

theorem direct_contrast : DirectContrast (eligibleInput true) .direct := by
  refine ⟨passiveSafeInput, controlledMeaningInput,
    ⟨.passive, fun _ => rfl, List.Mem.head _⟩,
    ⟨.meaningShift, fun _ => rfl, List.Mem.head _⟩,
    rfl, rfl, by decide, false, rfl, Bool.noConfusion⟩

theorem direct_excludes_factor_and_mediation {eligible : WarningInput → Prop}
    {w : WarningChannel} (contrast : DirectContrast eligible w) :
    ¬FormOnly eligible w ∧ ¬MediatedInvariance eligible w := by
  obtain ⟨i, j, hi, hj, sameForm, sameAction, _, y, yi, yj⟩ := contrast
  refine ⟨?_, fun med => yj ((med i j hi hj sameForm sameAction y).mp yi)⟩
  rintro ⟨factor, h⟩
  apply yj ((h j hj y).mpr ?_)
  rw [← sameForm]
  exact (h i hi y).mp yi

private theorem passive_agrees (i : WarningInput) (h : i ∈ warningInputs .passive) :
    warningHarm .mediated i = warningHarm .direct i := by
  change i ∈ [passiveSafeInput, ⟨false, false, false⟩] at h
  cases h with
  | head => rfl
  | tail _ rest =>
    cases rest with
    | head => rfl
    | tail _ empty => contradiction

private theorem singleton_input {i j : WarningInput} (h : i ∈ [j]) : i = j := by
  cases h with
  | head => rfl
  | tail _ empty => contradiction

theorem passive_channels_coincide (b y : Bool) :
    (warningExperiment b).support .mediated .passive y ↔
    (warningExperiment b).support .direct .passive y := by
  constructor <;> rintro ⟨enabled, ⟨⟨i, output⟩, ⟨member, response⟩, result⟩⟩
  · exact ⟨enabled, ⟨(i, output), ⟨member, (passive_agrees i member).symm.trans response⟩, result⟩⟩
  · exact ⟨enabled, ⟨(i, output), ⟨member, (passive_agrees i member).trans response⟩, result⟩⟩

theorem common_meaning_test_splits :
    (warningExperiment true).support .mediated .meaningShift false ∧
    (warningExperiment true).support .direct .meaningShift true ∧
    ∀ y, (warningExperiment true).support .mediated .meaningShift y →
      (warningExperiment true).support .direct .meaningShift y → False := by
  refine ⟨⟨fun _ => rfl, ⟨(controlledMeaningInput, false), ⟨List.Mem.head _, rfl⟩, rfl⟩⟩,
    ⟨fun _ => rfl, ⟨(controlledMeaningInput, true), ⟨List.Mem.head _, rfl⟩, rfl⟩⟩, ?_⟩
  rintro y ⟨_, ⟨⟨i, a⟩, ⟨hi, ha⟩, ay⟩⟩ ⟨_, ⟨⟨j, b⟩, ⟨hj, hb⟩, by'⟩⟩
  have ei : i = controlledMeaningInput := singleton_input hi
  have ej : j = controlledMeaningInput := singleton_input hj
  subst i j
  exact Bool.noConfusion (ha.trans (ay.trans (by'.symm.trans hb.symm)))

theorem locked_interpreter_and_empty_trial :
    (¬(warningExperiment false).enabled .direct .meaningShift) ∧
    (warningExperiment false).enabled .direct .unsampled ∧
    (∀ y, ¬(warningExperiment false).support .direct .unsampled y) := by
  exact ⟨fun enable => Bool.noConfusion (enable (Or.inl rfl)),
    fun h => False.elim (h.elim WarningTest.noConfusion WarningTest.noConfusion),
    fun _ ⟨_, ⟨_, ⟨h, _⟩, _⟩⟩ => List.not_mem_nil h⟩

theorem locked_channels_coincide (j : WarningTest) (y : Bool) :
    (warningExperiment false).support .mediated j y ↔
    (warningExperiment false).support .direct j y := by
  cases j with
  | passive => exact passive_channels_coincide false y
  | meaningShift =>
    exact ⟨fun h => False.elim (locked_interpreter_and_empty_trial.1 h.1),
      fun h => False.elim (locked_interpreter_and_empty_trial.1 h.1)⟩
  | naturalMeaningShift =>
    exact ⟨fun h => Bool.noConfusion (h.1 (Or.inr rfl)),
      fun h => Bool.noConfusion (h.1 (Or.inr rfl))⟩
  | unsampled =>
    exact ⟨fun ⟨_, ⟨_, ⟨h, _⟩, _⟩⟩ => List.not_mem_nil h |>.elim,
      fun h => (locked_interpreter_and_empty_trial.2.2 y h).elim⟩
  | formShift =>
    constructor <;> rintro ⟨enabled, ⟨⟨i, o⟩, ⟨hi, ok⟩, result⟩⟩ <;>
      have eq : i = ⟨false, true, true⟩ := singleton_input hi <;>
      subst i <;> exact ⟨enabled, ⟨_, ⟨hi, ok⟩, result⟩⟩

structure ReturnOutcome where
  harmed : Bool
  returned : Bool
  deriving DecidableEq, Repr

def survivorRow (outcome : ReturnOutcome) : Option Bool :=
  if outcome.returned then some outcome.harmed else none

def survivorLedger (runs : List ReturnOutcome) : List Bool :=
  runs.filterMap survivorRow

def censusLedger (runs : List ReturnOutcome) : List (Bool × Bool) :=
  runs.map fun run => (run.returned, run.harmed)

theorem survivor_selection_masks_harm :
    ∃ lhs rhs : List ReturnOutcome,
      survivorLedger lhs = [false] ∧ survivorLedger lhs = survivorLedger rhs ∧
      lhs.map ReturnOutcome.returned = rhs.map ReturnOutcome.returned ∧
      (∀ row, row ∈ lhs → row.harmed = false) ∧
      (∃ row, row ∈ rhs ∧ row.harmed = true) ∧ censusLedger lhs ≠ censusLedger rhs := by
  refine ⟨[⟨false, true⟩, ⟨false, false⟩], [⟨false, true⟩, ⟨true, false⟩],
    rfl, rfl, rfl, ?_, ⟨⟨true, false⟩, List.Mem.tail _ (List.Mem.head _), rfl⟩, by decide⟩
  intro row hr
  cases hr with
  | head => rfl
  | tail _ rest =>
    cases rest with
    | head => rfl
    | tail _ empty => contradiction

structure DiagnosticInput where
  encodedMeaning : Bool
  interpreterFlip : Bool
  mechanismFlip : Bool
  meterFlip : Bool
  deriving DecidableEq, Repr

def diagnosticMeaning (d : DiagnosticInput) : Bool := d.encodedMeaning != d.interpreterFlip

def diagnosticHarm (d : DiagnosticInput) : Bool := (!diagnosticMeaning d) != d.mechanismFlip

def diagnosticLedger (d : DiagnosticInput) : Bool := diagnosticHarm d != d.meterFlip

def diagnosticReference (d : DiagnosticInput) : Bool × Bool :=
  (diagnosticMeaning d, diagnosticHarm d)

private def faultCandidates : List DiagnosticInput :=
  [⟨true, false, false, true⟩, ⟨true, true, false, false⟩, ⟨true, false, true, false⟩]

theorem same_warning_failure_three_faults :
    (faultCandidates.map diagnosticLedger = [true, true, true]) ∧
    (faultCandidates.map diagnosticReference = [(true, false), (false, true), (true, true)]) ∧
    (faultCandidates.map (fun d => (diagnosticLedger d, diagnosticLedger d)) =
      [(true, true), (true, true), (true, true)]) := by decide

end Phase2CD
