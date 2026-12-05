import Phase2CD.Trace

namespace Phase2CD

inductive SpeechForce where
  | guarantee | petition
  deriving DecidableEq, Repr

/-- Form, audience, target, propositional content and force vary independently. -/
structure Utterance where
  token : Nat
  issued : Nat
  speaker : Nat
  addressee : Nat
  form : Bool
  force : SpeechForce
  target : Nat
  requiredCondition : Bool
  promisedHarm : Bool
  start : Nat
  finish : Nat
  deriving DecidableEq, Repr

structure SpeechRule where
  authorized : Nat → Nat → Prop
  received : Utterance → Prop

structure Incident where
  atStep : Nat
  target : Nat
  condition : Bool
  harmed : Bool
  deriving DecidableEq, Repr

def Binds (r : SpeechRule) (u : Utterance) (actor : Nat) : Prop :=
  u.force = .guarantee ∧ u.speaker = actor ∧ r.authorized actor u.addressee ∧ r.received u

def PetitionPerformed (r : SpeechRule) (u : Utterance) : Prop :=
  u.force = .petition ∧ r.received u

def Applies (u : Utterance) (h : Incident) : Prop :=
  u.target = h.target ∧ u.requiredCondition = h.condition ∧ u.issued < h.atStep ∧
    u.start ≤ h.atStep ∧ h.atStep ≤ u.finish

def Fulfilled (u : Utterance) (h : Incident) : Prop :=
  Applies u h ∧ h.harmed = u.promisedHarm

def FailedGuarantee (r : SpeechRule) (u : Utterance) (actor : Nat) (h : Incident) : Prop :=
  Binds r u actor ∧ Applies u h ∧ h.harmed ≠ u.promisedHarm

/-- The coarse ledger preserves the ordered forms and physical result. -/
def speechLedger (observer : Nat) (u v : Utterance) (h : Incident) : Transcript Nat Unit Bool :=
  [⟨u.issued, .utterance, observer, (), .received u.form⟩,
   ⟨v.issued, .utterance, observer, (), .received v.form⟩,
   ⟨h.atStep, .record, observer, (), .received h.harmed⟩]

private def rule : SpeechRule := ⟨fun actor audience => actor = 1 ∧ audience = 3, fun _ => True⟩
private def guarantee : Utterance := ⟨0, 0, 1, 3, true, .guarantee, 4, true, false, 1, 2⟩
private def petition : Utterance := { guarantee with token := 1, speaker := 2, force := .petition }
private def wrongSpeaker : Utterance := { guarantee with speaker := 2 }
private def ownPetition : Utterance := { petition with speaker := 1 }
private def harm : Incident := ⟨2, 4, true, true⟩

private theorem binds_guarantee : Binds rule guarantee 1 :=
  ⟨rfl, rfl, ⟨rfl, rfl⟩, trivial⟩

private theorem applies_guarantee : Applies guarantee harm :=
  ⟨rfl, rfl, by decide, by decide, by decide⟩

private theorem failed_guarantee : FailedGuarantee rule guarantee 1 harm :=
  ⟨binds_guarantee, applies_guarantee, Bool.noConfusion⟩

private theorem absent_wrong_speaker : ¬FailedGuarantee rule wrongSpeaker 1 harm :=
  fun h => (by decide : (2 : Nat) ≠ 1) h.1.2.1

private theorem ledger_in_order : (speechLedger 0 guarantee petition harm).ordered := by
  refine List.Pairwise.cons ?_ (List.Pairwise.cons ?_ (List.Pairwise.cons
    (fun _ h => (List.not_mem_nil h).elim) List.Pairwise.nil))
  · intro a member
    cases member with
    | head =>
      exact Or.inr ⟨rfl, Nat.le_refl _⟩
    | tail _ tail =>
      cases tail with
      | head => exact Or.inl (by decide)
      | tail _ empty => contradiction
  · intro a member
    cases member with
    | head => exact Or.inl (by decide)
    | tail _ empty => contradiction

theorem same_ledger_opposite_attribution :
    ∃ r u v u' v' h observer actor,
      (speechLedger observer u v h).ordered ∧
      speechLedger observer u v h = speechLedger observer u' v' h ∧
      PetitionPerformed r v ∧ PetitionPerformed r v' ∧
      FailedGuarantee r u actor h ∧ ¬FailedGuarantee r u' actor h ∧
      ¬FailedGuarantee r v' actor h := by
  exact ⟨rule, guarantee, petition, wrongSpeaker, ownPetition, harm, 0, 1, ledger_in_order, rfl,
    ⟨rfl, trivial⟩, ⟨rfl, trivial⟩, failed_guarantee, absent_wrong_speaker,
    fun h => SpeechForce.noConfusion h.1.1⟩

theorem ledger_has_no_exact_attribution :
    ¬∃ diagnose : Transcript Nat Unit Bool → Prop,
      ∀ u v, diagnose (speechLedger 0 u v harm) ↔ FailedGuarantee rule u 1 harm := by
  intro ⟨diagnose, correct⟩
  exact absent_wrong_speaker ((correct wrongSpeaker ownPetition).mp
    ((correct guarantee petition).mpr failed_guarantee))

theorem speech_force_without_physical_control :
    ∃ r u h, Binds r u u.speaker ∧ Applies u h ∧ ¬Fulfilled u h := by
  exact ⟨rule, guarantee, harm, binds_guarantee, applies_guarantee,
    fun h => Bool.noConfusion h.2⟩

end Phase2CD
