import Std

namespace Phase2Nature

/-- A generator may have a partial target map. Output transport is a separate input. -/
structure ConventionFamily (Context Object Output Reading Change : Type) where
  source : Change → Context
  destination : Change → Context
  target : Change → Object → Option Object
  included : Context → Object → Prop
  sameObject : Object → Object → Prop
  law : Context → Object → Output → Prop
  transport : Change → Output → Output
  read : Context → Output → Reading

def ConventionFamily.Comparable {C X Y R G : Type} (f : ConventionFamily C X Y R G)
    (g : G) (x x' : X) : Prop :=
  f.target g x = some x' ∧ f.sameObject x x' ∧
    f.included (f.source g) x ∧ f.included (f.destination g) x' ∧
    (∃ y, f.law (f.source g) x y) ∧ ∃ y, f.law (f.destination g) x' y

def image {A B : Type} (send : A → B) (source : A → Prop) (b : B) : Prop :=
  ∃ a, source a ∧ send a = b

def SameSupport {Y : Type} (left right : Y → Prop) : Prop :=
  ∀ y, left y ↔ right y

def ConventionFamily.PhysicalSame {C X Y R G : Type} (f : ConventionFamily C X Y R G)
    (g : G) (x x' : X) : Prop :=
  SameSupport (image (f.transport g) (f.law (f.source g) x)) (f.law (f.destination g) x')

def ConventionFamily.PublicSame {C X Y R G : Type} (f : ConventionFamily C X Y R G)
    (g : G) (x x' : X) : Prop :=
  SameSupport (image (f.read (f.source g)) (f.law (f.source g) x))
    (image (f.read (f.destination g)) (f.law (f.destination g) x'))

inductive Visit where
  | initial | revised | restored
  deriving DecidableEq, Repr

inductive Change where
  | revise | restore
  deriving DecidableEq, Repr

structure Fixture where
  serial : Nat
  label : Bool
  deriving DecidableEq, Repr

structure Outcome where
  gateOpen : Bool
  harmed : Bool
  deriving DecidableEq, Repr

def gateAuthorization : Visit → Bool
  | .initial | .restored => true
  | .revised => false

/-- The receiver always sees the same signal. A responsive actuator uses the current
authorization rule, while a fixed actuator uses its preset. The rig is screened. -/
def trialFamily (responsive changeReadout : Bool) :
    ConventionFamily Visit Fixture Outcome Bool Change where
  source
    | .revise => .initial
    | .restore => .revised
  destination
    | .revise => .revised
    | .restore => .restored
  target _ x := if x.serial = 7 then some { x with label := !x.label } else none
  included _ x := x.serial = 7
  sameObject x x' := x.serial = x'.serial
  law visit _ y := y = ⟨if responsive then gateAuthorization visit else true, false⟩
  transport _ := id
  read visit y := y.harmed != (changeReadout && !(gateAuthorization visit))

def initialFixture : Fixture := ⟨7, false⟩
def revisedFixture : Fixture := ⟨7, true⟩

theorem trial_comparable (responsive changed : Bool) :
    (trialFamily responsive changed).Comparable .revise initialFixture revisedFixture ∧
    (trialFamily responsive changed).Comparable .restore revisedFixture initialFixture := by
  constructor <;>
    refine ⟨rfl, rfl, rfl, rfl, ⟨_, rfl⟩, ⟨_, rfl⟩⟩

theorem replacement_is_outside_trial (responsive changed : Bool) :
    ¬(trialFamily responsive changed).Comparable .revise initialFixture ⟨8, true⟩ := by
  intro h
  exact (by decide : (7 : Nat) ≠ 8) h.2.1

theorem responsive_gate_masked :
    ¬(trialFamily true false).PhysicalSame .revise initialFixture revisedFixture ∧
    (trialFamily true false).PublicSame .revise initialFixture revisedFixture := by
  constructor
  · intro same
    have wrong := (same ⟨true, false⟩).mp ⟨⟨true, false⟩, rfl, rfl⟩
    exact (by decide : (⟨true, false⟩ : Outcome) ≠ ⟨false, false⟩) wrong
  · intro b
    constructor <;> rintro ⟨y, hy, read⟩
    · change y = ⟨true, false⟩ at hy
      subst y
      exact ⟨⟨false, false⟩, rfl, read⟩
    · change y = ⟨false, false⟩ at hy
      subst y
      exact ⟨⟨true, false⟩, rfl, read⟩

theorem fixed_gate_readout_changed :
    (trialFamily false true).PhysicalSame .revise initialFixture revisedFixture ∧
    ¬(trialFamily false true).PublicSame .revise initialFixture revisedFixture := by
  constructor
  · intro y
    constructor
    · rintro ⟨z, hz, eq⟩
      change z = y at eq
      subst y
      exact hz
    · intro h
      exact ⟨y, h, rfl⟩
  · intro h
    obtain ⟨y, hy, read⟩ := (h false).mp ⟨⟨true, false⟩, rfl, rfl⟩
    change y = ⟨true, false⟩ at hy
    subst y
    exact Bool.noConfusion read

/-- With a fixed gate response and fixed readout, the label change has no effect. -/
theorem fixed_gate_passes :
    (trialFamily false false).PhysicalSame .revise initialFixture revisedFixture ∧
    (trialFamily false false).PublicSame .revise initialFixture revisedFixture := by
  refine ⟨fixed_gate_readout_changed.1, ?_⟩
  intro b
  exact Iff.rfl

end Phase2Nature
