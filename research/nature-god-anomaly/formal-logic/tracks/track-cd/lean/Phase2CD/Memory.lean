import Phase2CD.Trace

namespace Phase2CD

/-- Time is the checkpoint label; it need not agree with a transcript step number. -/
structure Snapshot (E M S K : Type) where
  time : Nat
  exogenous : E
  mechanism : M
  physical : S
  memory : K
  reserve : Nat
  deriving DecidableEq, Repr

structure Restart (E M S K : Type) where
  checkpoint : Nat
  permitted : Snapshot E M S K → Snapshot E M S K → Nat → Prop

def Restart.applies {E M S K : Type} (r : Restart E M S K)
    (before after : Snapshot E M S K) (cost : Nat) : Prop :=
  after.time = r.checkpoint ∧ after.time ≤ before.time ∧ r.permitted before after cost

/-- The fields compare the components independently, without asserting preservation. -/
structure Retention where
  exogenous : Bool
  mechanism : Bool
  physical : Bool
  memory : Bool
  reserve : Bool
  deriving DecidableEq, Repr

def Snapshot.compare {E M S K : Type}
    [DecidableEq E] [DecidableEq M] [DecidableEq S] [DecidableEq K]
    (before after : Snapshot E M S K) : Retention :=
  ⟨decide (before.exogenous = after.exogenous), decide (before.mechanism = after.mechanism),
    decide (before.physical = after.physical), decide (before.memory = after.memory),
    decide (before.reserve = after.reserve)⟩

/-- Optional budget convention for a treatment: replenish explicitly, then pay.
The affordability guard prevents truncated subtraction from refunding debt. -/
def BudgetUpdate (before cost replenished after : Nat) : Prop :=
  cost ≤ before + replenished ∧ after + cost = before + replenished

def restartReading (retain : Bool) (prior : Reading Bool) : Reading Bool :=
  if retain then prior else .lost

/-- Local realization of a free restart, with toggled retention only. -/
def freeRecall (retain : Bool) : Restart Unit Bool Unit (Reading Bool) where
  checkpoint := 0
  permitted := fun before after cost =>
    before.exogenous = after.exogenous ∧ before.mechanism = after.mechanism ∧
    before.physical = after.physical ∧ after.memory = restartReading retain before.memory ∧
    cost = 0 ∧ BudgetUpdate before.reserve cost 0 after.reserve

theorem freeRecall_realized (retain bit : Bool) (reserve : Nat) :
    (freeRecall retain).applies ⟨1, (), bit, (), .received bit, reserve⟩
      ⟨0, (), bit, (), restartReading retain (.received bit), reserve⟩ 0 := by
  simp [freeRecall, Restart.applies, BudgetUpdate]

end Phase2CD
