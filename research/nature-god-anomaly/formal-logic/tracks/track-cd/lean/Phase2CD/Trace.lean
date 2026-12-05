import Std

namespace Phase2CD

/-- Phases within one episode. An episode index counts forward even across a restart. -/
inductive Stage where
  | utterance | signal | action | outcome | record | restart
  deriving DecidableEq, Repr

def Stage.rank : Stage → Nat
  | .utterance => 0
  | .signal => 1
  | .action => 2
  | .outcome => 3
  | .record => 4
  | .restart => 5

inductive Reading (Value : Type) where
  | received (value : Value)
  | silent
  | notRun
  | lost
  deriving DecidableEq, Repr

/-- Test and Value are supplied by the experiment. The observer is explicit. -/
structure Readout (Observer Test Value : Type) where
  step : Nat
  stage : Stage
  observer : Observer
  test : Test
  reading : Reading Value
  deriving DecidableEq, Repr

abbrev Transcript (Observer Test Value : Type) := List (Readout Observer Test Value)

def Transcript.ordered {O T V : Type} (entries : Transcript O T V) : Prop :=
  entries.Pairwise fun a b =>
    a.step < b.step ∨ (a.step = b.step ∧ a.stage.rank ≤ b.stage.rank)

/-- Public content can be read by observer without looking at the tracking ID. -/
def Transcript.forObserver {O T V : Type} [DecidableEq O] (observer : O)
    (entries : Transcript O T V) : Transcript O T V :=
  entries.filter fun entry => decide (entry.observer = observer)

structure Record (O T V : Type) where
  trackingId : Nat
  entries : Transcript O T V
  deriving DecidableEq, Repr

def Record.view {O T V : Type} [DecidableEq O] (record : Record O T V)
    (observer : O) : Transcript O T V :=
  record.entries.forObserver observer

/-- Reach is supplied by the experiment and the chosen policy. The actual execution
is a caller-supplied witness of Reach. Memory is a separate projection from records. -/
structure HistoryView (Hist Observer Test Value Mem State : Type) where
  reachable : Hist → Prop
  transcript : Hist → Transcript Observer Test Value
  memory : Observer → Hist → Mem
  last : Hist → State

def HistoryView.compatible {H O T V K S : Type} (v : HistoryView H O T V K S)
    (observer : O) (key : K) (state : S) : Prop :=
  ∃ h, v.reachable h ∧ v.memory observer h = key ∧ v.last h = state

end Phase2CD
