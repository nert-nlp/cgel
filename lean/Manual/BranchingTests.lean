import Manual.Chapter5Tests
import Manual.LexicalTests

namespace Bank.BranchingTests
open Tests ChapterThree ChapterFive Branching
#guard [children,simple,apples,giveVP,fromPP,supplement,ex23,ex24,ex25,ex26,ex27,
  v28,v29,ex30,ex31,v32,v33,ex34,ex35,v36,v37,ex38,ex61,c73,ex77,ex78,ex79,v80,
  Attachment.mayNotGo,Attachment.later "x"].all (fun t => (issues t).isEmpty)

def badPP := branch .PP [head (leaf .P "from"),edge .Comp (np "Boston"),
  edge .Obj (tri .PP "to Providence")]
#guard noViolation badPP && issues badPP == [[]]
#guard !valid (branch .PP [edge .Obj (np "Boston"),head (leaf .P "from"),
  edge .Comp (tri .PP "to Providence")])
#guard valid (branch .PP [head (leaf .P "from"),edge .Supplement (np "Jill"),
  edge .Obj (np "Boston"),edge .Comp (tri .PP "to Providence")])
#guard !valid (branch .VP [head giveVP,edge .Obj (np "Kim")])
#guard valid (branch .VP [head giveVP,edge .ExtraposedObj (tri .Clause "that ...")])
#guard !valid (branch .VP [head (leaf .V "find"),edge .ExtraposedObj (tri .Clause "that ...")])
#guard !valid (branch .Nom [head (leaf .N "idea"),edge .ExtraposedObj (tri .Clause "that ...")])
#guard !valid (branch .VP [head (leaf .V "find"),edge .Prenucleus (np "Kim")])

def twoMods (p : Phrase) := branch .VP [head (branch p [
  head (branch .VP [head Attachment.earlier,edge .Mod Attachment.fast]),
  edge .Mod (tri .PP "in public")]),edge .Postnucleus (indexed "x" .NP "the apples")]
#guard postposed (twoMods .VP) .Obj && (issues (twoMods .VP)).isEmpty
#guard !postposed (twoMods .Nom) .Obj
#guard !postposed (twoMods .VP) .PredComp
#guard !postposed (Attachment.later "y") .Obj
#guard !postposed Attachment.mayNotGo .Comp

open Manual Attachment
def comparison : Comparison := [([0],.scope),([0,1],.scope),([0,1,0],.scope)]
#guard !placementEvidence high .ordinary
#guard placementEvidence high (.applies (.lowModifier comparison))
#guard !placementEvidence high (.applies (.lowIndirect comparison))
#guard !placementEvidence high (.applies (.lowModifier (comparison.take 2)))
#guard !placementEvidence high (.applies (.lowModifier (comparison.set 2 ([0,1,0],.eligible))))
#guard !placementEvidence result .ordinary
#guard placementEvidence result (.applies (.lowIndirect [([0],.unlicensed),([0,0],.category)]))
#guard placementEvidence (branch .VP [head (leaf .V "run"),edge .Mod fast]) .ordinary
-- (19) the fused daughter serves as Head at the Nom layer.
def present := branch .Nom [edge .DetHead (ChapterTwo.dp "anyone"),edge .Mod (tri .AdjP "present")]
#guard !placementEvidence present .ordinary
#guard placementEvidence present (.applies (.lowModifier [([0],.category)]))
-- §3.1.4(2) literally catches (13). Keep the conflicting reading visible.
#guard (pending apples []).contains .layerReading && (issues apples).isEmpty
#guard !(pending (coord [apples,apples]) [0]).contains .layerReading
end Bank.BranchingTests
