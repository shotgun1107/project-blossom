import TrackC.Foundations

namespace TrackC

inductive Reading (Y : Type u) where
  | value (value : Y)
  | silent
  | notRun
  | lost

/-- Relational profile at a representative. Silence is an explicit observation. -/
def Reading.Fits (obs : I → X → Y → Prop) (silent : I → W → Prop)
    (representative : W → X) (w : W) (test : I) : Reading Y → Prop
  | .value y => obs test (representative w) y
  | .silent => silent test w
  | .notRun | .lost => True

/-- `obs` can be supplied by Track A. `joint` can constrain whole transcripts. -/
structure ProfileObsToRecord (I : Type i) (X : Type x) (Y : Type y) (D : Type d) (W : Type w) where
  obs : I → X → Y → Prop
  representative : W → X
  silent : I → W → Prop
  transcript : D → List (I × Reading Y)
  joint : List (I × Reading Y) → W → Prop
  reach : D → Prop

def ProfileObsToRecord.MarginalFits (bridge : ProfileObsToRecord I X Y D W) (d : D) (w : W) : Prop :=
  ∀ entry ∈ bridge.transcript d, entry.2.Fits bridge.obs bridge.silent bridge.representative w entry.1

def ProfileObsToRecord.toRecords (bridge : ProfileObsToRecord I X Y D W) : Records D W where
  Reach := bridge.reach
  K := fun d w => bridge.MarginalFits d w ∧ bridge.joint (bridge.transcript d) w

theorem profileRecordsRealized (bridge : ProfileObsToRecord I X Y D W)
    (witness : ∀ d, bridge.reach d → ∃ w, bridge.MarginalFits d w ∧
      bridge.joint (bridge.transcript d) w) :
    bridge.toRecords.Realized := witness

def pairedTranscript (first second : Bool) : List (Bool × Reading Bool) :=
  [(false, .value first), (true, .value second)]

def pairedJoint (entries : List (Bool × Reading Bool)) (same : Bool) : Prop :=
  ∃ first second, entries = pairedTranscript first second ∧ (first == second) = same

/-- Project the joint support onto the requested test, existentially hiding the other bit. -/
def pairedObservation (test same bit : Bool) : Prop :=
  if test then ∃ first, (first == bit) = same else ∃ second, (bit == second) = same

def pairedProfile : ProfileObsToRecord Bool Bool Bool Bool Bool where
  obs := pairedObservation
  representative := id
  silent := fun _ _ => False
  transcript := fun d => pairedTranscript false (!d)
  joint := pairedJoint
  reach := fun _ => True

theorem pairedObservationFull (test same bit : Bool) : pairedObservation test same bit := by
  cases test <;> cases same <;> cases bit <;> first | exact ⟨false, rfl⟩ | exact ⟨true, rfl⟩

private theorem pairedReadingsFit (first second w : Bool) (entry : Bool × Reading Bool)
    (mem : entry ∈ pairedTranscript first second) :
    entry.2.Fits pairedObservation (fun _ _ => False) id w entry.1 := by
  cases mem with
  | head => exact pairedObservationFull false w first
  | tail _ next =>
    cases next with
    | head => exact pairedObservationFull true w second
    | tail _ empty => cases empty

/-- Updating the transcript field alone changes the joint input used to compute K. -/
theorem pairedTranscriptCompatibility (read : Bool → List (Bool × Reading Bool))
    (d w first second : Bool) (encoded : read d = pairedTranscript first second) :
    ({ pairedProfile with transcript := read }).toRecords.K d w ↔ (first == second) = w := by
  constructor
  · intro compatible
    obtain ⟨left, right, shape, parity⟩ := compatible.2
    have sameTranscript := encoded.symm.trans shape
    have firstEq := Reading.value.inj (congrArg Prod.snd (List.cons.inj sameTranscript).1)
    have secondEq := Reading.value.inj (congrArg Prod.snd (List.cons.inj (List.cons.inj sameTranscript).2).1)
    calc
      (first == second) = (left == second) := congrArg (fun x => x == second) firstEq
      _ = (left == right) := congrArg (fun y => left == y) secondEq
      _ = w := parity
  · intro parity
    refine ⟨?_, ⟨first, second, encoded, parity⟩⟩
    intro entry member
    exact pairedReadingsFit first second w entry (encoded ▸ member)

theorem ceProfileMarginals : pairedProfile.toRecords.Realized ∧
    (∀ d w, pairedProfile.MarginalFits d w) ∧
    (∀ d w, pairedProfile.toRecords.K d w ↔ d = w) := by
  have compatible (d w : Bool) : pairedProfile.toRecords.K d w ↔ d = w := by
    have parity : (false == !d) = d := by cases d <;> rfl
    exact (pairedTranscriptCompatibility pairedProfile.transcript d w false (!d) rfl).trans
      ⟨fun h => parity.symm.trans h, fun h => parity.trans h⟩
  exact ⟨fun d _ => ⟨d, (compatible d d).mpr rfl⟩,
    fun d w entry member => pairedReadingsFit false (!d) w entry member, compatible⟩

theorem ceProfileTranscriptFlip (d w : Bool) :
    let flipped := { pairedProfile with transcript := fun r => pairedTranscript false r }
    (flipped.toRecords.K d w ↔ (!d) = w) ∧
    (flipped.toRecords.K d w ↔ pairedProfile.toRecords.K d (!w)) := by
  have parity : (false == d) = !d := by cases d <;> rfl
  have compatible := (pairedTranscriptCompatibility (fun r => pairedTranscript false r) d w false d rfl).trans
    ⟨fun h => parity.symm.trans h, fun h => parity.trans h⟩
  refine ⟨compatible, compatible.trans ((?_ : ((!d) = w) ↔ d = !w).trans
    (ceProfileMarginals.2.2 d (!w)).symm)⟩
  exact ⟨fun h => (Bool.not_not d).symm.trans (congrArg Bool.not h),
         fun h => (congrArg Bool.not h).trans (Bool.not_not w)⟩

theorem profileLossBoundary :
    let obs : Unit → Unit → Unit → Prop := fun _ _ _ => False
    let silence : Unit → Unit → Prop := fun _ _ => False
    Reading.Fits obs silence id () () .lost ∧ Reading.Fits obs silence id () () .notRun ∧
    ¬ Reading.Fits obs silence id () () .silent ∧ ¬ Reading.Fits obs silence id () () (.value ()) :=
  ⟨trivial, trivial, id, id⟩

end TrackC
