import TrackA

#print axioms propext
#print axioms funext
#print axioms Nat.decidableForallFin
#print axioms Nat.decidableExistsFin
#print axioms Fin.cases
#print axioms Fin.instOfNat
#print axioms Nat.mod_add_div
#print axioms List.filter_congr
#print axioms List.apply_get_minOn?_le_of_mem

open TrackA

#print axioms interface_fiber
#print axioms pigeonhole
#print axioms cycle_no_two_colors
#print axioms minimum_tests_optimal
#print axioms majority_recovers

namespace TrackADependencyProbe

theorem natural_subtraction (a b : Nat) (h : a < b + 1) (p : 0 < a) : a - 1 < b := by omega

end TrackADependencyProbe

#print axioms TrackADependencyProbe.natural_subtraction
#print axioms TrackA.decExistsFin
#print axioms Fin.succ_inj
#print axioms Fin.ext
#print axioms Decidable.byCases
