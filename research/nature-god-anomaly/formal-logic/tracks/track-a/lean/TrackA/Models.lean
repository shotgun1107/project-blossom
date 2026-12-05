import TrackA.Base

namespace TrackA

private local instance unitForall (p : Unit → Prop) [Decidable (p ())] :
    Decidable (∀ u, p u) :=
  if h : p () then isTrue (fun () => h) else isFalse (fun k => h (k ()))

abbrev chain (x : Fin 3) (o : Fin 2) : Prop := x.val = 1 ∨ x.val = 2 * o.val
abbrev triangle (x o : Fin 3) : Prop := o ≠ x
abbrev chainLab (_ : Unit) (x : Fin 3) (b : Fin 2) : Prop := chain x b
abbrev emptyOrig (_ _ : Fin 2) : Prop := False

theorem chain_counterexample : Share chain 0 1 ∧ Share chain 1 2 ∧ ¬ Share chain 0 2 ∧
    ¬ EqOrig chain 0 1 ∧ ¬ Disj chain 0 1 := by decide

theorem label_chain_counterexample :
    ShareLab chainLab () 0 1 ∧ ShareLab chainLab () 1 2 ∧ ¬ ShareLab chainLab () 0 2 := by decide

theorem triangle_counterexample : (∀ x z, Share triangle x z) ∧
    ¬ (∃ o, ∀ x, triangle x o) := by decide

theorem empty_origin_counterexample : EqOrig emptyOrig 0 1 ∧
    Disj emptyOrig 0 1 ∧ ¬ Share emptyOrig 0 1 := by decide

inductive Layer where
  | origin | property | observation | classification
  deriving DecidableEq

abbrev layerOrig (diff : Option Layer) (x o : Fin 2) : Prop :=
  o = (if diff = some .origin then x else 0)
abbrev layerHas (diff : Option Layer) (x p : Fin 2) : Prop :=
  p = 0 ∨ (diff = some .property ∧ x = 1 ∧ p = 1)
abbrev layerObs (diff : Option Layer) (i x y : Fin 2) : Prop :=
  y = (if diff = some .observation ∧ i = 1 then x else 0)
abbrev layerLab (diff : Option Layer) (_ : Unit) (x b : Fin 2) : Prop :=
  b = (if diff = some .classification then x else 0)

def layerModel (diff : Option Layer) : FourLayerModel (Fin 2) (Fin 2) (Fin 2)
    (Fin 2) (Fin 2) Unit (Fin 2) :=
  ⟨layerOrig diff, layerHas diff, layerObs diff, layerLab diff⟩

abbrev layerEq (diff : Option Layer) (layer : Layer) : Prop :=
  match layer with
  | .origin => EqOrig (layerOrig diff) 0 1
  | .property => EqProp (layerHas diff) 0 1
  | .observation => ObsIndistAll (layerObs diff) 0 1
  | .classification => EqLab (layerLab diff) () 0 1

theorem layer_matrix (m : Layer) (layer : Layer) :
    layerEq (some m) layer ↔ layer ≠ m := by cases m <;> cases layer <;> decide

theorem layers_nonimplications (a b : Layer) (h : a ≠ b) :
    ∃ m : Option Layer, layerEq m a ∧ ¬ layerEq m b :=
  ⟨some b, (layer_matrix b a).2 h, fun hb => (layer_matrix b b).1 hb rfl⟩

theorem layer_control (a : Layer) : layerEq none a := by cases a <;> decide

abbrev faithfulHas (x p : Fin 2) : Prop := p = x
abbrev faithfulObs (i x y : Fin 2) : Prop :=
  (i = x ∧ y = 1) ∨ (i ≠ x ∧ y = 0)
abbrev faithfulProbe (p : Fin 2) : Fin 2 × Fin 2 := (p, 1)

theorem faithful_contrast :
    Faithful faithfulHas faithfulObs (fun _ => True) (fun _ => True) faithfulProbe ∧
    ¬ EqProp faithfulHas 0 1 ∧ ¬ ObsIndistAll faithfulObs 0 1 := by
  unfold Faithful
  decide

theorem faithful_agreement_contrast :
    Faithful (layerHas none) (layerObs none) (fun _ => True)
      (fun p => p = 0) (fun _ => (0, 0)) ∧
    ObsIndistAll (layerObs none) 0 1 ∧ EqProp (layerHas none) 0 1 := by
  unfold Faithful
  decide

abbrev calibratedHas (diff : Layer) (x p : Fin 2) : Prop :=
  if diff = .property then faithfulHas x p else layerHas (some diff) x p

abbrev calibratedObs (diff : Layer) (i x y : Fin 2) : Prop :=
  if diff = .property then faithfulObs i x y else layerObs (some diff) i x y

abbrev calibratedProbe (diff : Layer) (p : Fin 2) : Fin 2 × Fin 2 :=
  if diff = .property then faithfulProbe p else (0, if p = 0 then 0 else 1)

abbrev calibratedEq (diff layer : Layer) : Prop :=
  match layer with
  | .property => EqProp (calibratedHas diff) 0 1
  | .observation => ObsIndistAll (calibratedObs diff) 0 1
  | _ => layerEq (some diff) layer

