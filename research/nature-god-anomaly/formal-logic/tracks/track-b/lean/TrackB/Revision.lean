import TrackB.Foundation

namespace TrackB

structure Diagnosis where
  truth : Bool
  forecast : Bool
  meter : Bool → Bool

def PrimaryRecord (m : Diagnosis) : Bool × Bool :=
  (m.meter m.truth, m.forecast)

def ExtendedRecord (aux : Diagnosis → Bool) (m : Diagnosis) : (Bool × Bool) × Bool :=
  (PrimaryRecord m, aux m)

def ForecastError (m : Diagnosis) : Prop := m.forecast ≠ m.truth
def MeterError (m : Diagnosis) : Prop := m.meter m.truth ≠ m.truth

def flippedMeterWorld : Diagnosis := ⟨false, false, Bool.not⟩
def mistakenForecastWorld : Diagnosis := ⟨true, false, id⟩

theorem same_record_opposite_faults :
    PrimaryRecord flippedMeterWorld = (true, false) ∧
    PrimaryRecord mistakenForecastWorld = (true, false) ∧
    MeterError flippedMeterWorld ∧ ¬ ForecastError flippedMeterWorld ∧
    ¬ MeterError mistakenForecastWorld ∧ ForecastError mistakenForecastWorld :=
  ⟨rfl, rfl, Bool.noConfusion, fun h => h rfl, fun h => h rfl, Bool.noConfusion⟩

theorem same_record_precludes_error_classifier {m n : Diagnosis}
    (same : PrimaryRecord m = PrimaryRecord n)
    (correctM : ¬ ForecastError m) (wrongN : ForecastError n) :
    ¬ ∃ classify : (Bool × Bool) → Prop,
      (classify (PrimaryRecord m) ↔ ForecastError m) ∧
      (classify (PrimaryRecord n) ↔ ForecastError n) := by
  rintro ⟨classify, classM, classN⟩
  exact correctM (classM.mp (same.symm ▸ classN.mpr wrongN))

theorem faithful_reference_separates {m n : Diagnosis} {aux : Diagnosis → Bool}
    (faithfulM : aux m = m.truth) (faithfulN : aux n = n.truth) (different : m.truth ≠ n.truth) :
    ExtendedRecord aux m ≠ ExtendedRecord aux n :=
  fun eq => different (faithfulM.symm.trans ((congrArg Prod.snd eq).trans faithfulN))

/-- A verified common input can be used if the operative meter maps survive calibration. -/
theorem calibrated_input_separates :
    ExtendedRecord (fun m => m.meter false) flippedMeterWorld ≠
      ExtendedRecord (fun m => m.meter false) mistakenForecastWorld :=
  fun eq => Bool.noConfusion (congrArg Prod.snd eq)

theorem shared_bias_masks_fault :
    ExtendedRecord (fun m => m.meter m.truth) flippedMeterWorld =
      ExtendedRecord (fun m => m.meter m.truth) mistakenForecastWorld ∧
    flippedMeterWorld.truth ≠ mistakenForecastWorld.truth :=
  ⟨rfl, Bool.noConfusion⟩

def RefutedAsSufficient {W : Type} (criterion target : Region W) : Prop :=
  ∃ w, criterion w ∧ ¬ target w

def HasDiscriminator {Test W Record : Type} (read : Test → W → Record)
    (allowed : Region Test) (m n : W) : Prop :=
  ∃ test, allowed test ∧ read test m ≠ read test n

def TestDataMissing {Test W Record : Type} (read : Test → W → Record)
    (allowed acquired : Region Test) (m n : W) : Prop :=
  HasDiscriminator read allowed m n ∧
    ¬ HasDiscriminator read (fun t => allowed t ∧ acquired t) m n

def diagnosticRead (trusted : Bool) (m : Diagnosis) : (Bool × Bool) × Bool :=
  ExtendedRecord (if trusted then Diagnosis.truth else fun x => x.meter x.truth) m

theorem mismatch_criterion_refuted :
    RefutedAsSufficient (fun m => (PrimaryRecord m).1 ≠ m.forecast) ForecastError :=
  ⟨flippedMeterWorld, Bool.noConfusion, same_record_opposite_faults.2.2.2.1⟩

theorem no_discriminator_with_shared_bias_only :
    ¬ HasDiscriminator diagnosticRead (fun t => t = false) flippedMeterWorld mistakenForecastWorld := by
  rintro ⟨test, rfl, different⟩
  exact different shared_bias_masks_fault.1

theorem admissible_discrimination_data_missing :
    TestDataMissing diagnosticRead (fun _ => True) (fun t => t = false)
      flippedMeterWorld mistakenForecastWorld := by
  refine ⟨⟨true, True.intro, ?_⟩, ?_⟩
  · exact faithful_reference_separates rfl rfl Bool.noConfusion
  · rintro ⟨test, ⟨_, acquired⟩, different⟩
    exact no_discriminator_with_shared_bias_only ⟨test, acquired, different⟩

def PredictsOn {Q : Type} (domain : Region Q) (prediction truth : Q → Bool) : Prop :=
  ∀ q, domain q → prediction q = truth q

/-- A repair on a prespecified condition preserves correct predictions elsewhere. -/
theorem validated_repair_preserves_outside {Q : Type} {condition : Region Q}
    (classify : (q : Q) → Decidable (condition q))
    {old revised truth : Q → Bool}
    (validates : PredictsOn condition revised truth)
    (preserves : ∀ q, ¬ condition q → revised q = old q)
    (oldCorrect : PredictsOn (fun q => ¬ condition q) old truth) :
    PredictsOn (fun _ => True) revised truth := by
  intro q _
  cases classify q with
  | isTrue inside => exact validates q inside
  | isFalse outside => exact (preserves q outside).trans (oldCorrect q outside)

inductive RevisionCase where
  | ordinary | incident | replication

def wet (q : RevisionCase) : Bool :=
  match q with
  | .ordinary => false
  | .incident | .replication => true

def patchIncident (q : RevisionCase) : Bool :=
  match q with
  | .incident => true
  | .ordinary | .replication => false

def trainingCases (q : RevisionCase) : Prop := q = .ordinary ∨ q = .incident

theorem same_retrofit_different_transfer :
    PredictsOn trainingCases patchIncident wet ∧
    PredictsOn trainingCases wet patchIncident ∧
    (∀ q, q ≠ .replication → patchIncident q = wet q) ∧
    patchIncident .replication ≠ wet .replication := by
  have agrees : ∀ q, q ≠ .replication → patchIncident q = wet q := by
    intro q notReplication
    cases q with
    | ordinary => rfl
    | incident => rfl
    | replication => exact False.elim (notReplication rfl)
  refine ⟨?_, ?_, agrees, Bool.noConfusion⟩
  · rintro _ (rfl | rfl) <;> rfl
  · rintro _ (rfl | rfl) <;> rfl

end TrackB
