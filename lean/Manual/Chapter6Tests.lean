import Manual.Misc
import Manual.Chapter5Tests

/-! CGELBank v1.2 pp. 69–73. The manual gives prose rather than
complete trees for most of this chapter. The small trees below are
local encodings and mutations, not transcriptions of corpus records. -/
namespace Bank.ChapterSix
open Misc Tests ChapterThree

-- §§6.1.1–7: do not encode ellipsis by inserting GAP.
example : strandedAux (aux "can" []) := by decide
example : strandedAux (aux "can" [edge .Comp (gap "x")]) = false := by decide
example : strandedAux (vp "go") = false := by decide
example : strandedTo (edge .MarkerHead (leaf .Sdr "to")) := by decide
example : strandedTo (edge .Marker (leaf .Sdr "to")) = false := by decide
example : strandedTo (head (leaf .Vaux "to")) = false := by decide
example : omitted (nominal "book") [.Mod] := by decide
example : omitted (branch .Nom [head (leaf .N "book"),edge .Mod (gap "x")]) [.Mod] = false := by decide
example : omitted (tri .NP "Kim’s") [.Head] = false := by decide -- hidden interior
example : omitted (vp "go") [.Comp] := by decide
example : omitted (vp "promised") [.Comp] := by decide
example : omitted (base .V "" [edge .Obj (gap "x")]) [.Comp] := by decide
example : omitted (vp "") [] = false := by decide
-- §§6.1.8–12: fragment category is a positive constraint.
def feeling := base .V "Feeling" [edge .PredComp (tri .AdjP "any better")]
example : subjectEllipsis feeling := by decide
example : subjectEllipsis (branch .Clause [head feeling]) = false := by decide
example : omitted (np "Trouble") [.Det] := by decide
example : omitted (branch .NP [edge .Det (gap "x"),head (nominal "Trouble")]) [.Det] = false := by decide
def adverb (s : String) := branch .AdvP [head (leaf .Adv s)]
example : remnant .AdvP (adverb "Why") := by decide
example : reducedComplement (base .V "wonder" [edge .Comp (adverb "how")]) .AdvP := by decide
example : reducedComplement (base .V "wonder" [edge .Comp (tri .Clause "how")]) .AdvP = false := by decide
example : remnant .NP (np "yesterday") := by decide
example : remnant .Clause (tri .Clause "") = false := by decide

-- (89–92), preserving absent :t and explicit empty :correct.
def w89 : Token := {text := some "out",correct := some "our",lemma := some "we"}
def w90 : Token := {text := none,correct := some "he"}
def w91 : Token := {text := some "the",correct := some ""}
def w92 : Token := {text := some "microwaved",lemma := some "microwave",xpos := some "VBN",
                    before := ["("],after := ["?",")",","]}
example : agrees w89 (.spelling "our" "we") := by decide
example : agrees {w89 with lemma := none} (.spelling "our" "we") = false := by decide
example : agrees w90 (.omission "he" "he") := by decide
example : agrees w91 .extra := by decide
example : edit {text := none,correct := some ""} = .invalid := by decide
example : agrees {text := some "works",correct := some "working",lemma := some "work"}
    (.spelling "working" "work") := by decide
example : agrees w89 .dialect = false := by decide
example : agrees {text := some "said"} .syntaxOnly := by decide
example : agrees {text := some "said",correct := some "told"} .syntaxOnly = false := by decide
example : original [w89,w90,w91] = ["out","the"] := by decide
example : emended [w89,w90,w91] = ["our","he"] := by decide
example : original [w92] = ["(","microwaved","?",")",","] := by decide
example : original [{w92 with after := [")","?",","]}] ≠ original [w92] := by decide
example : punctuation (.word .V w92 {}) = some true := by decide
example : punctuation (tri .VP "microwaved") = none := by decide

-- (93) tests the visible boundaries independently of supplement status.
def tok (s : String) : Token := {text := some s}
def official := {tok "official" with after := [","]}
def anonymity := {tok "anonymity" with after := [","]}
example : supplementCues [official] [tok "who",anonymity] [tok "said"] = (true,true) := by decide
example : boundaries [official,tok "who"] := by decide
example : boundaries [tok "official",{tok "who" with before := [","]}] = false := by decide
example : boundaries [tok "Policy",{tok "the" with before := ["("]}] := by decide
example : boundaries [{tok "Policy" with after := ["("]},tok "the"] = false := by decide
example : boundaries [{tok "time" with after := [";"]},{tok "however" with after := [","]},tok "it’s"] := by decide
example : boundaries [{tok "the" with before := ["“"]}] := by decide
example : boundaries [tok "the",{tok "Bureau" with before := ["“"]}] = false := by decide
example : terminalCue [tok "yesterday"] = false := by decide
example : terminalCue [{tok "yesterday" with after := [".","”"]}] := by decide
def separated (a b : Token) := branch .VP [head (.word .V a {}),edge .Obj (gap "x"),
  edge .Comp (.word .D b {})]
example : punctuation (separated official (tok "who")) = some true := by decide
example : punctuation (separated (tok "official") {tok "who" with before := [","]}) =
    some false := by decide

-- §6.3.3 reuses the range checks. The currency example supplies
-- ordering and grouping, not a complete parse. Emoji identity is input.
example : Coord.rangeMarker (ChapterFive.range87 "–") := by decide
def quantity := branch .PP [head (leaf .P "over"),edge .Comp (ChapterTwo.dp "300")]
def dollars (d : Tree) := branch .NP [edge .Det d,head (nominal "$")]
example : currencyOrder (dollars (ChapterTwo.dp "300")) ["300"] "$" = some true := by decide
example : currencyOrder (dollars quantity) ["over","300"] "$" = some true := by decide
example : currencyOrder (branch .NP [head (nominal "$"),edge .Det quantity]) ["over","300"] "$" =
    some false := by decide
example : currencyOrder (tri .NP "$300") ["300"] "$" = none := by decide
def symbol := branch .IntP [head (leaf .Int "🙂")]
example : emoji (edge .Supplement symbol) "🙂" := by decide
example : emoji (edge .Mod symbol) "🙂" = false := by decide
example : emoji (edge .Supplement (leaf .Int "🙂")) "🙂" = false := by decide

#print axioms Bank.Misc.stranded_no_complement
#print axioms Bank.Misc.explicit_lemma
#print axioms Bank.Misc.gap_transparent
end Bank.ChapterSix

namespace Bank.ChapterSix
open Misc Tests ChapterThree
def inserted := branch .NP [head (branch .Nom [head (.word .Npro w90 {})])]
def repaired := branch .Clause [edge .Subj inserted,head (tri .VP "looks forward to seeing his teacher")]
example : omitted repaired [.Subj] && !absent repaired .Subj := by decide
example : absent (np "Trouble") .Det := by decide
example : absent (vp "promised") .Comp := by decide
example : absent (nominal "book") .Mod := by decide
example : absent (branch .Nom [edge .Mod (gap "x"),head (leaf .N "book")]) .Mod = false := by decide
example : currencyNP (dollars quantity) ["over","300"] "$" = some true := by decide
def ungrouped := branch .NP [edge .Mod (leaf .P "over"),head (dollars (ChapterTwo.dp "300"))]
example : currencyOrder ungrouped ["over","300"] "$" = some true := by decide
example : currencyNP ungrouped ["over","300"] "$" = some false := by decide
#print axioms Bank.Misc.absent_no_gap
end Bank.ChapterSix
