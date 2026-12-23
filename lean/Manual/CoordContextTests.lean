import Manual.CoordContext
import Manual.Chapter5Tests

namespace Bank.CoordTests
open Bank.Coord Bank.Tests Bank.ChapterThree Bank.ChapterFive Bank.ChapterTwo

example : nominalChoice cats .equallyPlausible := by decide
example : !nominalChoice catOrDog .equallyPlausible := by decide
example : nominalChoice ex59 .sharedDeterminer := by decide
example : sharedDependent ex64a (.internalPP .Comp) := by decide
example : !sharedDependent ex64a (.internalPP .Mod) := by decide
example : sharedDependent ex64b (.delayedPP .Comp) := by decide
example : !sharedDependent ex64b (.delayedPP .Mod) := by decide
example : sharedDependent ex65 .externalRelative := by decide
example : nested ex69 && !nested cats := by decide
example : expansion marked72 [1] true && !expansion marked72 [1] false := by decide
example : expansion marked72 [2,1] false && !expansion marked72 [2,1] true := by decide
example : remnantGroup ex74 && remnantGroup ex75 && remnantGroup ex77 := by decide
example : remnantGroup (c76 .PP) && !remnantGroup (c76 .NP) := by decide
example : !remnantGroup ex73 := by decide
example : remnantGroup (coord [cl "Kim" (tri .VP "is an engineer"),
  remnant "Pat" .PredComp .NP "a barrister"]) := by decide
example : delayedRoles ex78 [.Obj,.Obj] && !delayedRoles ex78 [.Obj,.Comp] := by decide
example : delayedRoles ex79 [.Comp,.Comp] && !delayedRoles ex79 [.Comp] := by decide
example : endAttachment v80 [1] && !endAttachment v80 [0] := by decide
example : !endAttachment ex78 [] := by decide
example : issues ex85 = [] := by decide
example : !(issues c85).isEmpty := by decide
example : (issues ex86).isEmpty && !asyndetic ex86 := by decide
example : range travel .sourceGoalVP && !range travel .sourceGoalPP := by decide
def markerGap := pairC (wrap (gap "z") (n "tea")) "or" (n "coffee")
example : gappedMarker markerGap (indexed "z" .DP "either") := by decide
example : !gappedMarker markerGap (indexed "x" .DP "either") := by decide
example : !(issues (coord [etc,n "pencils",etc])).isEmpty := by decide
example : issues ex82 = [] := by decide
example : issues printed5 = [] := by decide
example : range (range87 "–") .dash && !range (range87 "–") .hyphen := by decide
example : range (range87 "/") .slash && range (range87 "to") .to := by decide
example : range (coord [nominal "Earth",nominal "Moon"]) .space := by decide
example : range (leaf .N "Austria-Hungary") (.compound "Austria-Hungary") := by decide
example : range route .sourceGoalPP && !range route .sourceGoalVP := by decide

end Bank.CoordTests