theorem calibrated_models_faithful (diff : Layer) :
    Faithful (calibratedHas diff) (calibratedObs diff) (fun _ => True)
      (fun _ => True) (calibratedProbe diff) := by
  cases diff <;> unfold Faithful <;> decide

theorem calibrated_layer_matrix (diff layer : Layer) :
    calibratedEq diff layer ↔ layer ≠ diff ∧ ¬ (diff = .property ∧ layer = .observation) := by
  cases diff <;> cases layer <;> decide

abbrev firstOnly (i : Fin 2) : Prop := i = 0
abbrev sampleObs (_ : Unit) (x : Fin 2) (y : Fin 3) : Prop := y.val = 1 ∨ y.val = 2 * x.val

theorem restrict_converse_counterexample :
    ObsIndistOn (layerObs (some .observation)) firstOnly 0 1 ∧
    ¬ ObsIndistAll (layerObs (some .observation)) 0 1 := by decide

theorem sample_counterexample :
    sampleObs () 0 1 ∧ sampleObs () 1 1 ∧
    sampleObs () 0 0 ∧ ¬ sampleObs () 1 0 ∧
    sampleObs () 1 2 ∧ ¬ sampleObs () 0 2 ∧
    ¬ ObsIndistAll sampleObs 0 1 := by decide

abbrev singletonOrig (x o : Fin n) : Prop := x = o
abbrev binaryContexts (i : Fin 2) (x : Fin 3) (y : Fin 2) : Prop :=
  y.val = (if i = 0 then x.val / 2 else x.val % 2)
abbrev relationalOutputs (_ : Unit) (x : Fin 3) (y : Fin 2) : Prop :=
  x.val = 2 ∨ x.val = y.val
abbrev unusedOrig (_ : Fin 1) (o : Fin 3) : Prop := o = 0
abbrev concentratedOrig (_ : Fin 1) (_ : Fin 3) : Prop := True
abbrev oneObs (_ : Unit) (_ : X) (y : Fin 2) : Prop := y = 0
abbrev NaiveCapAt (o y : Nat) (orig : X → Fin o → Prop) (obs : I → X → Fin y → Prop) :=
  y < o → ∃ x z, ObsIndistAll obs x z ∧ ¬ EqOrig orig x z

theorem count_context_counterexample :
    ¬ NaiveCapAt 3 2 singletonOrig binaryContexts ∧
    (∀ x z, ObsIndistAll binaryContexts x z → x = z) := by decide

theorem count_relation_counterexample :
    ¬ NaiveCapAt 3 2 singletonOrig relationalOutputs ∧
    (∀ x z, ObsIndistAll relationalOutputs x z → x = z) := by decide

theorem count_unrealized_counterexample :
    ¬ NaiveCapAt 3 2 unusedOrig oneObs ∧ ¬ (∃ x, unusedOrig x 1) := by decide

theorem count_concentrated_counterexample :
    ¬ NaiveCapAt 3 2 concentratedOrig oneObs ∧ ∀ o, concentratedOrig 0 o := by decide

abbrev TraceIndist (trace : X → T → Prop) (x z : X) := EqLayer trace x z
abbrev marginal (trace : X → T → Prop) (project : I → T → Y) (i : I) (x : X) (y : Y) :=
  ∃ t, trace x t ∧ project i t = y

abbrev traceBit (i : Fin 2) (t : Fin 4) : Fin 2 :=
  if i = 0 then ⟨t.val / 2, by omega⟩ else ⟨t.val % 2, Nat.mod_lt _ (by decide)⟩
abbrev pairedTraces (x : Fin 2) (t : Fin 4) : Prop :=
  x.val = (t.val / 2 + t.val % 2) % 2

theorem joint_counterexample :
    ObsIndistAll (marginal pairedTraces traceBit) 0 1 ∧ ¬ TraceIndist pairedTraces 0 1 ∧
    (∀ t, pairedTraces 0 t ∨ pairedTraces 1 t) ∧ Disj pairedTraces 0 1 := by decide

/-- The first reading is free. The second uses the retained first reading. -/
abbrev secondStep (x first second : Fin 2) : Prop :=
  (x = 0 ∧ first = second) ∨ (x = 1 ∧ first ≠ second)

theorem joint_sequential_realization :
    ∀ x t, pairedTraces x t ↔ secondStep x (traceBit 0 t) (traceBit 1 t) := by decide

abbrev allCases (_ : Fin n) : Prop := True
abbrev commonOrig (_ : Fin 2) (o : Fin 2) : Prop := o = 0

theorem mono_model : MonoOriginOn commonOrig allCases ∧ ¬ HeteroOriginOn commonOrig allCases := by
  decide

theorem hetero_model : HeteroOriginOn (singletonOrig (n := 2)) allCases ∧
    ¬ MonoOriginOn (singletonOrig (n := 2)) allCases := by decide

theorem neither_model : (∃ x, allCases (n := 3) x) ∧ (∀ x, NonEmptyOrig triangle x) ∧
    ¬ MonoOriginOn triangle allCases ∧ ¬ HeteroOriginOn triangle allCases := by decide

