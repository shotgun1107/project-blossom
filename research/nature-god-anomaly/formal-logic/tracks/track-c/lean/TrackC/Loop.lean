import TrackC.Models

namespace TrackC

/-- The index bounds tests on every path. A leaf may finish before using its budget. -/
inductive Tree (I L : Type) : Nat → Type where
  | leaf {k : Nat} (answer : L) : Tree I L k
  | ask {k : Nat} (test : I) (onFalse onTrue : Tree I L k) : Tree I L (k + 1)

def Tree.run (obs : I → W → Bool) (w : W) : Tree I L k → L
  | .leaf answer => answer
  | .ask test onFalse onTrue =>
    if obs test w then onTrue.run obs w else onFalse.run obs w

def Identifies (obs : I → W → Bool) (origin : W → L) (tree : Tree I L k) : Prop :=
  ∀ w, tree.run obs w = origin w

def TreeSolves (obs : I → W → Bool) (m : Decision W A Z) (tree : Tree I A k) : Prop :=
  ∀ w, m.Safe w (tree.run obs w)

def PairwiseSeparates (obs : I → W → Bool) (origin : W → L) : Prop :=
  ∀ w v, origin w ≠ origin v → ∃ test, obs test w ≠ obs test v

private theorem distinguishOnPath (obs : I → W → Bool) (w v : W) (tree : Tree I L k)
    (different : tree.run obs w ≠ tree.run obs v) : ∃ i, obs i w ≠ obs i v := by
  induction tree with
  | leaf _ => exact False.elim (different rfl)
  | ask test onFalse onTrue fromFalse fromTrue =>
    change (if obs test w then onTrue.run obs w else onFalse.run obs w) ≠
      (if obs test v then onTrue.run obs v else onFalse.run obs v)
      at different
    if same : obs test w = obs test v then
      rw [← same] at different
      generalize obs test w = bit at different
      cases bit
      · exact fromFalse different
      · exact fromTrue different
    else
      exact ⟨test, same⟩

/-- Trace two executions to their first diverging test. -/
theorem thmTreeNeedsPairwise (obs : I → W → Bool) (origin : W → L) (tree : Tree I L k)
    (identified : Identifies obs origin tree) : PairwiseSeparates obs origin :=
  fun w v different => distinguishOnPath obs w v tree (fun same =>
    different ((identified w).symm.trans (same.trans (identified v))))

def loopObs (test : Bool) (w : Move) : Bool :=
  splitWins test w

theorem loopPairwise : PairwiseSeparates loopObs (fun w => w) := by
  intro w v different
  cases w <;> cases v <;>
    first
    | exact False.elim (different rfl)
    | exact ⟨false, fun eq => Bool.noConfusion eq⟩
    | exact ⟨true, fun eq => Bool.noConfusion eq⟩

private theorem zeroBudgetSame (tree : Tree Bool Move k) (zero : k = 0) (w v : Move) :
    tree.run loopObs w = tree.run loopObs v := by
  cases tree with
  | leaf _ => rfl
  | ask _ _ _ => exact Nat.noConfusion zero

private theorem budgetOneCollision (tree : Tree Bool Move k) (one : k = 1) :
    ∃ w v, w ≠ v ∧ tree.run loopObs w = tree.run loopObs v := by
  cases tree with
  | leaf _ => exact ⟨.left, .right, Move.noConfusion, rfl⟩
  | ask test no _ =>
    have zero := Nat.succ.inj one
    cases test
    · exact ⟨.right, .wait, Move.noConfusion, zeroBudgetSame no zero .right .wait⟩
    · exact ⟨.left, .wait, Move.noConfusion, zeroBudgetSame no zero .left .wait⟩

theorem ceBudgetOne : ¬ (∃ tree : Tree Bool Move 1, Identifies loopObs (fun w => w) tree) :=
  fun ⟨tree, identified⟩ => (budgetOneCollision tree rfl).elim fun w ⟨v, different, same⟩ =>
    different ((identified w).symm.trans (same.trans (identified v)))

def twoTests : Tree Bool Move 2 :=
  .ask false (.ask true (.leaf .wait) (.leaf .right)) (.leaf .left)

theorem loopBudgetTwo : Identifies loopObs (fun w => w) twoTests := by
  intro w
  cases w <;> rfl

theorem loopCommonActionZero :
    TreeSolves loopObs (boolDecision (fun (_ : Move) (a : Move) => waitWins false a))
      (.leaf .wait : Tree Bool Move 0) :=
  fun w => (safeBoolDecision _ w Move.wait).mpr rfl

inductive FourOrigin where
  | west | northwest | east | northeast
  deriving DecidableEq

def adaptiveObs (test : Move) (w : FourOrigin) : Bool :=
  match test with
  | .left => decide (w = .east) || decide (w = .northeast)
  | .right => decide (w = .northwest)
  | .wait => decide (w = .northeast)

def adaptiveTwo : Tree Move FourOrigin 2 :=
  .ask .left (.ask .right (.leaf .west) (.leaf .northwest))
    (.ask .wait (.leaf .east) (.leaf .northeast))

theorem ceAdaptiveBeatsTwoFixed :
    Identifies adaptiveObs id adaptiveTwo ∧
    ¬ (∃ i j, ∀ w v, adaptiveObs i w = adaptiveObs i v → adaptiveObs j w = adaptiveObs j v → w = v) := by
  constructor
  · intro w
    cases w <;> rfl
  · intro ⟨i, j, identifies⟩
    cases i <;> cases j <;>
      first
      | exact FourOrigin.noConfusion (identifies .west .northwest rfl rfl)
      | exact FourOrigin.noConfusion (identifies .east .northeast rfl rfl)
      | exact FourOrigin.noConfusion (identifies .west .east rfl rfl)

end TrackC
