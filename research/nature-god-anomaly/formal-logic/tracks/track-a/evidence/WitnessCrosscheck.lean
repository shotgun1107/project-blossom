import TrackA
open TrackA
set_option warningAsError true

-- capacity
example : (singletonOrig (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (singletonOrig (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (singletonOrig (1 : Fin 2) (0 : Fin 2)) := by decide
example : (singletonOrig (1 : Fin 2) (1 : Fin 2)) := by decide
example : (classLab () (0 : Fin 2) ()) := by decide
example : (classLab () (1 : Fin 2) ()) := by decide
example : (oneObs () (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (oneObs () (0 : Fin 2) (1 : Fin 2)) := by decide
example : (oneObs () (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (oneObs () (1 : Fin 2) (1 : Fin 2)) := by decide
example : ((oneObs (X := Fin 1)) () (0 : Fin 1) (0 : Fin 2)) := by decide
example : ¬ ((oneObs (X := Fin 1)) () (0 : Fin 1) (1 : Fin 2)) := by decide
example : (commonOrig (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (commonOrig (0 : Fin 2) (1 : Fin 2)) := by decide
example : (commonOrig (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (commonOrig (1 : Fin 2) (1 : Fin 2)) := by decide
example : (classLab () (0 : Fin 2) ()) := by decide
example : (classLab () (1 : Fin 2) ()) := by decide
example : (oneObs () (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (oneObs () (0 : Fin 2) (1 : Fin 2)) := by decide
example : (oneObs () (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (oneObs () (1 : Fin 2) (1 : Fin 2)) := by decide
example : ((oneObs (X := Fin 1)) () (0 : Fin 1) (0 : Fin 2)) := by decide
example : ¬ ((oneObs (X := Fin 1)) () (0 : Fin 1) (1 : Fin 2)) := by decide
example : (chain (0 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ (chain (0 : Fin 3) (1 : Fin 2)) := by decide
example : (chain (1 : Fin 3) (0 : Fin 2)) := by decide
example : (chain (1 : Fin 3) (1 : Fin 2)) := by decide
example : ¬ (chain (2 : Fin 3) (0 : Fin 2)) := by decide
example : (chain (2 : Fin 3) (1 : Fin 2)) := by decide
example : (oneObs () (0 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ (oneObs () (0 : Fin 3) (1 : Fin 2)) := by decide
example : (oneObs () (1 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ (oneObs () (1 : Fin 3) (1 : Fin 2)) := by decide
example : (oneObs () (2 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ (oneObs () (2 : Fin 3) (1 : Fin 2)) := by decide
example : ((fun (_ _ : Fin 2) => True) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ((fun (_ _ : Fin 2) => True) (0 : Fin 2) (1 : Fin 2)) := by decide
example : ((fun (_ _ : Fin 2) => True) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ((fun (_ _ : Fin 2) => True) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (overlappingOrig (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (overlappingOrig (0 : Fin 2) (1 : Fin 2)) := by decide
example : (overlappingOrig (1 : Fin 2) (0 : Fin 2)) := by decide
example : (overlappingOrig (1 : Fin 2) (1 : Fin 2)) := by decide
example : (oneValueObs () (0 : Fin 2) (0 : Fin 1)) := by decide
example : (oneValueObs () (1 : Fin 2) (0 : Fin 1)) := by decide
example : (singletonOrig (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (singletonOrig (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (singletonOrig (1 : Fin 2) (0 : Fin 2)) := by decide
example : (singletonOrig (1 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (emptyAllowedObs () (0 : Fin 2) (0 : Fin 1)) := by decide
example : (emptyAllowedObs () (1 : Fin 2) (0 : Fin 1)) := by decide
example : (capacity (fun i : Fin 2 => if i = 0 then 1 else 2) = 2) := by decide
example : (singletonOrig (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (singletonOrig (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (singletonOrig (1 : Fin 2) (0 : Fin 2)) := by decide
example : (singletonOrig (1 : Fin 2) (1 : Fin 2)) := by decide
example : ((GraphObs (SharpDet (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨0, by decide⟩ ⟨0, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((GraphObs (SharpDet (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨0, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((GraphObs (SharpDet (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((GraphObs (SharpDet (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨0, by decide⟩ ⟨1, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((GraphObs (SharpDet (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨1, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((GraphObs (SharpDet (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨1, by decide⟩ ⟨1, by decide⟩) := by decide
example : (capacity (fun i : Fin 2 => 2 ^ ((fun i : Fin 2 => if i = 0 then 1 else 2)) i) = 8) := by decide
example : (singletonOrig (0 : Fin 8) (0 : Fin 8)) := by decide
example : ¬ (singletonOrig (0 : Fin 8) (1 : Fin 8)) := by decide
example : ¬ (singletonOrig (0 : Fin 8) (2 : Fin 8)) := by decide
example : ¬ (singletonOrig (0 : Fin 8) (3 : Fin 8)) := by decide
example : ¬ (singletonOrig (0 : Fin 8) (4 : Fin 8)) := by decide
example : ¬ (singletonOrig (0 : Fin 8) (5 : Fin 8)) := by decide
example : ¬ (singletonOrig (0 : Fin 8) (6 : Fin 8)) := by decide
example : ¬ (singletonOrig (0 : Fin 8) (7 : Fin 8)) := by decide
example : ¬ (singletonOrig (1 : Fin 8) (0 : Fin 8)) := by decide
example : (singletonOrig (1 : Fin 8) (1 : Fin 8)) := by decide
example : ¬ (singletonOrig (1 : Fin 8) (2 : Fin 8)) := by decide
example : ¬ (singletonOrig (1 : Fin 8) (3 : Fin 8)) := by decide
example : ¬ (singletonOrig (1 : Fin 8) (4 : Fin 8)) := by decide
example : ¬ (singletonOrig (1 : Fin 8) (5 : Fin 8)) := by decide
example : ¬ (singletonOrig (1 : Fin 8) (6 : Fin 8)) := by decide
example : ¬ (singletonOrig (1 : Fin 8) (7 : Fin 8)) := by decide
example : ¬ (singletonOrig (2 : Fin 8) (0 : Fin 8)) := by decide
example : ¬ (singletonOrig (2 : Fin 8) (1 : Fin 8)) := by decide
example : (singletonOrig (2 : Fin 8) (2 : Fin 8)) := by decide
example : ¬ (singletonOrig (2 : Fin 8) (3 : Fin 8)) := by decide
example : ¬ (singletonOrig (2 : Fin 8) (4 : Fin 8)) := by decide
example : ¬ (singletonOrig (2 : Fin 8) (5 : Fin 8)) := by decide
example : ¬ (singletonOrig (2 : Fin 8) (6 : Fin 8)) := by decide
example : ¬ (singletonOrig (2 : Fin 8) (7 : Fin 8)) := by decide
example : ¬ (singletonOrig (3 : Fin 8) (0 : Fin 8)) := by decide
example : ¬ (singletonOrig (3 : Fin 8) (1 : Fin 8)) := by decide
example : ¬ (singletonOrig (3 : Fin 8) (2 : Fin 8)) := by decide
example : (singletonOrig (3 : Fin 8) (3 : Fin 8)) := by decide
example : ¬ (singletonOrig (3 : Fin 8) (4 : Fin 8)) := by decide
example : ¬ (singletonOrig (3 : Fin 8) (5 : Fin 8)) := by decide
example : ¬ (singletonOrig (3 : Fin 8) (6 : Fin 8)) := by decide
example : ¬ (singletonOrig (3 : Fin 8) (7 : Fin 8)) := by decide
example : ¬ (singletonOrig (4 : Fin 8) (0 : Fin 8)) := by decide
example : ¬ (singletonOrig (4 : Fin 8) (1 : Fin 8)) := by decide
example : ¬ (singletonOrig (4 : Fin 8) (2 : Fin 8)) := by decide
example : ¬ (singletonOrig (4 : Fin 8) (3 : Fin 8)) := by decide
example : (singletonOrig (4 : Fin 8) (4 : Fin 8)) := by decide
example : ¬ (singletonOrig (4 : Fin 8) (5 : Fin 8)) := by decide
example : ¬ (singletonOrig (4 : Fin 8) (6 : Fin 8)) := by decide
example : ¬ (singletonOrig (4 : Fin 8) (7 : Fin 8)) := by decide
example : ¬ (singletonOrig (5 : Fin 8) (0 : Fin 8)) := by decide
example : ¬ (singletonOrig (5 : Fin 8) (1 : Fin 8)) := by decide
example : ¬ (singletonOrig (5 : Fin 8) (2 : Fin 8)) := by decide
example : ¬ (singletonOrig (5 : Fin 8) (3 : Fin 8)) := by decide
example : ¬ (singletonOrig (5 : Fin 8) (4 : Fin 8)) := by decide
example : (singletonOrig (5 : Fin 8) (5 : Fin 8)) := by decide
example : ¬ (singletonOrig (5 : Fin 8) (6 : Fin 8)) := by decide
example : ¬ (singletonOrig (5 : Fin 8) (7 : Fin 8)) := by decide
example : ¬ (singletonOrig (6 : Fin 8) (0 : Fin 8)) := by decide
example : ¬ (singletonOrig (6 : Fin 8) (1 : Fin 8)) := by decide
example : ¬ (singletonOrig (6 : Fin 8) (2 : Fin 8)) := by decide
example : ¬ (singletonOrig (6 : Fin 8) (3 : Fin 8)) := by decide
example : ¬ (singletonOrig (6 : Fin 8) (4 : Fin 8)) := by decide
example : ¬ (singletonOrig (6 : Fin 8) (5 : Fin 8)) := by decide
example : (singletonOrig (6 : Fin 8) (6 : Fin 8)) := by decide
example : ¬ (singletonOrig (6 : Fin 8) (7 : Fin 8)) := by decide
example : ¬ (singletonOrig (7 : Fin 8) (0 : Fin 8)) := by decide
example : ¬ (singletonOrig (7 : Fin 8) (1 : Fin 8)) := by decide
example : ¬ (singletonOrig (7 : Fin 8) (2 : Fin 8)) := by decide
example : ¬ (singletonOrig (7 : Fin 8) (3 : Fin 8)) := by decide
example : ¬ (singletonOrig (7 : Fin 8) (4 : Fin 8)) := by decide
example : ¬ (singletonOrig (7 : Fin 8) (5 : Fin 8)) := by decide
example : ¬ (singletonOrig (7 : Fin 8) (6 : Fin 8)) := by decide
example : (singletonOrig (7 : Fin 8) (7 : Fin 8)) := by decide
example : ¬ ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨0, by decide⟩ ⟨0, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨0, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨0, by decide⟩ ⟨1, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨1, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨1, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨0, by decide⟩ ⟨2, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨2, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨2, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨0, by decide⟩ ⟨3, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨3, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨3, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨0, by decide⟩ ⟨4, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨4, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨4, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨0, by decide⟩ ⟨5, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨5, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨5, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨0, by decide⟩ ⟨6, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨6, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨6, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨0, by decide⟩ ⟨7, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨7, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨7, by decide⟩ ⟨1, by decide⟩) := by decide
example : (capacity (fun i : Fin 2 => 2 ^ ((fun i : Fin 2 => if i = 0 then 1 else 2)) i - 1) = 3) := by decide
example : (singletonOrig (0 : Fin 3) (0 : Fin 3)) := by decide
example : ¬ (singletonOrig (0 : Fin 3) (1 : Fin 3)) := by decide
example : ¬ (singletonOrig (0 : Fin 3) (2 : Fin 3)) := by decide
example : ¬ (singletonOrig (1 : Fin 3) (0 : Fin 3)) := by decide
example : (singletonOrig (1 : Fin 3) (1 : Fin 3)) := by decide
example : ¬ (singletonOrig (1 : Fin 3) (2 : Fin 3)) := by decide
example : ¬ (singletonOrig (2 : Fin 3) (0 : Fin 3)) := by decide
example : ¬ (singletonOrig (2 : Fin 3) (1 : Fin 3)) := by decide
example : (singletonOrig (2 : Fin 3) (2 : Fin 3)) := by decide
example : ((BitObs (SharpLive (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨0, by decide⟩ ⟨0, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨0, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpLive (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨0, by decide⟩ ⟨1, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpLive (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨1, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨1, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨0, by decide⟩ ⟨2, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨2, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun i : Fin 2 => if i = 0 then 1 else 2))) ⟨1, by decide⟩ ⟨2, by decide⟩ ⟨1, by decide⟩) := by decide
example : (capacity (fun _ : Fin 0 => 0) = 1) := by decide
example : (singletonOrig (0 : Fin 1) (0 : Fin 1)) := by decide
example : (capacity (fun i : Fin 0 => 2 ^ ((fun _ : Fin 0 => 0)) i) = 1) := by decide
example : (singletonOrig (0 : Fin 1) (0 : Fin 1)) := by decide
example : (capacity (fun i : Fin 0 => 2 ^ ((fun _ : Fin 0 => 0)) i - 1) = 1) := by decide
example : (singletonOrig (0 : Fin 1) (0 : Fin 1)) := by decide
example : (capacity (fun i : Fin 2 => if i = 0 then 0 else 2) = 0) := by decide
example : (capacity (fun i : Fin 2 => 2 ^ ((fun i : Fin 2 => if i = 0 then 0 else 2)) i) = 4) := by decide
example : (singletonOrig (0 : Fin 4) (0 : Fin 4)) := by decide
example : ¬ (singletonOrig (0 : Fin 4) (1 : Fin 4)) := by decide
example : ¬ (singletonOrig (0 : Fin 4) (2 : Fin 4)) := by decide
example : ¬ (singletonOrig (0 : Fin 4) (3 : Fin 4)) := by decide
example : ¬ (singletonOrig (1 : Fin 4) (0 : Fin 4)) := by decide
example : (singletonOrig (1 : Fin 4) (1 : Fin 4)) := by decide
example : ¬ (singletonOrig (1 : Fin 4) (2 : Fin 4)) := by decide
example : ¬ (singletonOrig (1 : Fin 4) (3 : Fin 4)) := by decide
example : ¬ (singletonOrig (2 : Fin 4) (0 : Fin 4)) := by decide
example : ¬ (singletonOrig (2 : Fin 4) (1 : Fin 4)) := by decide
example : (singletonOrig (2 : Fin 4) (2 : Fin 4)) := by decide
example : ¬ (singletonOrig (2 : Fin 4) (3 : Fin 4)) := by decide
example : ¬ (singletonOrig (3 : Fin 4) (0 : Fin 4)) := by decide
example : ¬ (singletonOrig (3 : Fin 4) (1 : Fin 4)) := by decide
example : ¬ (singletonOrig (3 : Fin 4) (2 : Fin 4)) := by decide
example : (singletonOrig (3 : Fin 4) (3 : Fin 4)) := by decide
example : ¬ ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 0 else 2))) ⟨1, by decide⟩ ⟨0, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 0 else 2))) ⟨1, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 0 else 2))) ⟨1, by decide⟩ ⟨1, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 0 else 2))) ⟨1, by decide⟩ ⟨1, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 0 else 2))) ⟨1, by decide⟩ ⟨2, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 0 else 2))) ⟨1, by decide⟩ ⟨2, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 0 else 2))) ⟨1, by decide⟩ ⟨3, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun i : Fin 2 => if i = 0 then 0 else 2))) ⟨1, by decide⟩ ⟨3, by decide⟩ ⟨1, by decide⟩) := by decide
example : (capacity (fun i : Fin 2 => 2 ^ ((fun i : Fin 2 => if i = 0 then 0 else 2)) i - 1) = 0) := by decide
example : (capacity (fun _ : Fin 2 => 2) = 4) := by decide
example : (singletonOrig (0 : Fin 4) (0 : Fin 4)) := by decide
example : ¬ (singletonOrig (0 : Fin 4) (1 : Fin 4)) := by decide
example : ¬ (singletonOrig (0 : Fin 4) (2 : Fin 4)) := by decide
example : ¬ (singletonOrig (0 : Fin 4) (3 : Fin 4)) := by decide
example : ¬ (singletonOrig (1 : Fin 4) (0 : Fin 4)) := by decide
example : (singletonOrig (1 : Fin 4) (1 : Fin 4)) := by decide
example : ¬ (singletonOrig (1 : Fin 4) (2 : Fin 4)) := by decide
example : ¬ (singletonOrig (1 : Fin 4) (3 : Fin 4)) := by decide
example : ¬ (singletonOrig (2 : Fin 4) (0 : Fin 4)) := by decide
example : ¬ (singletonOrig (2 : Fin 4) (1 : Fin 4)) := by decide
example : (singletonOrig (2 : Fin 4) (2 : Fin 4)) := by decide
example : ¬ (singletonOrig (2 : Fin 4) (3 : Fin 4)) := by decide
example : ¬ (singletonOrig (3 : Fin 4) (0 : Fin 4)) := by decide
example : ¬ (singletonOrig (3 : Fin 4) (1 : Fin 4)) := by decide
example : ¬ (singletonOrig (3 : Fin 4) (2 : Fin 4)) := by decide
example : (singletonOrig (3 : Fin 4) (3 : Fin 4)) := by decide
example : ((GraphObs (SharpDet (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨0, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((GraphObs (SharpDet (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((GraphObs (SharpDet (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨0, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((GraphObs (SharpDet (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((GraphObs (SharpDet (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨1, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((GraphObs (SharpDet (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨1, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((GraphObs (SharpDet (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨1, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((GraphObs (SharpDet (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨1, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((GraphObs (SharpDet (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨2, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((GraphObs (SharpDet (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨2, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((GraphObs (SharpDet (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨2, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((GraphObs (SharpDet (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨2, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((GraphObs (SharpDet (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨3, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((GraphObs (SharpDet (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨3, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((GraphObs (SharpDet (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨3, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((GraphObs (SharpDet (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨3, by decide⟩ ⟨1, by decide⟩) := by decide
example : (capacity (fun i : Fin 2 => 2 ^ ((fun _ : Fin 2 => 2)) i) = 16) := by decide
example : (singletonOrig (0 : Fin 16) (0 : Fin 16)) := by decide
example : ¬ (singletonOrig (0 : Fin 16) (1 : Fin 16)) := by decide
example : ¬ (singletonOrig (0 : Fin 16) (2 : Fin 16)) := by decide
example : ¬ (singletonOrig (0 : Fin 16) (3 : Fin 16)) := by decide
example : ¬ (singletonOrig (0 : Fin 16) (4 : Fin 16)) := by decide
example : ¬ (singletonOrig (0 : Fin 16) (5 : Fin 16)) := by decide
example : ¬ (singletonOrig (0 : Fin 16) (6 : Fin 16)) := by decide
example : ¬ (singletonOrig (0 : Fin 16) (7 : Fin 16)) := by decide
example : ¬ (singletonOrig (0 : Fin 16) (8 : Fin 16)) := by decide
example : ¬ (singletonOrig (0 : Fin 16) (9 : Fin 16)) := by decide
example : ¬ (singletonOrig (0 : Fin 16) (10 : Fin 16)) := by decide
example : ¬ (singletonOrig (0 : Fin 16) (11 : Fin 16)) := by decide
example : ¬ (singletonOrig (0 : Fin 16) (12 : Fin 16)) := by decide
example : ¬ (singletonOrig (0 : Fin 16) (13 : Fin 16)) := by decide
example : ¬ (singletonOrig (0 : Fin 16) (14 : Fin 16)) := by decide
example : ¬ (singletonOrig (0 : Fin 16) (15 : Fin 16)) := by decide
example : ¬ (singletonOrig (1 : Fin 16) (0 : Fin 16)) := by decide
example : (singletonOrig (1 : Fin 16) (1 : Fin 16)) := by decide
example : ¬ (singletonOrig (1 : Fin 16) (2 : Fin 16)) := by decide
example : ¬ (singletonOrig (1 : Fin 16) (3 : Fin 16)) := by decide
example : ¬ (singletonOrig (1 : Fin 16) (4 : Fin 16)) := by decide
example : ¬ (singletonOrig (1 : Fin 16) (5 : Fin 16)) := by decide
example : ¬ (singletonOrig (1 : Fin 16) (6 : Fin 16)) := by decide
example : ¬ (singletonOrig (1 : Fin 16) (7 : Fin 16)) := by decide
example : ¬ (singletonOrig (1 : Fin 16) (8 : Fin 16)) := by decide
example : ¬ (singletonOrig (1 : Fin 16) (9 : Fin 16)) := by decide
example : ¬ (singletonOrig (1 : Fin 16) (10 : Fin 16)) := by decide
example : ¬ (singletonOrig (1 : Fin 16) (11 : Fin 16)) := by decide
example : ¬ (singletonOrig (1 : Fin 16) (12 : Fin 16)) := by decide
example : ¬ (singletonOrig (1 : Fin 16) (13 : Fin 16)) := by decide
example : ¬ (singletonOrig (1 : Fin 16) (14 : Fin 16)) := by decide
example : ¬ (singletonOrig (1 : Fin 16) (15 : Fin 16)) := by decide
example : ¬ (singletonOrig (2 : Fin 16) (0 : Fin 16)) := by decide
example : ¬ (singletonOrig (2 : Fin 16) (1 : Fin 16)) := by decide
example : (singletonOrig (2 : Fin 16) (2 : Fin 16)) := by decide
example : ¬ (singletonOrig (2 : Fin 16) (3 : Fin 16)) := by decide
example : ¬ (singletonOrig (2 : Fin 16) (4 : Fin 16)) := by decide
example : ¬ (singletonOrig (2 : Fin 16) (5 : Fin 16)) := by decide
example : ¬ (singletonOrig (2 : Fin 16) (6 : Fin 16)) := by decide
example : ¬ (singletonOrig (2 : Fin 16) (7 : Fin 16)) := by decide
example : ¬ (singletonOrig (2 : Fin 16) (8 : Fin 16)) := by decide
example : ¬ (singletonOrig (2 : Fin 16) (9 : Fin 16)) := by decide
example : ¬ (singletonOrig (2 : Fin 16) (10 : Fin 16)) := by decide
example : ¬ (singletonOrig (2 : Fin 16) (11 : Fin 16)) := by decide
example : ¬ (singletonOrig (2 : Fin 16) (12 : Fin 16)) := by decide
example : ¬ (singletonOrig (2 : Fin 16) (13 : Fin 16)) := by decide
example : ¬ (singletonOrig (2 : Fin 16) (14 : Fin 16)) := by decide
example : ¬ (singletonOrig (2 : Fin 16) (15 : Fin 16)) := by decide
example : ¬ (singletonOrig (3 : Fin 16) (0 : Fin 16)) := by decide
example : ¬ (singletonOrig (3 : Fin 16) (1 : Fin 16)) := by decide
example : ¬ (singletonOrig (3 : Fin 16) (2 : Fin 16)) := by decide
example : (singletonOrig (3 : Fin 16) (3 : Fin 16)) := by decide
example : ¬ (singletonOrig (3 : Fin 16) (4 : Fin 16)) := by decide
example : ¬ (singletonOrig (3 : Fin 16) (5 : Fin 16)) := by decide
example : ¬ (singletonOrig (3 : Fin 16) (6 : Fin 16)) := by decide
example : ¬ (singletonOrig (3 : Fin 16) (7 : Fin 16)) := by decide
example : ¬ (singletonOrig (3 : Fin 16) (8 : Fin 16)) := by decide
example : ¬ (singletonOrig (3 : Fin 16) (9 : Fin 16)) := by decide
example : ¬ (singletonOrig (3 : Fin 16) (10 : Fin 16)) := by decide
example : ¬ (singletonOrig (3 : Fin 16) (11 : Fin 16)) := by decide
example : ¬ (singletonOrig (3 : Fin 16) (12 : Fin 16)) := by decide
example : ¬ (singletonOrig (3 : Fin 16) (13 : Fin 16)) := by decide
example : ¬ (singletonOrig (3 : Fin 16) (14 : Fin 16)) := by decide
example : ¬ (singletonOrig (3 : Fin 16) (15 : Fin 16)) := by decide
example : ¬ (singletonOrig (4 : Fin 16) (0 : Fin 16)) := by decide
example : ¬ (singletonOrig (4 : Fin 16) (1 : Fin 16)) := by decide
example : ¬ (singletonOrig (4 : Fin 16) (2 : Fin 16)) := by decide
example : ¬ (singletonOrig (4 : Fin 16) (3 : Fin 16)) := by decide
example : (singletonOrig (4 : Fin 16) (4 : Fin 16)) := by decide
example : ¬ (singletonOrig (4 : Fin 16) (5 : Fin 16)) := by decide
example : ¬ (singletonOrig (4 : Fin 16) (6 : Fin 16)) := by decide
example : ¬ (singletonOrig (4 : Fin 16) (7 : Fin 16)) := by decide
example : ¬ (singletonOrig (4 : Fin 16) (8 : Fin 16)) := by decide
example : ¬ (singletonOrig (4 : Fin 16) (9 : Fin 16)) := by decide
example : ¬ (singletonOrig (4 : Fin 16) (10 : Fin 16)) := by decide
example : ¬ (singletonOrig (4 : Fin 16) (11 : Fin 16)) := by decide
example : ¬ (singletonOrig (4 : Fin 16) (12 : Fin 16)) := by decide
example : ¬ (singletonOrig (4 : Fin 16) (13 : Fin 16)) := by decide
example : ¬ (singletonOrig (4 : Fin 16) (14 : Fin 16)) := by decide
example : ¬ (singletonOrig (4 : Fin 16) (15 : Fin 16)) := by decide
example : ¬ (singletonOrig (5 : Fin 16) (0 : Fin 16)) := by decide
example : ¬ (singletonOrig (5 : Fin 16) (1 : Fin 16)) := by decide
example : ¬ (singletonOrig (5 : Fin 16) (2 : Fin 16)) := by decide
example : ¬ (singletonOrig (5 : Fin 16) (3 : Fin 16)) := by decide
example : ¬ (singletonOrig (5 : Fin 16) (4 : Fin 16)) := by decide
example : (singletonOrig (5 : Fin 16) (5 : Fin 16)) := by decide
example : ¬ (singletonOrig (5 : Fin 16) (6 : Fin 16)) := by decide
example : ¬ (singletonOrig (5 : Fin 16) (7 : Fin 16)) := by decide
example : ¬ (singletonOrig (5 : Fin 16) (8 : Fin 16)) := by decide
example : ¬ (singletonOrig (5 : Fin 16) (9 : Fin 16)) := by decide
example : ¬ (singletonOrig (5 : Fin 16) (10 : Fin 16)) := by decide
example : ¬ (singletonOrig (5 : Fin 16) (11 : Fin 16)) := by decide
example : ¬ (singletonOrig (5 : Fin 16) (12 : Fin 16)) := by decide
example : ¬ (singletonOrig (5 : Fin 16) (13 : Fin 16)) := by decide
example : ¬ (singletonOrig (5 : Fin 16) (14 : Fin 16)) := by decide
example : ¬ (singletonOrig (5 : Fin 16) (15 : Fin 16)) := by decide
example : ¬ (singletonOrig (6 : Fin 16) (0 : Fin 16)) := by decide
example : ¬ (singletonOrig (6 : Fin 16) (1 : Fin 16)) := by decide
example : ¬ (singletonOrig (6 : Fin 16) (2 : Fin 16)) := by decide
example : ¬ (singletonOrig (6 : Fin 16) (3 : Fin 16)) := by decide
example : ¬ (singletonOrig (6 : Fin 16) (4 : Fin 16)) := by decide
example : ¬ (singletonOrig (6 : Fin 16) (5 : Fin 16)) := by decide
example : (singletonOrig (6 : Fin 16) (6 : Fin 16)) := by decide
example : ¬ (singletonOrig (6 : Fin 16) (7 : Fin 16)) := by decide
example : ¬ (singletonOrig (6 : Fin 16) (8 : Fin 16)) := by decide
example : ¬ (singletonOrig (6 : Fin 16) (9 : Fin 16)) := by decide
example : ¬ (singletonOrig (6 : Fin 16) (10 : Fin 16)) := by decide
example : ¬ (singletonOrig (6 : Fin 16) (11 : Fin 16)) := by decide
example : ¬ (singletonOrig (6 : Fin 16) (12 : Fin 16)) := by decide
example : ¬ (singletonOrig (6 : Fin 16) (13 : Fin 16)) := by decide
example : ¬ (singletonOrig (6 : Fin 16) (14 : Fin 16)) := by decide
example : ¬ (singletonOrig (6 : Fin 16) (15 : Fin 16)) := by decide
example : ¬ (singletonOrig (7 : Fin 16) (0 : Fin 16)) := by decide
example : ¬ (singletonOrig (7 : Fin 16) (1 : Fin 16)) := by decide
example : ¬ (singletonOrig (7 : Fin 16) (2 : Fin 16)) := by decide
example : ¬ (singletonOrig (7 : Fin 16) (3 : Fin 16)) := by decide
example : ¬ (singletonOrig (7 : Fin 16) (4 : Fin 16)) := by decide
example : ¬ (singletonOrig (7 : Fin 16) (5 : Fin 16)) := by decide
example : ¬ (singletonOrig (7 : Fin 16) (6 : Fin 16)) := by decide
example : (singletonOrig (7 : Fin 16) (7 : Fin 16)) := by decide
example : ¬ (singletonOrig (7 : Fin 16) (8 : Fin 16)) := by decide
example : ¬ (singletonOrig (7 : Fin 16) (9 : Fin 16)) := by decide
example : ¬ (singletonOrig (7 : Fin 16) (10 : Fin 16)) := by decide
example : ¬ (singletonOrig (7 : Fin 16) (11 : Fin 16)) := by decide
example : ¬ (singletonOrig (7 : Fin 16) (12 : Fin 16)) := by decide
example : ¬ (singletonOrig (7 : Fin 16) (13 : Fin 16)) := by decide
example : ¬ (singletonOrig (7 : Fin 16) (14 : Fin 16)) := by decide
example : ¬ (singletonOrig (7 : Fin 16) (15 : Fin 16)) := by decide
example : ¬ (singletonOrig (8 : Fin 16) (0 : Fin 16)) := by decide
example : ¬ (singletonOrig (8 : Fin 16) (1 : Fin 16)) := by decide
example : ¬ (singletonOrig (8 : Fin 16) (2 : Fin 16)) := by decide
example : ¬ (singletonOrig (8 : Fin 16) (3 : Fin 16)) := by decide
example : ¬ (singletonOrig (8 : Fin 16) (4 : Fin 16)) := by decide
example : ¬ (singletonOrig (8 : Fin 16) (5 : Fin 16)) := by decide
example : ¬ (singletonOrig (8 : Fin 16) (6 : Fin 16)) := by decide
example : ¬ (singletonOrig (8 : Fin 16) (7 : Fin 16)) := by decide
example : (singletonOrig (8 : Fin 16) (8 : Fin 16)) := by decide
example : ¬ (singletonOrig (8 : Fin 16) (9 : Fin 16)) := by decide
example : ¬ (singletonOrig (8 : Fin 16) (10 : Fin 16)) := by decide
example : ¬ (singletonOrig (8 : Fin 16) (11 : Fin 16)) := by decide
example : ¬ (singletonOrig (8 : Fin 16) (12 : Fin 16)) := by decide
example : ¬ (singletonOrig (8 : Fin 16) (13 : Fin 16)) := by decide
example : ¬ (singletonOrig (8 : Fin 16) (14 : Fin 16)) := by decide
example : ¬ (singletonOrig (8 : Fin 16) (15 : Fin 16)) := by decide
example : ¬ (singletonOrig (9 : Fin 16) (0 : Fin 16)) := by decide
example : ¬ (singletonOrig (9 : Fin 16) (1 : Fin 16)) := by decide
example : ¬ (singletonOrig (9 : Fin 16) (2 : Fin 16)) := by decide
example : ¬ (singletonOrig (9 : Fin 16) (3 : Fin 16)) := by decide
example : ¬ (singletonOrig (9 : Fin 16) (4 : Fin 16)) := by decide
example : ¬ (singletonOrig (9 : Fin 16) (5 : Fin 16)) := by decide
example : ¬ (singletonOrig (9 : Fin 16) (6 : Fin 16)) := by decide
example : ¬ (singletonOrig (9 : Fin 16) (7 : Fin 16)) := by decide
example : ¬ (singletonOrig (9 : Fin 16) (8 : Fin 16)) := by decide
example : (singletonOrig (9 : Fin 16) (9 : Fin 16)) := by decide
example : ¬ (singletonOrig (9 : Fin 16) (10 : Fin 16)) := by decide
example : ¬ (singletonOrig (9 : Fin 16) (11 : Fin 16)) := by decide
example : ¬ (singletonOrig (9 : Fin 16) (12 : Fin 16)) := by decide
example : ¬ (singletonOrig (9 : Fin 16) (13 : Fin 16)) := by decide
example : ¬ (singletonOrig (9 : Fin 16) (14 : Fin 16)) := by decide
example : ¬ (singletonOrig (9 : Fin 16) (15 : Fin 16)) := by decide
example : ¬ (singletonOrig (10 : Fin 16) (0 : Fin 16)) := by decide
example : ¬ (singletonOrig (10 : Fin 16) (1 : Fin 16)) := by decide
example : ¬ (singletonOrig (10 : Fin 16) (2 : Fin 16)) := by decide
example : ¬ (singletonOrig (10 : Fin 16) (3 : Fin 16)) := by decide
example : ¬ (singletonOrig (10 : Fin 16) (4 : Fin 16)) := by decide
example : ¬ (singletonOrig (10 : Fin 16) (5 : Fin 16)) := by decide
example : ¬ (singletonOrig (10 : Fin 16) (6 : Fin 16)) := by decide
example : ¬ (singletonOrig (10 : Fin 16) (7 : Fin 16)) := by decide
example : ¬ (singletonOrig (10 : Fin 16) (8 : Fin 16)) := by decide
example : ¬ (singletonOrig (10 : Fin 16) (9 : Fin 16)) := by decide
example : (singletonOrig (10 : Fin 16) (10 : Fin 16)) := by decide
example : ¬ (singletonOrig (10 : Fin 16) (11 : Fin 16)) := by decide
example : ¬ (singletonOrig (10 : Fin 16) (12 : Fin 16)) := by decide
example : ¬ (singletonOrig (10 : Fin 16) (13 : Fin 16)) := by decide
example : ¬ (singletonOrig (10 : Fin 16) (14 : Fin 16)) := by decide
example : ¬ (singletonOrig (10 : Fin 16) (15 : Fin 16)) := by decide
example : ¬ (singletonOrig (11 : Fin 16) (0 : Fin 16)) := by decide
example : ¬ (singletonOrig (11 : Fin 16) (1 : Fin 16)) := by decide
example : ¬ (singletonOrig (11 : Fin 16) (2 : Fin 16)) := by decide
example : ¬ (singletonOrig (11 : Fin 16) (3 : Fin 16)) := by decide
example : ¬ (singletonOrig (11 : Fin 16) (4 : Fin 16)) := by decide
example : ¬ (singletonOrig (11 : Fin 16) (5 : Fin 16)) := by decide
example : ¬ (singletonOrig (11 : Fin 16) (6 : Fin 16)) := by decide
example : ¬ (singletonOrig (11 : Fin 16) (7 : Fin 16)) := by decide
example : ¬ (singletonOrig (11 : Fin 16) (8 : Fin 16)) := by decide
example : ¬ (singletonOrig (11 : Fin 16) (9 : Fin 16)) := by decide
example : ¬ (singletonOrig (11 : Fin 16) (10 : Fin 16)) := by decide
example : (singletonOrig (11 : Fin 16) (11 : Fin 16)) := by decide
example : ¬ (singletonOrig (11 : Fin 16) (12 : Fin 16)) := by decide
example : ¬ (singletonOrig (11 : Fin 16) (13 : Fin 16)) := by decide
example : ¬ (singletonOrig (11 : Fin 16) (14 : Fin 16)) := by decide
example : ¬ (singletonOrig (11 : Fin 16) (15 : Fin 16)) := by decide
example : ¬ (singletonOrig (12 : Fin 16) (0 : Fin 16)) := by decide
example : ¬ (singletonOrig (12 : Fin 16) (1 : Fin 16)) := by decide
example : ¬ (singletonOrig (12 : Fin 16) (2 : Fin 16)) := by decide
example : ¬ (singletonOrig (12 : Fin 16) (3 : Fin 16)) := by decide
example : ¬ (singletonOrig (12 : Fin 16) (4 : Fin 16)) := by decide
example : ¬ (singletonOrig (12 : Fin 16) (5 : Fin 16)) := by decide
example : ¬ (singletonOrig (12 : Fin 16) (6 : Fin 16)) := by decide
example : ¬ (singletonOrig (12 : Fin 16) (7 : Fin 16)) := by decide
example : ¬ (singletonOrig (12 : Fin 16) (8 : Fin 16)) := by decide
example : ¬ (singletonOrig (12 : Fin 16) (9 : Fin 16)) := by decide
example : ¬ (singletonOrig (12 : Fin 16) (10 : Fin 16)) := by decide
example : ¬ (singletonOrig (12 : Fin 16) (11 : Fin 16)) := by decide
example : (singletonOrig (12 : Fin 16) (12 : Fin 16)) := by decide
example : ¬ (singletonOrig (12 : Fin 16) (13 : Fin 16)) := by decide
example : ¬ (singletonOrig (12 : Fin 16) (14 : Fin 16)) := by decide
example : ¬ (singletonOrig (12 : Fin 16) (15 : Fin 16)) := by decide
example : ¬ (singletonOrig (13 : Fin 16) (0 : Fin 16)) := by decide
example : ¬ (singletonOrig (13 : Fin 16) (1 : Fin 16)) := by decide
example : ¬ (singletonOrig (13 : Fin 16) (2 : Fin 16)) := by decide
example : ¬ (singletonOrig (13 : Fin 16) (3 : Fin 16)) := by decide
example : ¬ (singletonOrig (13 : Fin 16) (4 : Fin 16)) := by decide
example : ¬ (singletonOrig (13 : Fin 16) (5 : Fin 16)) := by decide
example : ¬ (singletonOrig (13 : Fin 16) (6 : Fin 16)) := by decide
example : ¬ (singletonOrig (13 : Fin 16) (7 : Fin 16)) := by decide
example : ¬ (singletonOrig (13 : Fin 16) (8 : Fin 16)) := by decide
example : ¬ (singletonOrig (13 : Fin 16) (9 : Fin 16)) := by decide
example : ¬ (singletonOrig (13 : Fin 16) (10 : Fin 16)) := by decide
example : ¬ (singletonOrig (13 : Fin 16) (11 : Fin 16)) := by decide
example : ¬ (singletonOrig (13 : Fin 16) (12 : Fin 16)) := by decide
example : (singletonOrig (13 : Fin 16) (13 : Fin 16)) := by decide
example : ¬ (singletonOrig (13 : Fin 16) (14 : Fin 16)) := by decide
example : ¬ (singletonOrig (13 : Fin 16) (15 : Fin 16)) := by decide
example : ¬ (singletonOrig (14 : Fin 16) (0 : Fin 16)) := by decide
example : ¬ (singletonOrig (14 : Fin 16) (1 : Fin 16)) := by decide
example : ¬ (singletonOrig (14 : Fin 16) (2 : Fin 16)) := by decide
example : ¬ (singletonOrig (14 : Fin 16) (3 : Fin 16)) := by decide
example : ¬ (singletonOrig (14 : Fin 16) (4 : Fin 16)) := by decide
example : ¬ (singletonOrig (14 : Fin 16) (5 : Fin 16)) := by decide
example : ¬ (singletonOrig (14 : Fin 16) (6 : Fin 16)) := by decide
example : ¬ (singletonOrig (14 : Fin 16) (7 : Fin 16)) := by decide
example : ¬ (singletonOrig (14 : Fin 16) (8 : Fin 16)) := by decide
example : ¬ (singletonOrig (14 : Fin 16) (9 : Fin 16)) := by decide
example : ¬ (singletonOrig (14 : Fin 16) (10 : Fin 16)) := by decide
example : ¬ (singletonOrig (14 : Fin 16) (11 : Fin 16)) := by decide
example : ¬ (singletonOrig (14 : Fin 16) (12 : Fin 16)) := by decide
example : ¬ (singletonOrig (14 : Fin 16) (13 : Fin 16)) := by decide
example : (singletonOrig (14 : Fin 16) (14 : Fin 16)) := by decide
example : ¬ (singletonOrig (14 : Fin 16) (15 : Fin 16)) := by decide
example : ¬ (singletonOrig (15 : Fin 16) (0 : Fin 16)) := by decide
example : ¬ (singletonOrig (15 : Fin 16) (1 : Fin 16)) := by decide
example : ¬ (singletonOrig (15 : Fin 16) (2 : Fin 16)) := by decide
example : ¬ (singletonOrig (15 : Fin 16) (3 : Fin 16)) := by decide
example : ¬ (singletonOrig (15 : Fin 16) (4 : Fin 16)) := by decide
example : ¬ (singletonOrig (15 : Fin 16) (5 : Fin 16)) := by decide
example : ¬ (singletonOrig (15 : Fin 16) (6 : Fin 16)) := by decide
example : ¬ (singletonOrig (15 : Fin 16) (7 : Fin 16)) := by decide
example : ¬ (singletonOrig (15 : Fin 16) (8 : Fin 16)) := by decide
example : ¬ (singletonOrig (15 : Fin 16) (9 : Fin 16)) := by decide
example : ¬ (singletonOrig (15 : Fin 16) (10 : Fin 16)) := by decide
example : ¬ (singletonOrig (15 : Fin 16) (11 : Fin 16)) := by decide
example : ¬ (singletonOrig (15 : Fin 16) (12 : Fin 16)) := by decide
example : ¬ (singletonOrig (15 : Fin 16) (13 : Fin 16)) := by decide
example : ¬ (singletonOrig (15 : Fin 16) (14 : Fin 16)) := by decide
example : (singletonOrig (15 : Fin 16) (15 : Fin 16)) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨0, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨0, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨1, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨1, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨1, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨1, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨2, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨2, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨2, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨2, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨3, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨3, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨3, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨3, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨4, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨4, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨4, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨4, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨5, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨5, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨5, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨5, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨6, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨6, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨6, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨6, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨7, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨7, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨7, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨7, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨8, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨8, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨8, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨8, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨9, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨9, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨9, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨9, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨10, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨10, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨10, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨10, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨11, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨11, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨11, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨11, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨12, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨12, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨12, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨12, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨13, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨13, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨13, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨13, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨14, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨14, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨14, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨14, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨15, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨15, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨15, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpRel (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨15, by decide⟩ ⟨1, by decide⟩) := by decide
example : (capacity (fun i : Fin 2 => 2 ^ ((fun _ : Fin 2 => 2)) i - 1) = 9) := by decide
example : (singletonOrig (0 : Fin 9) (0 : Fin 9)) := by decide
example : ¬ (singletonOrig (0 : Fin 9) (1 : Fin 9)) := by decide
example : ¬ (singletonOrig (0 : Fin 9) (2 : Fin 9)) := by decide
example : ¬ (singletonOrig (0 : Fin 9) (3 : Fin 9)) := by decide
example : ¬ (singletonOrig (0 : Fin 9) (4 : Fin 9)) := by decide
example : ¬ (singletonOrig (0 : Fin 9) (5 : Fin 9)) := by decide
example : ¬ (singletonOrig (0 : Fin 9) (6 : Fin 9)) := by decide
example : ¬ (singletonOrig (0 : Fin 9) (7 : Fin 9)) := by decide
example : ¬ (singletonOrig (0 : Fin 9) (8 : Fin 9)) := by decide
example : ¬ (singletonOrig (1 : Fin 9) (0 : Fin 9)) := by decide
example : (singletonOrig (1 : Fin 9) (1 : Fin 9)) := by decide
example : ¬ (singletonOrig (1 : Fin 9) (2 : Fin 9)) := by decide
example : ¬ (singletonOrig (1 : Fin 9) (3 : Fin 9)) := by decide
example : ¬ (singletonOrig (1 : Fin 9) (4 : Fin 9)) := by decide
example : ¬ (singletonOrig (1 : Fin 9) (5 : Fin 9)) := by decide
example : ¬ (singletonOrig (1 : Fin 9) (6 : Fin 9)) := by decide
example : ¬ (singletonOrig (1 : Fin 9) (7 : Fin 9)) := by decide
example : ¬ (singletonOrig (1 : Fin 9) (8 : Fin 9)) := by decide
example : ¬ (singletonOrig (2 : Fin 9) (0 : Fin 9)) := by decide
example : ¬ (singletonOrig (2 : Fin 9) (1 : Fin 9)) := by decide
example : (singletonOrig (2 : Fin 9) (2 : Fin 9)) := by decide
example : ¬ (singletonOrig (2 : Fin 9) (3 : Fin 9)) := by decide
example : ¬ (singletonOrig (2 : Fin 9) (4 : Fin 9)) := by decide
example : ¬ (singletonOrig (2 : Fin 9) (5 : Fin 9)) := by decide
example : ¬ (singletonOrig (2 : Fin 9) (6 : Fin 9)) := by decide
example : ¬ (singletonOrig (2 : Fin 9) (7 : Fin 9)) := by decide
example : ¬ (singletonOrig (2 : Fin 9) (8 : Fin 9)) := by decide
example : ¬ (singletonOrig (3 : Fin 9) (0 : Fin 9)) := by decide
example : ¬ (singletonOrig (3 : Fin 9) (1 : Fin 9)) := by decide
example : ¬ (singletonOrig (3 : Fin 9) (2 : Fin 9)) := by decide
example : (singletonOrig (3 : Fin 9) (3 : Fin 9)) := by decide
example : ¬ (singletonOrig (3 : Fin 9) (4 : Fin 9)) := by decide
example : ¬ (singletonOrig (3 : Fin 9) (5 : Fin 9)) := by decide
example : ¬ (singletonOrig (3 : Fin 9) (6 : Fin 9)) := by decide
example : ¬ (singletonOrig (3 : Fin 9) (7 : Fin 9)) := by decide
example : ¬ (singletonOrig (3 : Fin 9) (8 : Fin 9)) := by decide
example : ¬ (singletonOrig (4 : Fin 9) (0 : Fin 9)) := by decide
example : ¬ (singletonOrig (4 : Fin 9) (1 : Fin 9)) := by decide
example : ¬ (singletonOrig (4 : Fin 9) (2 : Fin 9)) := by decide
example : ¬ (singletonOrig (4 : Fin 9) (3 : Fin 9)) := by decide
example : (singletonOrig (4 : Fin 9) (4 : Fin 9)) := by decide
example : ¬ (singletonOrig (4 : Fin 9) (5 : Fin 9)) := by decide
example : ¬ (singletonOrig (4 : Fin 9) (6 : Fin 9)) := by decide
example : ¬ (singletonOrig (4 : Fin 9) (7 : Fin 9)) := by decide
example : ¬ (singletonOrig (4 : Fin 9) (8 : Fin 9)) := by decide
example : ¬ (singletonOrig (5 : Fin 9) (0 : Fin 9)) := by decide
example : ¬ (singletonOrig (5 : Fin 9) (1 : Fin 9)) := by decide
example : ¬ (singletonOrig (5 : Fin 9) (2 : Fin 9)) := by decide
example : ¬ (singletonOrig (5 : Fin 9) (3 : Fin 9)) := by decide
example : ¬ (singletonOrig (5 : Fin 9) (4 : Fin 9)) := by decide
example : (singletonOrig (5 : Fin 9) (5 : Fin 9)) := by decide
example : ¬ (singletonOrig (5 : Fin 9) (6 : Fin 9)) := by decide
example : ¬ (singletonOrig (5 : Fin 9) (7 : Fin 9)) := by decide
example : ¬ (singletonOrig (5 : Fin 9) (8 : Fin 9)) := by decide
example : ¬ (singletonOrig (6 : Fin 9) (0 : Fin 9)) := by decide
example : ¬ (singletonOrig (6 : Fin 9) (1 : Fin 9)) := by decide
example : ¬ (singletonOrig (6 : Fin 9) (2 : Fin 9)) := by decide
example : ¬ (singletonOrig (6 : Fin 9) (3 : Fin 9)) := by decide
example : ¬ (singletonOrig (6 : Fin 9) (4 : Fin 9)) := by decide
example : ¬ (singletonOrig (6 : Fin 9) (5 : Fin 9)) := by decide
example : (singletonOrig (6 : Fin 9) (6 : Fin 9)) := by decide
example : ¬ (singletonOrig (6 : Fin 9) (7 : Fin 9)) := by decide
example : ¬ (singletonOrig (6 : Fin 9) (8 : Fin 9)) := by decide
example : ¬ (singletonOrig (7 : Fin 9) (0 : Fin 9)) := by decide
example : ¬ (singletonOrig (7 : Fin 9) (1 : Fin 9)) := by decide
example : ¬ (singletonOrig (7 : Fin 9) (2 : Fin 9)) := by decide
example : ¬ (singletonOrig (7 : Fin 9) (3 : Fin 9)) := by decide
example : ¬ (singletonOrig (7 : Fin 9) (4 : Fin 9)) := by decide
example : ¬ (singletonOrig (7 : Fin 9) (5 : Fin 9)) := by decide
example : ¬ (singletonOrig (7 : Fin 9) (6 : Fin 9)) := by decide
example : (singletonOrig (7 : Fin 9) (7 : Fin 9)) := by decide
example : ¬ (singletonOrig (7 : Fin 9) (8 : Fin 9)) := by decide
example : ¬ (singletonOrig (8 : Fin 9) (0 : Fin 9)) := by decide
example : ¬ (singletonOrig (8 : Fin 9) (1 : Fin 9)) := by decide
example : ¬ (singletonOrig (8 : Fin 9) (2 : Fin 9)) := by decide
example : ¬ (singletonOrig (8 : Fin 9) (3 : Fin 9)) := by decide
example : ¬ (singletonOrig (8 : Fin 9) (4 : Fin 9)) := by decide
example : ¬ (singletonOrig (8 : Fin 9) (5 : Fin 9)) := by decide
example : ¬ (singletonOrig (8 : Fin 9) (6 : Fin 9)) := by decide
example : ¬ (singletonOrig (8 : Fin 9) (7 : Fin 9)) := by decide
example : (singletonOrig (8 : Fin 9) (8 : Fin 9)) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨0, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨0, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨1, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨1, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨1, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨1, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨2, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨2, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨2, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨2, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨3, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨3, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨3, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨3, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨4, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨4, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨4, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨4, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨5, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨5, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨5, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨5, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨6, by decide⟩ ⟨0, by decide⟩) := by decide
example : ¬ ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨6, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨6, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨6, by decide⟩ ⟨1, by decide⟩) := by decide
example : ¬ ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨7, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨7, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨7, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨7, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨8, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨0, by decide⟩ ⟨8, by decide⟩ ⟨1, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨8, by decide⟩ ⟨0, by decide⟩) := by decide
example : ((BitObs (SharpLive (fun _ : Fin 2 => 2))) ⟨1, by decide⟩ ⟨8, by decide⟩ ⟨1, by decide⟩) := by decide

-- chain
example : (chain (0 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ (chain (0 : Fin 3) (1 : Fin 2)) := by decide
example : (chain (1 : Fin 3) (0 : Fin 2)) := by decide
example : (chain (1 : Fin 3) (1 : Fin 2)) := by decide
example : ¬ (chain (2 : Fin 3) (0 : Fin 2)) := by decide
example : (chain (2 : Fin 3) (1 : Fin 2)) := by decide
example : (chainLab () (0 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ (chainLab () (0 : Fin 3) (1 : Fin 2)) := by decide
example : (chainLab () (1 : Fin 3) (0 : Fin 2)) := by decide
example : (chainLab () (1 : Fin 3) (1 : Fin 2)) := by decide
example : ¬ (chainLab () (2 : Fin 3) (0 : Fin 2)) := by decide
example : (chainLab () (2 : Fin 3) (1 : Fin 2)) := by decide
example : ¬ (triangle (0 : Fin 3) (0 : Fin 3)) := by decide
example : (triangle (0 : Fin 3) (1 : Fin 3)) := by decide
example : (triangle (0 : Fin 3) (2 : Fin 3)) := by decide
example : (triangle (1 : Fin 3) (0 : Fin 3)) := by decide
example : ¬ (triangle (1 : Fin 3) (1 : Fin 3)) := by decide
example : (triangle (1 : Fin 3) (2 : Fin 3)) := by decide
example : (triangle (2 : Fin 3) (0 : Fin 3)) := by decide
example : (triangle (2 : Fin 3) (1 : Fin 3)) := by decide
example : ¬ (triangle (2 : Fin 3) (2 : Fin 3)) := by decide
example : (classLab () (0 : Fin 3) ()) := by decide
example : (classLab () (1 : Fin 3) ()) := by decide
example : (classLab () (2 : Fin 3) ()) := by decide
example : ¬ (emptyOrig (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (emptyOrig (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (emptyOrig (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (emptyOrig (1 : Fin 2) (1 : Fin 2)) := by decide

-- color
example : (cycleOrig (0 : Fin 5) (0 : Fin 5)) := by decide
example : (cycleOrig (0 : Fin 5) (1 : Fin 5)) := by decide
example : ¬ (cycleOrig (0 : Fin 5) (2 : Fin 5)) := by decide
example : ¬ (cycleOrig (0 : Fin 5) (3 : Fin 5)) := by decide
example : ¬ (cycleOrig (0 : Fin 5) (4 : Fin 5)) := by decide
example : ¬ (cycleOrig (1 : Fin 5) (0 : Fin 5)) := by decide
example : (cycleOrig (1 : Fin 5) (1 : Fin 5)) := by decide
example : (cycleOrig (1 : Fin 5) (2 : Fin 5)) := by decide
example : ¬ (cycleOrig (1 : Fin 5) (3 : Fin 5)) := by decide
example : ¬ (cycleOrig (1 : Fin 5) (4 : Fin 5)) := by decide
example : ¬ (cycleOrig (2 : Fin 5) (0 : Fin 5)) := by decide
example : ¬ (cycleOrig (2 : Fin 5) (1 : Fin 5)) := by decide
example : (cycleOrig (2 : Fin 5) (2 : Fin 5)) := by decide
example : (cycleOrig (2 : Fin 5) (3 : Fin 5)) := by decide
example : ¬ (cycleOrig (2 : Fin 5) (4 : Fin 5)) := by decide
example : ¬ (cycleOrig (3 : Fin 5) (0 : Fin 5)) := by decide
example : ¬ (cycleOrig (3 : Fin 5) (1 : Fin 5)) := by decide
example : ¬ (cycleOrig (3 : Fin 5) (2 : Fin 5)) := by decide
example : (cycleOrig (3 : Fin 5) (3 : Fin 5)) := by decide
example : (cycleOrig (3 : Fin 5) (4 : Fin 5)) := by decide
example : (cycleOrig (4 : Fin 5) (0 : Fin 5)) := by decide
example : ¬ (cycleOrig (4 : Fin 5) (1 : Fin 5)) := by decide
example : ¬ (cycleOrig (4 : Fin 5) (2 : Fin 5)) := by decide
example : ¬ (cycleOrig (4 : Fin 5) (3 : Fin 5)) := by decide
example : (cycleOrig (4 : Fin 5) (4 : Fin 5)) := by decide
example : ((fun x (c : Fin 3) => cycleThree x = c) (0 : Fin 5) (0 : Fin 3)) := by decide
example : ¬ ((fun x (c : Fin 3) => cycleThree x = c) (0 : Fin 5) (1 : Fin 3)) := by decide
example : ¬ ((fun x (c : Fin 3) => cycleThree x = c) (0 : Fin 5) (2 : Fin 3)) := by decide
example : ¬ ((fun x (c : Fin 3) => cycleThree x = c) (1 : Fin 5) (0 : Fin 3)) := by decide
example : ((fun x (c : Fin 3) => cycleThree x = c) (1 : Fin 5) (1 : Fin 3)) := by decide
example : ¬ ((fun x (c : Fin 3) => cycleThree x = c) (1 : Fin 5) (2 : Fin 3)) := by decide
example : ¬ ((fun x (c : Fin 3) => cycleThree x = c) (2 : Fin 5) (0 : Fin 3)) := by decide
example : ((fun x (c : Fin 3) => cycleThree x = c) (2 : Fin 5) (1 : Fin 3)) := by decide
example : ¬ ((fun x (c : Fin 3) => cycleThree x = c) (2 : Fin 5) (2 : Fin 3)) := by decide
example : ¬ ((fun x (c : Fin 3) => cycleThree x = c) (3 : Fin 5) (0 : Fin 3)) := by decide
example : ¬ ((fun x (c : Fin 3) => cycleThree x = c) (3 : Fin 5) (1 : Fin 3)) := by decide
example : ((fun x (c : Fin 3) => cycleThree x = c) (3 : Fin 5) (2 : Fin 3)) := by decide
example : ((fun x (c : Fin 3) => cycleThree x = c) (4 : Fin 5) (0 : Fin 3)) := by decide
example : ¬ ((fun x (c : Fin 3) => cycleThree x = c) (4 : Fin 5) (1 : Fin 3)) := by decide
example : ¬ ((fun x (c : Fin 3) => cycleThree x = c) (4 : Fin 5) (2 : Fin 3)) := by decide

-- count
example : (singletonOrig (0 : Fin 3) (0 : Fin 3)) := by decide
example : ¬ (singletonOrig (0 : Fin 3) (1 : Fin 3)) := by decide
example : ¬ (singletonOrig (0 : Fin 3) (2 : Fin 3)) := by decide
example : ¬ (singletonOrig (1 : Fin 3) (0 : Fin 3)) := by decide
example : (singletonOrig (1 : Fin 3) (1 : Fin 3)) := by decide
example : ¬ (singletonOrig (1 : Fin 3) (2 : Fin 3)) := by decide
example : ¬ (singletonOrig (2 : Fin 3) (0 : Fin 3)) := by decide
example : ¬ (singletonOrig (2 : Fin 3) (1 : Fin 3)) := by decide
example : (singletonOrig (2 : Fin 3) (2 : Fin 3)) := by decide
example : (binaryContexts (0 : Fin 2) (0 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ (binaryContexts (0 : Fin 2) (0 : Fin 3) (1 : Fin 2)) := by decide
example : (binaryContexts (0 : Fin 2) (1 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ (binaryContexts (0 : Fin 2) (1 : Fin 3) (1 : Fin 2)) := by decide
example : ¬ (binaryContexts (0 : Fin 2) (2 : Fin 3) (0 : Fin 2)) := by decide
example : (binaryContexts (0 : Fin 2) (2 : Fin 3) (1 : Fin 2)) := by decide
example : (binaryContexts (1 : Fin 2) (0 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ (binaryContexts (1 : Fin 2) (0 : Fin 3) (1 : Fin 2)) := by decide
example : ¬ (binaryContexts (1 : Fin 2) (1 : Fin 3) (0 : Fin 2)) := by decide
example : (binaryContexts (1 : Fin 2) (1 : Fin 3) (1 : Fin 2)) := by decide
example : (binaryContexts (1 : Fin 2) (2 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ (binaryContexts (1 : Fin 2) (2 : Fin 3) (1 : Fin 2)) := by decide
example : (singletonOrig (0 : Fin 3) (0 : Fin 3)) := by decide
example : ¬ (singletonOrig (0 : Fin 3) (1 : Fin 3)) := by decide
example : ¬ (singletonOrig (0 : Fin 3) (2 : Fin 3)) := by decide
example : ¬ (singletonOrig (1 : Fin 3) (0 : Fin 3)) := by decide
example : (singletonOrig (1 : Fin 3) (1 : Fin 3)) := by decide
example : ¬ (singletonOrig (1 : Fin 3) (2 : Fin 3)) := by decide
example : ¬ (singletonOrig (2 : Fin 3) (0 : Fin 3)) := by decide
example : ¬ (singletonOrig (2 : Fin 3) (1 : Fin 3)) := by decide
example : (singletonOrig (2 : Fin 3) (2 : Fin 3)) := by decide
example : (relationalOutputs () (0 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ (relationalOutputs () (0 : Fin 3) (1 : Fin 2)) := by decide
example : ¬ (relationalOutputs () (1 : Fin 3) (0 : Fin 2)) := by decide
example : (relationalOutputs () (1 : Fin 3) (1 : Fin 2)) := by decide
example : (relationalOutputs () (2 : Fin 3) (0 : Fin 2)) := by decide
example : (relationalOutputs () (2 : Fin 3) (1 : Fin 2)) := by decide
example : (unusedOrig (0 : Fin 1) (0 : Fin 3)) := by decide
example : ¬ (unusedOrig (0 : Fin 1) (1 : Fin 3)) := by decide
example : ¬ (unusedOrig (0 : Fin 1) (2 : Fin 3)) := by decide
example : (oneObs () (0 : Fin 1) (0 : Fin 2)) := by decide
example : ¬ (oneObs () (0 : Fin 1) (1 : Fin 2)) := by decide
example : (concentratedOrig (0 : Fin 1) (0 : Fin 3)) := by decide
example : (concentratedOrig (0 : Fin 1) (1 : Fin 3)) := by decide
example : (concentratedOrig (0 : Fin 1) (2 : Fin 3)) := by decide
example : (oneObs () (0 : Fin 1) (0 : Fin 2)) := by decide
example : ¬ (oneObs () (0 : Fin 1) (1 : Fin 2)) := by decide

-- interface
example : (commonOrig (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (commonOrig (0 : Fin 2) (1 : Fin 2)) := by decide
example : (commonOrig (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (commonOrig (1 : Fin 2) (1 : Fin 2)) := by decide
example : (classLab () (0 : Fin 2) ()) := by decide
example : (classLab () (1 : Fin 2) ()) := by decide
example : (oneObs () (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (oneObs () (0 : Fin 2) (1 : Fin 2)) := by decide
example : (oneObs () (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (oneObs () (1 : Fin 2) (1 : Fin 2)) := by decide
example : ((oneObs (X := Fin 1)) () (0 : Fin 1) (0 : Fin 2)) := by decide
example : ¬ ((oneObs (X := Fin 1)) () (0 : Fin 1) (1 : Fin 2)) := by decide
example : (singletonOrig (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (singletonOrig (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (singletonOrig (1 : Fin 2) (0 : Fin 2)) := by decide
example : (singletonOrig (1 : Fin 2) (1 : Fin 2)) := by decide
example : (classLab () (0 : Fin 2) ()) := by decide
example : (classLab () (1 : Fin 2) ()) := by decide
example : (oneObs () (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (oneObs () (0 : Fin 2) (1 : Fin 2)) := by decide
example : (oneObs () (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (oneObs () (1 : Fin 2) (1 : Fin 2)) := by decide
example : ((oneObs (X := Fin 1)) () (0 : Fin 1) (0 : Fin 2)) := by decide
example : ¬ ((oneObs (X := Fin 1)) () (0 : Fin 1) (1 : Fin 2)) := by decide
example : ((fun x (z : Fin 2) => interfaceState x = z) (0 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ ((fun x (z : Fin 2) => interfaceState x = z) (0 : Fin 3) (1 : Fin 2)) := by decide
example : ((fun x (z : Fin 2) => interfaceState x = z) (1 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ ((fun x (z : Fin 2) => interfaceState x = z) (1 : Fin 3) (1 : Fin 2)) := by decide
example : ¬ ((fun x (z : Fin 2) => interfaceState x = z) (2 : Fin 3) (0 : Fin 2)) := by decide
example : ((fun x (z : Fin 2) => interfaceState x = z) (2 : Fin 3) (1 : Fin 2)) := by decide
example : (viaInterface () (0 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ (viaInterface () (0 : Fin 3) (1 : Fin 2)) := by decide
example : (viaInterface () (1 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ (viaInterface () (1 : Fin 3) (1 : Fin 2)) := by decide
example : ¬ (viaInterface () (2 : Fin 3) (0 : Fin 2)) := by decide
example : (viaInterface () (2 : Fin 3) (1 : Fin 2)) := by decide
example : ((fun (_ : Unit) (z y : Fin 2) => z = y) () (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ ((fun (_ : Unit) (z y : Fin 2) => z = y) () (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ ((fun (_ : Unit) (z y : Fin 2) => z = y) () (1 : Fin 2) (0 : Fin 2)) := by decide
example : ((fun (_ : Unit) (z y : Fin 2) => z = y) () (1 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (triangle (0 : Fin 3) (0 : Fin 3)) := by decide
example : (triangle (0 : Fin 3) (1 : Fin 3)) := by decide
example : (triangle (0 : Fin 3) (2 : Fin 3)) := by decide
example : (triangle (1 : Fin 3) (0 : Fin 3)) := by decide
example : ¬ (triangle (1 : Fin 3) (1 : Fin 3)) := by decide
example : (triangle (1 : Fin 3) (2 : Fin 3)) := by decide
example : (triangle (2 : Fin 3) (0 : Fin 3)) := by decide
example : (triangle (2 : Fin 3) (1 : Fin 3)) := by decide
example : ¬ (triangle (2 : Fin 3) (2 : Fin 3)) := by decide
example : (classLab () (0 : Fin 3) ()) := by decide
example : (classLab () (1 : Fin 3) ()) := by decide
example : (classLab () (2 : Fin 3) ()) := by decide
example : (injectiveObs () (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (injectiveObs () (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (injectiveObs () (1 : Fin 2) (0 : Fin 2)) := by decide
example : (injectiveObs () (1 : Fin 2) (1 : Fin 2)) := by decide

-- joint
example : (pairedTraces (0 : Fin 2) (0 : Fin 4)) := by decide
example : ¬ (pairedTraces (0 : Fin 2) (1 : Fin 4)) := by decide
example : ¬ (pairedTraces (0 : Fin 2) (2 : Fin 4)) := by decide
example : (pairedTraces (0 : Fin 2) (3 : Fin 4)) := by decide
example : ¬ (pairedTraces (1 : Fin 2) (0 : Fin 4)) := by decide
example : (pairedTraces (1 : Fin 2) (1 : Fin 4)) := by decide
example : (pairedTraces (1 : Fin 2) (2 : Fin 4)) := by decide
example : ¬ (pairedTraces (1 : Fin 2) (3 : Fin 4)) := by decide
example : ((marginal pairedTraces traceBit) (0 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ((marginal pairedTraces traceBit) (0 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : ((marginal pairedTraces traceBit) (0 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ((marginal pairedTraces traceBit) (0 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : ((marginal pairedTraces traceBit) (1 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ((marginal pairedTraces traceBit) (1 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : ((marginal pairedTraces traceBit) (1 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ((marginal pairedTraces traceBit) (1 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (secondStep (0 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (secondStep (0 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (secondStep (0 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : (secondStep (0 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (secondStep (1 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : (secondStep (1 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (secondStep (1 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (secondStep (1 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide

-- layers
example : (layerOrig none (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig none (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerOrig none (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig none (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerHas none (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerHas none (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerHas none (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerHas none (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs none (0 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs none (0 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs none (0 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs none (0 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs none (1 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs none (1 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs none (1 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs none (1 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab none () (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab none () (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab none () (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab none () (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerOrig (some .origin) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig (some .origin) (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (layerOrig (some .origin) (1 : Fin 2) (0 : Fin 2)) := by decide
example : (layerOrig (some .origin) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerHas (some .origin) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerHas (some .origin) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerHas (some .origin) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerHas (some .origin) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .origin) (0 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .origin) (0 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .origin) (0 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .origin) (0 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .origin) (1 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .origin) (1 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .origin) (1 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .origin) (1 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab (some .origin) () (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab (some .origin) () (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab (some .origin) () (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab (some .origin) () (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerOrig (some .property) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig (some .property) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerOrig (some .property) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig (some .property) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerHas (some .property) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerHas (some .property) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerHas (some .property) (1 : Fin 2) (0 : Fin 2)) := by decide
example : (layerHas (some .property) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .property) (0 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .property) (0 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .property) (0 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .property) (0 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .property) (1 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .property) (1 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .property) (1 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .property) (1 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab (some .property) () (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab (some .property) () (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab (some .property) () (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab (some .property) () (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerOrig (some .observation) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig (some .observation) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerOrig (some .observation) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig (some .observation) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerHas (some .observation) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerHas (some .observation) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerHas (some .observation) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerHas (some .observation) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .observation) (0 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .observation) (0 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .observation) (0 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .observation) (0 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .observation) (1 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .observation) (1 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (layerObs (some .observation) (1 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : (layerObs (some .observation) (1 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab (some .observation) () (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab (some .observation) () (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab (some .observation) () (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab (some .observation) () (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerOrig (some .classification) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig (some .classification) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerOrig (some .classification) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig (some .classification) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerHas (some .classification) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerHas (some .classification) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerHas (some .classification) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerHas (some .classification) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .classification) (0 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .classification) (0 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .classification) (0 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .classification) (0 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .classification) (1 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .classification) (1 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .classification) (1 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .classification) (1 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab (some .classification) () (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab (some .classification) () (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (layerLab (some .classification) () (1 : Fin 2) (0 : Fin 2)) := by decide
example : (layerLab (some .classification) () (1 : Fin 2) (1 : Fin 2)) := by decide
example : (faithfulHas (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (faithfulHas (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (faithfulHas (1 : Fin 2) (0 : Fin 2)) := by decide
example : (faithfulHas (1 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (faithfulObs (0 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : (faithfulObs (0 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (faithfulObs (0 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (faithfulObs (0 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (faithfulObs (1 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (faithfulObs (1 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (faithfulObs (1 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : (faithfulObs (1 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerOrig (some .origin) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig (some .origin) (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (layerOrig (some .origin) (1 : Fin 2) (0 : Fin 2)) := by decide
example : (layerOrig (some .origin) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedHas .origin (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedHas .origin (0 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedHas .origin (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedHas .origin (1 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedObs .origin (0 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedObs .origin (0 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedObs .origin (0 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedObs .origin (0 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedObs .origin (1 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedObs .origin (1 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedObs .origin (1 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedObs .origin (1 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab (some .origin) () (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab (some .origin) () (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab (some .origin) () (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab (some .origin) () (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerOrig (some .property) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig (some .property) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerOrig (some .property) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig (some .property) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedHas .property (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedHas .property (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (calibratedHas .property (1 : Fin 2) (0 : Fin 2)) := by decide
example : (calibratedHas .property (1 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (calibratedObs .property (0 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : (calibratedObs .property (0 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedObs .property (0 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedObs .property (0 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedObs .property (1 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedObs .property (1 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (calibratedObs .property (1 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : (calibratedObs .property (1 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab (some .property) () (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab (some .property) () (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab (some .property) () (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab (some .property) () (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerOrig (some .observation) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig (some .observation) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerOrig (some .observation) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig (some .observation) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedHas .observation (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedHas .observation (0 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedHas .observation (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedHas .observation (1 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedObs .observation (0 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedObs .observation (0 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedObs .observation (0 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedObs .observation (0 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedObs .observation (1 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedObs .observation (1 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (calibratedObs .observation (1 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : (calibratedObs .observation (1 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab (some .observation) () (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab (some .observation) () (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab (some .observation) () (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab (some .observation) () (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerOrig (some .classification) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig (some .classification) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerOrig (some .classification) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig (some .classification) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedHas .classification (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedHas .classification (0 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedHas .classification (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedHas .classification (1 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedObs .classification (0 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedObs .classification (0 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedObs .classification (0 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedObs .classification (0 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedObs .classification (1 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedObs .classification (1 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (calibratedObs .classification (1 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (calibratedObs .classification (1 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab (some .classification) () (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab (some .classification) () (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (layerLab (some .classification) () (1 : Fin 2) (0 : Fin 2)) := by decide
example : (layerLab (some .classification) () (1 : Fin 2) (1 : Fin 2)) := by decide

-- resolution
example : ¬ (pedigree (0 : Fin 5) (0 : Fin 5)) := by decide
example : ¬ (pedigree (0 : Fin 5) (1 : Fin 5)) := by decide
example : (pedigree (0 : Fin 5) (2 : Fin 5)) := by decide
example : ¬ (pedigree (0 : Fin 5) (3 : Fin 5)) := by decide
example : ¬ (pedigree (0 : Fin 5) (4 : Fin 5)) := by decide
example : ¬ (pedigree (1 : Fin 5) (0 : Fin 5)) := by decide
example : ¬ (pedigree (1 : Fin 5) (1 : Fin 5)) := by decide
example : ¬ (pedigree (1 : Fin 5) (2 : Fin 5)) := by decide
example : (pedigree (1 : Fin 5) (3 : Fin 5)) := by decide
example : ¬ (pedigree (1 : Fin 5) (4 : Fin 5)) := by decide
example : ¬ (pedigree (2 : Fin 5) (0 : Fin 5)) := by decide
example : ¬ (pedigree (2 : Fin 5) (1 : Fin 5)) := by decide
example : ¬ (pedigree (2 : Fin 5) (2 : Fin 5)) := by decide
example : ¬ (pedigree (2 : Fin 5) (3 : Fin 5)) := by decide
example : (pedigree (2 : Fin 5) (4 : Fin 5)) := by decide
example : ¬ (pedigree (3 : Fin 5) (0 : Fin 5)) := by decide
example : ¬ (pedigree (3 : Fin 5) (1 : Fin 5)) := by decide
example : ¬ (pedigree (3 : Fin 5) (2 : Fin 5)) := by decide
example : ¬ (pedigree (3 : Fin 5) (3 : Fin 5)) := by decide
example : (pedigree (3 : Fin 5) (4 : Fin 5)) := by decide
example : ¬ (pedigree (4 : Fin 5) (0 : Fin 5)) := by decide
example : ¬ (pedigree (4 : Fin 5) (1 : Fin 5)) := by decide
example : ¬ (pedigree (4 : Fin 5) (2 : Fin 5)) := by decide
example : ¬ (pedigree (4 : Fin 5) (3 : Fin 5)) := by decide
example : ¬ (pedigree (4 : Fin 5) (4 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (0 : Fin 5) (0 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (0 : Fin 5) (1 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (0 : Fin 5) (2 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (0 : Fin 5) (3 : Fin 5)) := by decide
example : ((TwoSteps pedigree) (0 : Fin 5) (4 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (1 : Fin 5) (0 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (1 : Fin 5) (1 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (1 : Fin 5) (2 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (1 : Fin 5) (3 : Fin 5)) := by decide
example : ((TwoSteps pedigree) (1 : Fin 5) (4 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (2 : Fin 5) (0 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (2 : Fin 5) (1 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (2 : Fin 5) (2 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (2 : Fin 5) (3 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (2 : Fin 5) (4 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (3 : Fin 5) (0 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (3 : Fin 5) (1 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (3 : Fin 5) (2 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (3 : Fin 5) (3 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (3 : Fin 5) (4 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (4 : Fin 5) (0 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (4 : Fin 5) (1 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (4 : Fin 5) (2 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (4 : Fin 5) (3 : Fin 5)) := by decide
example : ¬ ((TwoSteps pedigree) (4 : Fin 5) (4 : Fin 5)) := by decide
example : ((Coarsen (fun _ : Fin 5 => ()) pedigree) (0 : Fin 5) ()) := by decide
example : ((Coarsen (fun _ : Fin 5 => ()) pedigree) (1 : Fin 5) ()) := by decide
example : ((Coarsen (fun _ : Fin 5 => ()) pedigree) (2 : Fin 5) ()) := by decide
example : ((Coarsen (fun _ : Fin 5 => ()) pedigree) (3 : Fin 5) ()) := by decide
example : ¬ ((Coarsen (fun _ : Fin 5 => ()) pedigree) (4 : Fin 5) ()) := by decide

-- restriction
example : (layerOrig (some .observation) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig (some .observation) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerOrig (some .observation) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerOrig (some .observation) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerHas (some .observation) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerHas (some .observation) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerHas (some .observation) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerHas (some .observation) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .observation) (0 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .observation) (0 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .observation) (0 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .observation) (0 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerObs (some .observation) (1 : Fin 2) (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerObs (some .observation) (1 : Fin 2) (0 : Fin 2) (1 : Fin 2)) := by decide
example : ¬ (layerObs (some .observation) (1 : Fin 2) (1 : Fin 2) (0 : Fin 2)) := by decide
example : (layerObs (some .observation) (1 : Fin 2) (1 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab (some .observation) () (0 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab (some .observation) () (0 : Fin 2) (1 : Fin 2)) := by decide
example : (layerLab (some .observation) () (1 : Fin 2) (0 : Fin 2)) := by decide
example : ¬ (layerLab (some .observation) () (1 : Fin 2) (1 : Fin 2)) := by decide
example : (sampleObs () (0 : Fin 2) (0 : Fin 3)) := by decide
example : (sampleObs () (0 : Fin 2) (1 : Fin 3)) := by decide
example : ¬ (sampleObs () (0 : Fin 2) (2 : Fin 3)) := by decide
example : ¬ (sampleObs () (1 : Fin 2) (0 : Fin 3)) := by decide
example : (sampleObs () (1 : Fin 2) (1 : Fin 3)) := by decide
example : (sampleObs () (1 : Fin 2) (2 : Fin 3)) := by decide

-- separation
example : (sepSample (0 : Fin 3) (0 : Fin 3)) := by decide
example : ¬ (sepSample (0 : Fin 3) (1 : Fin 3)) := by decide
example : ¬ (sepSample (0 : Fin 3) (2 : Fin 3)) := by decide
example : ¬ (sepSample (1 : Fin 3) (0 : Fin 3)) := by decide
example : (sepSample (1 : Fin 3) (1 : Fin 3)) := by decide
example : ¬ (sepSample (1 : Fin 3) (2 : Fin 3)) := by decide
example : ¬ (sepSample (2 : Fin 3) (0 : Fin 3)) := by decide
example : ¬ (sepSample (2 : Fin 3) (1 : Fin 3)) := by decide
example : (sepSample (2 : Fin 3) (2 : Fin 3)) := by decide
example : ((fun i x (y : Fin 2) => sepRead i x = y) (0 : Fin 3) (0 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ ((fun i x (y : Fin 2) => sepRead i x = y) (0 : Fin 3) (0 : Fin 3) (1 : Fin 2)) := by decide
example : ((fun i x (y : Fin 2) => sepRead i x = y) (0 : Fin 3) (1 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ ((fun i x (y : Fin 2) => sepRead i x = y) (0 : Fin 3) (1 : Fin 3) (1 : Fin 2)) := by decide
example : ¬ ((fun i x (y : Fin 2) => sepRead i x = y) (0 : Fin 3) (2 : Fin 3) (0 : Fin 2)) := by decide
example : ((fun i x (y : Fin 2) => sepRead i x = y) (0 : Fin 3) (2 : Fin 3) (1 : Fin 2)) := by decide
example : ((fun i x (y : Fin 2) => sepRead i x = y) (1 : Fin 3) (0 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ ((fun i x (y : Fin 2) => sepRead i x = y) (1 : Fin 3) (0 : Fin 3) (1 : Fin 2)) := by decide
example : ¬ ((fun i x (y : Fin 2) => sepRead i x = y) (1 : Fin 3) (1 : Fin 3) (0 : Fin 2)) := by decide
example : ((fun i x (y : Fin 2) => sepRead i x = y) (1 : Fin 3) (1 : Fin 3) (1 : Fin 2)) := by decide
example : ((fun i x (y : Fin 2) => sepRead i x = y) (1 : Fin 3) (2 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ ((fun i x (y : Fin 2) => sepRead i x = y) (1 : Fin 3) (2 : Fin 3) (1 : Fin 2)) := by decide
example : ((fun i x (y : Fin 2) => sepRead i x = y) (2 : Fin 3) (0 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ ((fun i x (y : Fin 2) => sepRead i x = y) (2 : Fin 3) (0 : Fin 3) (1 : Fin 2)) := by decide
example : ((fun i x (y : Fin 2) => sepRead i x = y) (2 : Fin 3) (1 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ ((fun i x (y : Fin 2) => sepRead i x = y) (2 : Fin 3) (1 : Fin 3) (1 : Fin 2)) := by decide
example : ((fun i x (y : Fin 2) => sepRead i x = y) (2 : Fin 3) (2 : Fin 3) (0 : Fin 2)) := by decide
example : ¬ ((fun i x (y : Fin 2) => sepRead i x = y) (2 : Fin 3) (2 : Fin 3) (1 : Fin 2)) := by decide
example : ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (0 : Fin 8) (0 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (0 : Fin 8) (1 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (0 : Fin 8) (2 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (0 : Fin 8) (3 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (1 : Fin 8) (0 : Fin 4)) := by decide
example : ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (1 : Fin 8) (1 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (1 : Fin 8) (2 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (1 : Fin 8) (3 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (2 : Fin 8) (0 : Fin 4)) := by decide
example : ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (2 : Fin 8) (1 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (2 : Fin 8) (2 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (2 : Fin 8) (3 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (3 : Fin 8) (0 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (3 : Fin 8) (1 : Fin 4)) := by decide
example : ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (3 : Fin 8) (2 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (3 : Fin 8) (3 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (4 : Fin 8) (0 : Fin 4)) := by decide
example : ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (4 : Fin 8) (1 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (4 : Fin 8) (2 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (4 : Fin 8) (3 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (5 : Fin 8) (0 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (5 : Fin 8) (1 : Fin 4)) := by decide
example : ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (5 : Fin 8) (2 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (5 : Fin 8) (3 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (6 : Fin 8) (0 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (6 : Fin 8) (1 : Fin 4)) := by decide
example : ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (6 : Fin 8) (2 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (6 : Fin 8) (3 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (7 : Fin 8) (0 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (7 : Fin 8) (1 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (7 : Fin 8) (2 : Fin 4)) := by decide
example : ((fun root word (e : Fin 4) => errors root word = e.val) (0 : Fin 2) (7 : Fin 8) (3 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (0 : Fin 8) (0 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (0 : Fin 8) (1 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (0 : Fin 8) (2 : Fin 4)) := by decide
example : ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (0 : Fin 8) (3 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (1 : Fin 8) (0 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (1 : Fin 8) (1 : Fin 4)) := by decide
example : ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (1 : Fin 8) (2 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (1 : Fin 8) (3 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (2 : Fin 8) (0 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (2 : Fin 8) (1 : Fin 4)) := by decide
example : ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (2 : Fin 8) (2 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (2 : Fin 8) (3 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (3 : Fin 8) (0 : Fin 4)) := by decide
example : ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (3 : Fin 8) (1 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (3 : Fin 8) (2 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (3 : Fin 8) (3 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (4 : Fin 8) (0 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (4 : Fin 8) (1 : Fin 4)) := by decide
example : ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (4 : Fin 8) (2 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (4 : Fin 8) (3 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (5 : Fin 8) (0 : Fin 4)) := by decide
example : ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (5 : Fin 8) (1 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (5 : Fin 8) (2 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (5 : Fin 8) (3 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (6 : Fin 8) (0 : Fin 4)) := by decide
example : ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (6 : Fin 8) (1 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (6 : Fin 8) (2 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (6 : Fin 8) (3 : Fin 4)) := by decide
example : ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (7 : Fin 8) (0 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (7 : Fin 8) (1 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (7 : Fin 8) (2 : Fin 4)) := by decide
example : ¬ ((fun root word (e : Fin 4) => errors root word = e.val) (1 : Fin 2) (7 : Fin 8) (3 : Fin 4)) := by decide
example : ((fun word (b : Fin 2) => majority word = b) (0 : Fin 8) (0 : Fin 2)) := by decide
example : ¬ ((fun word (b : Fin 2) => majority word = b) (0 : Fin 8) (1 : Fin 2)) := by decide
example : ((fun word (b : Fin 2) => majority word = b) (1 : Fin 8) (0 : Fin 2)) := by decide
example : ¬ ((fun word (b : Fin 2) => majority word = b) (1 : Fin 8) (1 : Fin 2)) := by decide
example : ((fun word (b : Fin 2) => majority word = b) (2 : Fin 8) (0 : Fin 2)) := by decide
example : ¬ ((fun word (b : Fin 2) => majority word = b) (2 : Fin 8) (1 : Fin 2)) := by decide
example : ¬ ((fun word (b : Fin 2) => majority word = b) (3 : Fin 8) (0 : Fin 2)) := by decide
example : ((fun word (b : Fin 2) => majority word = b) (3 : Fin 8) (1 : Fin 2)) := by decide
example : ((fun word (b : Fin 2) => majority word = b) (4 : Fin 8) (0 : Fin 2)) := by decide
example : ¬ ((fun word (b : Fin 2) => majority word = b) (4 : Fin 8) (1 : Fin 2)) := by decide
example : ¬ ((fun word (b : Fin 2) => majority word = b) (5 : Fin 8) (0 : Fin 2)) := by decide
example : ((fun word (b : Fin 2) => majority word = b) (5 : Fin 8) (1 : Fin 2)) := by decide
example : ¬ ((fun word (b : Fin 2) => majority word = b) (6 : Fin 8) (0 : Fin 2)) := by decide
example : ((fun word (b : Fin 2) => majority word = b) (6 : Fin 8) (1 : Fin 2)) := by decide
example : ¬ ((fun word (b : Fin 2) => majority word = b) (7 : Fin 8) (0 : Fin 2)) := by decide
example : ((fun word (b : Fin 2) => majority word = b) (7 : Fin 8) (1 : Fin 2)) := by decide
