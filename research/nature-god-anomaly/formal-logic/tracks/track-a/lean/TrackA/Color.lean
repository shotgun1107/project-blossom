import TrackA.Capacity
import TrackA.Models

namespace TrackA

variable {m : Fin k → Nat}

abbrev Edge (orig : X → O → Prop) (x z : X) :=
  x ≠ z ∧ NonEmptyOrig orig x ∧ NonEmptyOrig orig z ∧ Disj orig x z

abbrev Proper (edge : X → X → Prop) (color : X → Fin b) :=
  ∀ x z, edge x z → color x ≠ color z

abbrev Colorable (edge : X → X → Prop) (b : Nat) :=
  ∃ color : X → Fin b, Proper edge color

theorem color_forces_collision {edge : Fin n → Fin n → Prop} [DecidableRel edge]
    (hc : ¬ Colorable edge b) (color : Fin n → Fin b) :
    ∃ x z, edge x z ∧ color x = color z := by
  letI : Decidable (∃ x z, edge x z ∧ color x = color z) :=
    decExistsFin _ fun _ => decExistsFin _ fun _ => inferInstance
  by_cases collision : ∃ x z, edge x z ∧ color x = color z
  · exact collision
  · exact False.elim (hc ⟨color, fun x z e same => collision ⟨x, z, e, same⟩⟩)

theorem root_color_forces_collision {orig : Fin n → O → Prop} [DecidableRel (Edge orig)]
    (hc : ¬ Colorable (Edge orig) b) (color : Fin n → Fin b) :
    ∃ x z, Edge orig x z ∧ color x = color z :=
  color_forces_collision hc color

/-- One observed profile can collide across different origin sets in an edgeless graph. -/
theorem different_origins_without_disjoint_edges :
    (∃ x z, x ≠ z ∧ ObsIndistAll oneValueObs x z ∧ ¬ EqOrig overlappingOrig x z) ∧
    (∀ x z, ¬ Edge overlappingOrig x z) := by
  obtain ⟨_, _, different, same, noDisjoint⟩ := different_origins_do_not_force_disjoint
  refine ⟨⟨0, 1, by decide, same, different 0 1 (by decide)⟩, ?_⟩
  intro x z edge
  exact noDisjoint ⟨x, z, (fun _ _ _ => Iff.rfl), edge.2.2.2⟩

/-- Free palette assignment: a single deterministic test may output any palette index. -/
abbrev paletteObs (color : X → Fin b) (_ : Unit) (x : X) (y : Fin b) := color x = y

theorem free_coloring_iff {edge : X → X → Prop} :
    Colorable edge b ↔ ∃ obs : Unit → X → Fin b → Prop,
      (∀ x, ∃ y, obs () x y) ∧
      (∀ x z, edge x z → ¬ ObsIndistAll obs x z) ∧
      (∃ color : X → Fin b, ∀ x y, obs () x y ↔ color x = y) := by
  constructor
  · rintro ⟨color, proper⟩
    exact ⟨paletteObs color, fun x => ⟨color x, rfl⟩,
      fun x z e h => proper x z e ((h () trivial (color x)).mp rfl).symm,
      color, fun _ _ => Iff.rfl⟩
  · rintro ⟨obs, _, noCollision, color, eq⟩
    refine ⟨color, fun x z e same => noCollision x z e ?_⟩
    intro i _ y
    cases i
    change obs () x y ↔ obs () z y
    rw [eq x y, eq z y, same]

/-- Here a color is the mixed-radix code of the actual relation's supplied profile digits. -/
theorem profile_color_forces_collision {edge : Fin n → Fin n → Prop} [DecidableRel edge]
    (radix : Fin k → Nat) (obs : (i : Fin k) → Fin n → Fin (m i) → Prop)
    (digits : (i : Fin k) → Fin n → Fin (radix i))
    (sound : ∀ i x z, digits i x = digits i z → ∀ y, obs i x y ↔ obs i z y)
    (hc : ¬ Colorable edge (capacity radix)) :
    ∃ x z, edge x z ∧ ResponseEq obs x z := by
  obtain ⟨x, z, e, eq⟩ := color_forces_collision hc (fun x => encode radix fun i => digits i x)
  exact ⟨x, z, e, fun i => sound i x z ((code_eq_iff radix).mp eq i)⟩

abbrev cycleOrig (x o : Fin 5) : Prop := o = x ∨ o.val = (x.val + 1) % 5
abbrev cycleEdge := Edge cycleOrig
abbrev flipColor (a : Fin 2) : Fin 2 := if a = 0 then 1 else 0

theorem cycle_nonempty : ∀ x, NonEmptyOrig cycleOrig x := by decide

set_option synthInstance.maxSize 512 in
theorem cycle_clique_max_two :
    cycleEdge 0 2 ∧ ¬ (∃ x y z, cycleEdge x y ∧ cycleEdge y z ∧ cycleEdge x z) := by
  have noTriangle : ∀ x y z : Fin 5, cycleEdge x y → cycleEdge y z → ¬ cycleEdge x z := by decide
  exact ⟨by decide, fun ⟨x, y, z, xy, yz, xz⟩ => noTriangle x y z xy yz xz⟩

theorem cycle_no_two_colors : ¬ Colorable cycleEdge 2 := by
  rintro ⟨c, h⟩
  have alternate : ∀ a b : Fin 2, a ≠ b → b = flipColor a := by decide
  have twice : ∀ a : Fin 2, flipColor (flipColor a) = a := by decide
  have e02 := alternate _ _ (h 0 2 (by decide))
  have e24 := alternate _ _ (h 2 4 (by decide))
  have e41 := alternate _ _ (h 4 1 (by decide))
  have e13 := alternate _ _ (h 1 3 (by decide))
  have e30 := h 3 0 (by decide)
  rw [e02, twice] at e24
  rw [e24] at e41
  rw [e41, twice] at e13
  exact e30 e13

abbrev cycleThree (x : Fin 5) : Fin 3 :=
  if x = 0 ∨ x = 4 then 0 else if x = 2 ∨ x = 1 then 1 else 2

theorem cycle_three_colors : Proper cycleEdge cycleThree := by decide

theorem cycle_two_profile_collision (color : Fin 5 → Fin 2) :
    ∃ x z, cycleEdge x z ∧ color x = color z :=
  root_color_forces_collision cycle_no_two_colors color

/-- Physical restrictions can fix the apparatus to one profile even if three colors are available. -/
theorem constrained_palette_counterexample :
    Colorable cycleEdge 3 ∧
    ∃ x z, cycleEdge x z ∧ ObsIndistAll (paletteObs (fun _ : Fin 5 => (0 : Fin 3))) x z :=
  ⟨⟨cycleThree, cycle_three_colors⟩, 0, 2, cycle_clique_max_two.1, fun _ _ _ => Iff.rfl⟩

end TrackA
