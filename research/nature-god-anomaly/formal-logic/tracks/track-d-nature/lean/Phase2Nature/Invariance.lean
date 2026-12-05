import Phase2Nature.Convention

namespace Phase2Nature

/-- Each edge carries a realized match and the output map for that edge. -/
inductive TestedPath {X Y : Type} (generator : X → X → (Y → Y) → Prop) :
    X → X → Type where
  | nil (x : X) : TestedPath generator x x
  | cons {x mid last : X} {transfer : Y → Y} :
      generator x mid transfer → TestedPath generator mid last → TestedPath generator x last

def TestedPath.transport {X Y : Type} {g : X → X → (Y → Y) → Prop} {x z : X} :
    TestedPath g x z → Y → Y
  | .nil _ => id
  | .cons (transfer := transfer) _ tail => tail.transport ∘ transfer

theorem tested_generators_compose {X Y : Type} {g : X → X → (Y → Y) → Prop}
    (law : X → Y → Prop)
    (each : ∀ x mid send, g x mid send → SameSupport (image send (law x)) (law mid))
    {x z : X} (path : TestedPath g x z) :
    SameSupport (image path.transport (law x)) (law z) := by
  induction path with
  | nil x =>
    intro y
    exact ⟨fun ⟨a, ha, eq⟩ => eq ▸ ha, fun h => ⟨y, h, rfl⟩⟩
  | @cons x mid z send edge tail ih =>
    intro y
    constructor
    · rintro ⟨a, ha, eq⟩
      exact (ih y).mp ⟨send a, (each x mid send edge (send a)).mp ⟨a, ha, rfl⟩, eq⟩
    · intro hy
      obtain ⟨b, hb, eq⟩ := (ih y).mpr hy
      obtain ⟨a, ha, rfl⟩ := (each x mid send edge b).mpr hb
      exact ⟨a, ha, eq⟩

/-- If a common projection distinguishes every pair on the two relevant supports,
observational agreement lifts there. This needs no global injectivity. -/
theorem cross_support_faithfulness_recovers_support {Y Z : Type} (read : Y → Z)
    {left right : Y → Prop}
    (faithful : ∀ x y, left x → right y → read x = read y → x = y)
    (publicSame : SameSupport (image read left) (image read right)) :
    SameSupport left right := by
  intro y
  constructor
  · intro hy
    obtain ⟨z, hz, eq⟩ := (publicSame (read y)).mp ⟨y, hy, rfl⟩
    exact (faithful y z hy hz eq.symm).symm ▸ hz
  · intro hy
    obtain ⟨z, hz, eq⟩ := (publicSame (read y)).mpr ⟨y, hy, rfl⟩
    exact faithful z y hz hy eq ▸ hz

private def trialLaw (responsive : Bool) (atSite : Visit × Fixture) :=
  (trialFamily responsive false).law atSite.1 atSite.2

private def trialEdges (responsive : Bool) (a b : Visit × Fixture) (send : Outcome → Outcome) :=
  ∃ g, let f := trialFamily responsive false
       f.source g = a.1 ∧ f.destination g = b.1 ∧ f.Comparable g a.2 b.2 ∧ send = f.transport g

theorem fixed_trial_composes :
    ∃ path : TestedPath (trialEdges false) (.initial, initialFixture) (.restored, initialFixture),
      SameSupport (image path.transport (trialLaw false (.initial, initialFixture)))
        (trialLaw false (.restored, initialFixture)) := by
  let path : TestedPath (trialEdges false) (.initial, initialFixture) (.restored, initialFixture) :=
    TestedPath.cons (transfer := id)
    (⟨Change.revise, rfl, rfl, (trial_comparable false false).1, rfl⟩ :
      trialEdges false (.initial, initialFixture) (.revised, revisedFixture) id)
    (TestedPath.cons (transfer := id)
      (⟨Change.restore, rfl, rfl, (trial_comparable false false).2, rfl⟩ :
        trialEdges false (.revised, revisedFixture) (.restored, initialFixture) id)
      (.nil _))
  refine ⟨path, tested_generators_compose (trialLaw false) ?_ path⟩
  rintro x mid send ⟨g, _, _, _, hsend⟩ y
  subst send
  change (∃ a : Outcome, a = ⟨true, false⟩ ∧ a = y) ↔ y = ⟨true, false⟩
  exact ⟨fun ⟨_, ha, hy⟩ => hy ▸ ha, fun h => ⟨y, h, rfl⟩⟩

theorem restoration_masks_failed_edge :
    SameSupport (trialLaw true (.initial, initialFixture)) (trialLaw true (.restored, initialFixture)) ∧
    ¬(trialFamily true false).PhysicalSame .revise initialFixture revisedFixture :=
  ⟨fun _ => Iff.rfl, responsive_gate_masked.1⟩

end Phase2Nature
