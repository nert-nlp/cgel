import Manual.Chapter3Tests
import Manual.FileAudit

namespace Bank.PackagingTests
open ChapterThree Tests Packaging Construction
def teacher := tri .NP "a great teacher"
def object := edge .Obj (tri .NP "him")
def np28 := base .V "consider" [object,edge .PredComp teacher]
def np29 := base .V "regard" [object,edge .Comp
  (branch .PP [head (leaf .P "as"),edge .PredComp teacher])]
#guard [v28,np28].all (fun v => predicationAt v .direct [2])
#guard [v29,np29].all (fun v => predicationAt v .withAs [2,1])
#guard !predicationAt v28 .direct [1] && !predicationAt v29 .direct [2,1]
#guard !predicationAt (base .V "regard" [object,edge .Comp (asPP "like")]) .withAs [2,1]
def embedded (f : Fn) := base .V "consider" [object,edge f (branch .Clause [
  head (branch .VP [edge .Marker (leaf .Sdr "to"),
    head (aux "be" [edge .PredComp (tri .AdjP "handsome")])])])]
#guard predicationAt (embedded .Comp) .catenative [2,0,1,1]
#guard !predicationAt (embedded .PredComp) .catenative [2,0,1,1]
#guard !predicationAt (embedded .Comp) .direct [2,0,1,1]
#guard !predicationAt (embedded .Comp) .direct [2]
def unrelated := base .V "consider" [object,edge .Comp (branch .Clause [
  head (base .V "say" [edge .Comp (cl "he" v28)])])]
#guard !predicationAt unrelated .catenative [2,0,1,1,2]

#guard Dependency.movement ex30 .post .Obj [0,1,1]
#guard !Dependency.movement ex30 .post .Comp [0,1,1]
#guard Dependency.movement ex31 .pre .Mod [1,1,1,1,0,1]
#guard existentialAt v32 [1] [[2]] && !existentialAt v32 [2] [[1]]
#guard !existentialAt v32 [1] [] && !existentialAt v32 [1] [[0],[2]]
#guard !existentialAt (aux "is" [edge .DisplacedSubj teacher,edge .DisplacedSubj teacher]) [1] []
#guard extraposedAt v33 [1] && !extraposedAt v33 [0,1]

#guard cleftAt ex34 [0,1,1] [1] (.relative [1,1,0] .Subj)
#guard !cleftAt ex34 [0,0] [1] (.relative [1,1,0] .Subj)
#guard !cleftAt ex34 [0,1,1] [1] (.relative [1,1,0] .Obj)
#guard !cleftReading (post nucleus34 (rel34 {idx := some "y"})) true
#guard !cleftReading inner35 false -- a triangle conceals the verb
def overt35 (tag : String) (obj : Tree) := post (cl "it" (branch .VP [
  head (gap "x"),edge .PredComp (np "bee")])) (branch .Clause [head (branch .VP [
    head (.word .V {text := some "making",lemma := some "make",xpos := some tag} {}),
    edge .Obj obj])])
#guard cleftAt (overt35 "VBG" (np "noise")) [0,1,1] [1] (.nonfinite [1,0,0])
#guard !cleftReading (overt35 "VBD" (np "noise")) false
#guard !cleftReading (overt35 "VBG" (gap "z")) false
#guard !cleftAt (overt35 "VBG" (np "noise")) [0,1,1] [1] (.nonfinite [0,1,0])

#guard passiveAt v36 [[1]] [] && passiveAt v37 [[2]] [[1]]
#guard !passive v37 1 true && !passiveSlot v37 1 true
#guard !passiveAt v37 [[1]] [[1]] && !passiveAt v37 [[2]] []
#guard !passiveAt v37 [[2],[0]] [[1]] && !passiveAt v37 [[2],[2]] [[1]]
def walked (p : Phrase) := base .V "walked" [edge .Comp (branch p [head (leaf .P "around")])]
#guard passiveAt (walked .PPstrand) [] [[1]] && passiveAt (walked .PP) [] []
#guard !passiveAt (walked .PP) [] [[1]] && !passiveAt (walked .PPstrand) [] []
#guard !passiveAt (branch .VP [head (.word .V {text := some "walked",xpos := some "VBD"} {})]) [] []
#guard dislocationAt ex38 [0] && !dislocationAt ex38 [1]
#guard !dislocationAt (branch .Clause [edge .Supplement (gap "x"),head v32]) [0]
#guard dislocationAt (branch .Clause [sub "I",head v32,edge .Supplement teacher]) [2]
end Bank.PackagingTests
