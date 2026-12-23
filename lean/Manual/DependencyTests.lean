import Manual.FileAudit
import Manual.Chapter4Tests

namespace Bank.DependencyTests
open Bank.Tests Bank.ChapterThree Bank.ChapterFour Bank.Dependency Bank.Construction Bank.Gaps

def fake := branch .ClauseRel [head (branch .VP [head (leaf .V "know"),edge .Comp ex51])]
#guard (links fake).isEmpty && missingRelatives fake == [[]]
#guard missingRelatives (branch .ClauseRel [sub "I",head (tri .VP "know")]) == [[]]
#guard [n39,n48,n49,n50,ex23,ex24,ex25,ex26,ex34,ex53,ex54].all (fun t => (missingRelatives t).isEmpty)
#guard movement ex42 .pre .Comp [1,1,1]
#guard movement ex43 .post .Comp [0,1,0,1]
#guard movement ex40 .pre .Comp [1,1,1,1,1]
#guard verifies ex40 [0,1,1,1] ⟨[0,0],[0,1],.PredComp,.preposed⟩
#guard !movement ex40 .pre .Comp [0,1,1,1]
#guard movement ex31 .pre .Mod [1,1,1,1,0,1]
#guard [ex44,ex47].all (fun t => doubleInversion t .Comp [1,0,1,1] [1,0,0])
#guard !doubleInversion swapped .Comp [1,0,1,1] [1,0,0]
#guard verifies n39 [1,1,1,1] ⟨[1,0],[1,1],.Obj,.whRelative⟩
#guard verifies n49 [1,1,1] ⟨[0],[1],.Obj,.antecedent⟩
#guard question ex51 [0] .Obj (some [1,1,1,1,0,1])
#guard verifies ex51 [1,1,1,0] ⟨[1,0],[1,1],.Head,.auxiliary⟩
#guard question (cl "Who" (tri .VP "did that")) [0] .Subj none
#guard !question ex51 [1,1,0] .Subj none
#guard question (cl "You" (base .V "did" [edge .Obj (tri .NP "what")])) [1,1] .Obj none
#guard !question (cl "You" (base .V "did" [])) [1,0] .Head none
#guard hollowAt ex52 [0] [1,1,1] [1,1,1,0,1,1] .Obj
#guard hollowAt ex53 [1,0] [1,1] [1,1,0,1,1] .Obj
#guard hollowAt ex54 [1,0] [1,1,1] [1,1,1,0,1,1] .Obj
#guard [n49,n50,ex54].all (fun t => (advice t).isEmpty)
#guard !(advice (relNom person (branch .PP [head (leaf .P "for"),edge .Obj (gap "x")]))).isEmpty
#guard noCoreferenceIndex n49 [0] [1,0]
#guard !noCoreferenceIndex (relNom person person) [0] [1]
#guard absence ex57 .infinitivalSubject && absence opening .participialSubject
#guard !absence (base .V "know" [edge .Obj (gap "x")]) (.comparative .Obj)

open Manual
#guard comparatives {id := "test", assignments := [
  ⟨[],.ordinary,[]⟩,⟨[1],.applies (.absence (.comparative .Mod)) [],[]⟩]} == [([1],Fn.Mod)]
end Bank.DependencyTests
