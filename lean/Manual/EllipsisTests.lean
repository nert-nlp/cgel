import Manual.FileAudit
import Manual.Chapter6Tests

/-! §6.1. Constructed controls for the prose examples, including
mutations at the host and independent gaps elsewhere. -/
namespace Bank.EllipsisTests
open Manual Graph ChapterThree Tests

def accepts (t : Tree) (k : Reading) (p : Path := []) :=
  (Dependency.site t p).any (fun x => holds x k)

#guard accepts (aux "can" []) .strandedAux
#guard !accepts (aux "can" [edge .Comp (gap "x")]) .strandedAux
def toVP := branch .VP [head (branch .VP [edge .MarkerHead (leaf .Sdr "to")])]
#guard accepts (branch .Clause [head toVP]) .strandedTo [0,0,0]
#guard !accepts toVP .strandedTo [0,0]
#guard accepts (nominal "book") (.omitted .postmodifier [.Mod])
#guard !accepts (branch .Nom [head (leaf .N "book"),edge .Mod (gap "x")]) (.omitted .postmodifier [.Mod])
#guard !accepts (nominal "book") (.omitted .postmodifier [])
#guard accepts (np "Kim’s") (.omitted .answer [.Head])
#guard !accepts (branch .NP [head (gap "x"),edge .Det (ChapterTwo.dp "Kim’s")]) (.omitted .answer [.Head])
#guard accepts (vp "let’s") (.omitted .lets [.Comp])
#guard accepts (base .V "Let" [edge .Obj (np "'s")]) (.omitted .lets [.Comp])
#guard !accepts (vp "promise") (.omitted .lets [.Comp])
#guard !accepts (base .V "let’s" [edge .Comp (gap "x")]) (.omitted .lets [.Comp])
def howMany := branch .DP [edge .Mod (ChapterSix.adverb "how"),head (leaf .D "many")]
#guard accepts howMany (.omitted .reducedQuestion [.Head])
#guard !accepts (tri .DP "how many") (.omitted .reducedQuestion [.Head])
def shelf := branch .PP [head (leaf .P "on"),edge .Obj (np "shelf")]
def pair := ChapterFive.pairC shelf "and" shelf
#guard accepts pair (.omitted .subclausal [.Head]) [1,1]
#guard !accepts shelf (.omitted .subclausal [.Head])
#guard !accepts (coord [cl "A" (vp "went"),cl "B" (vp "came")]) (.omitted .subclausal [.Head]) [1]
#guard accepts (vp "promised") (.omitted .complement [.Comp])
#guard accepts (branch .AdjP [head (leaf .Adj "sure")]) (.omitted .complement [.Comp])
#guard !accepts (aux "can" []) (.omitted .complement [.Comp])
#guard !accepts (aux "can" [edge .Comp (branch .Clause [head (vp "go")])]) (.omitted .complement [.Obj])
#guard accepts (base .V "give" [edge .Obj (gap "x")]) (.omitted .complement [.Comp])
#guard !accepts (base .V "give" [edge .Obj (gap "x")]) (.omitted .complement [.Obj])
#guard accepts ChapterSix.feeling .subjectEllipsis
#guard accepts (aux "Doesn’t" [edge .Comp (branch .Clause [head (vp "matter")])]) .subjectEllipsis
#guard accepts (branch .VP [edge .Mod (ChapterSix.adverb "Never"),head (vp "seen")]) .subjectEllipsis
#guard !accepts (cl "I" (vp "go")) .subjectEllipsis [1]
#guard !accepts (branch .Clause [head ChapterSix.feeling]) .subjectEllipsis
def bare := np "Trouble"
def fused := branch .NP [head (branch .Nom [edge .DetHead (ChapterTwo.dp "this")])]
def layered (n : Tree) := branch .NP [edge .Mod (ChapterSix.adverb "even"),head n]
def det : Reading := .omitted .determiner [.Det]
#guard accepts bare det && accepts (layered bare) det
#guard Misc.absent fused .Det && !accepts fused det && !accepts (layered fused) det
#guard accepts (branch .NP [head (branch .Nom [head (leaf .N "trouble"),edge .Mod
  (branch .PP [head (leaf .P "with"),edge .Obj fused])])]) det
#guard accepts (ChapterSix.adverb "Why") (.reply .openQuestion .AdvP)
#guard accepts (np "yesterday") (.reply .declarative .NP)
#guard !accepts (np "yesterday") (.reply .declarative .AdvP)
def wonder := base .V "wonder" [edge .Comp (ChapterSix.adverb "how")]
#guard accepts wonder (.subordinate [1] .AdvP)
#guard !accepts wonder (.subordinate [0] .AdvP)
#guard !accepts wonder (.reply .openQuestion .AdvP) [1]
#guard !accepts (base .V "wonder" [edge .Comp (branch .Clause [head (vp "go")])]) (.subordinate [1] .Clause)
end Bank.EllipsisTests
