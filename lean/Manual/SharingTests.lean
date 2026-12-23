import Manual.Chapter3Tests
import Manual.FileAudit

namespace Bank.SharingTests
open ChapterThree Tests Graph Sharing
def det (d : Tree) (es : List Edge := []) := branch .Nom (edge .DetHead d :: es)
def host (t : Tree) := branch .NP [head t]
def present := edge .Mod (tri .AdjP "present")
def ex18 := host (det (ChapterTwo.dp "this"))
def ex19 := host (det (tri .DP "hardly anyone") [present])
def ex20 := host (branch .Nom [head (det (ChapterTwo.dp "everyone") [present]),
  edge .Mod (tri .ClauseRel "that I knew")])
def ex21 := host (det (ChapterTwo.dp "some") [edge .Comp
  (branch .PP [head (leaf .P "of"),edge .Obj (tri .NP "those")])])
def rich := branch .Nom [edge .ModHead (branch .AdjP [head (leaf .Adj "rich")])]
def layer (t : Tree) := branch .Nom [head t]
def ex22 := branch .Clause [edge .Subj (branch .NP [edge .Det (ChapterTwo.dp "the"),
  head (layer rich)]),head (tri .VP "get richer")]
def ex86 := coord [np "books",np "pencils",etc]
def stranded := branch .Clause [head (branch .VP [head (branch .VP
  [edge .MarkerHead (leaf .Sdr "to")])])]
#guard [ex18,ex19,ex21].all (fun t => infer t == some [⟨[],.simple .Det,[0,0]⟩])
#guard infer ex20 == some [⟨[],.simple .Det,[0,0,0]⟩]
#guard infer ex22 == some [⟨[0,1],.simple .Mod,[0,1,0,0]⟩]
#guard infer ex23 == some [⟨[0],.simple .Head,[0,0,0]⟩]
#guard [ex24,ex25,ex26].all (fun t => infer t == some [⟨[],.simple .Head,[0,0]⟩])
#guard infer ex86 == some [⟨[2],.simple .Marker,[2,0,0]⟩]
#guard infer stranded == some [⟨[0],.simple .Marker,[0,0,0]⟩]
#guard [ex18,ex19,ex20,ex21,ex22,ex23,ex24,ex25,ex26,ex86,stranded].all noViolation

def occupied (t : Tree) := branch .Nom [head t,present]
def mixed := layer (occupied rich)
def upper : Arc := ⟨[],.simple .Mod,[0,0,0]⟩
def lower : Arc := ⟨[0],.simple .Mod,[0,0,0]⟩
#guard (automatic mixed).isNone && resolves mixed [lower] && resolves mixed [upper]
#guard infer mixed == some [upper] && !valid mixed [lower]
#guard issues mixed [lower] == [[],[0]]
#guard infer (occupied (layer rich)) == some [lower]
#guard !valid (layer (layer rich)) [upper] && !valid (layer (layer rich)) [lower]
#guard !valid (occupied (occupied rich)) [lower]
#guard (infer (branch .NP [edge .Det (ChapterTwo.dp "the"),head (det (ChapterTwo.dp "this"))])).isNone
#guard infer (branch .Nom [edge .Supplement (np "Jill"),head rich]) ==
  some [⟨[],.simple .Mod,[1,0]⟩]
#guard !valid mixed [upper,upper] && !valid mixed [] && !valid mixed [{upper with fn := .simple .Head}]
#guard !valid mixed [{upper with child := [0]}]
#guard !valid mixed [{upper with parent := [0,0]}]
-- Two independent choices made jointly, both paths relative to the root.
def both := coord [mixed,occupied (layer rich)]
#guard solutions both == [[⟨[0],.simple .Mod,[0,0,0,0]⟩,⟨[1,0],.simple .Mod,[1,0,0,0]⟩]]
#guard solutions (np "Kim") == [[]] && infer (np "Kim") == some []
#guard only [[upper],[lower]] == none && only [[upper],[upper]] == some [upper]
end Bank.SharingTests