theorem interface_model : BoundedInterface (oneObs (X := Fin 2)) :=
  ⟨1, by decide, fun _ => 0, oneObs, fun _ _ _ => Iff.rfl⟩

theorem mono_with_interface : MonoOriginOn commonOrig allCases ∧
    BoundedInterface (oneObs (X := Fin 2)) := ⟨mono_model.1, interface_model⟩

theorem hetero_with_interface : HeteroOriginOn (singletonOrig (n := 2)) allCases ∧
    BoundedInterface (oneObs (X := Fin 2)) := ⟨hetero_model.1, interface_model⟩

abbrev pedigree (x y : Fin 5) : Prop :=
  (x = 0 ∧ y = 2) ∨ (x = 1 ∧ y = 3) ∨ ((x = 2 ∨ x = 3) ∧ y = 4)

theorem origin_resolution_counterexample :
    Disj pedigree 0 1 ∧ Share (TwoSteps pedigree) 0 1 ∧
    Share (Coarsen (fun _ : Fin 5 => ()) pedigree) 0 1 :=
  ⟨by decide, by decide, (), ⟨2, by decide, rfl⟩, ⟨3, by decide, rfl⟩⟩


abbrev classLab (_ : Unit) (_ : Fin n) (_ : Unit) : Prop := True

theorem competing_one_label :
    MonoOriginOn commonOrig (fun x => classLab () x ()) ∧
    HeteroOriginOn (singletonOrig (n := 2)) (fun x => classLab () x ()) ∧
    ¬ MonoOriginOn triangle (fun x => classLab () x ()) ∧
    ¬ HeteroOriginOn triangle (fun x => classLab () x ()) :=
  ⟨mono_model.1, hetero_model.1, neither_model.2.2.1, neither_model.2.2.2⟩

theorem shared_origin_collision_counterexample :
    ObsIndistAll (oneObs (X := Fin 3)) 0 1 ∧ ¬ EqOrig chain 0 1 ∧ ¬ Disj chain 0 1 :=
  ⟨fun _ _ _ => Iff.rfl, chain_counterexample.2.2.2.1, chain_counterexample.2.2.2.2⟩

abbrev interfaceState (x : Fin 3) : Fin 2 := if x = 2 then 1 else 0
abbrev viaInterface (_ : Unit) (x : Fin 3) (y : Fin 2) : Prop := interfaceState x = y

theorem interface_nonconstant :
    BoundedInterface viaInterface ∧ ¬ ObsIndistAll viaInterface 0 2 :=
  ⟨⟨2, by decide, interfaceState, fun _ z y => z = y, fun _ _ _ => Iff.rfl⟩, by decide⟩

theorem over_capacity_control :
    1 < 2 ∧ NonEmptyOrig (singletonOrig (n := 2)) 0 ∧
    NonEmptyOrig (singletonOrig (n := 2)) 1 ∧ Disj (singletonOrig (n := 2)) 0 1 ∧
    ObsIndistAll (oneObs (X := Fin 2)) 0 1 := by decide

theorem dropping_distinct_origins :
    1 < 2 ∧ (∀ x z, EqOrig commonOrig x z) ∧
    ¬ (∃ x z, ObsIndistAll (oneObs (X := Fin 2)) x z ∧ ¬ EqOrig commonOrig x z) := by decide


abbrev overlappingOrig (x o : Fin 2) : Prop := o = 0 ∨ x = 1
abbrev oneValueObs (_ : Unit) (_ : Fin 2) (_ : Fin 1) : Prop := True

theorem different_origins_do_not_force_disjoint :
    1 < 2 ∧ (∀ x, NonEmptyOrig overlappingOrig x) ∧
    (∀ x z, x ≠ z → ¬ EqOrig overlappingOrig x z) ∧
    ObsIndistAll oneValueObs 0 1 ∧
    ¬ (∃ x z, ObsIndistAll oneValueObs x z ∧ Disj overlappingOrig x z) := by
  decide

abbrev emptyAllowedObs (_ : Unit) (x : Fin 2) (_ : Fin 1) : Prop := x = 1

theorem dropping_seriality :
    (2 ^ (1 : Nat) - 1 : Nat) < 2 ∧
    (∀ x z, x ≠ z → ¬ EqOrig (singletonOrig (n := 2)) x z) ∧
    ¬ (∃ y, emptyAllowedObs () 0 y) ∧
    ¬ (∃ x z, ObsIndistAll emptyAllowedObs x z ∧ ¬ EqOrig (singletonOrig (n := 2)) x z) := by
  decide

abbrev injectiveObs (_ : Unit) (x y : Fin 2) : Prop := x = y

theorem no_strict_interface : ¬ BoundedInterface injectiveObs := by
  intro h
  obtain ⟨b, lt, f, read, factor⟩ := h
  have h0 := (f 0).isLt
  have h1 := (f 1).isLt
  have same : f 0 = f 1 := Fin.ext (by omega)
  have indist := interface_fiber factor same
  exact (by decide : (1 : Fin 2) ≠ 0) ((indist () trivial 0).mp rfl)

end TrackA
