import Manual.Gaps
import Manual.Chapter3Tests

/-! CGELBank v1.2, pp. 36–49. Captions and printed labels retained,
including the unexpected categories in (42–43), (45) and (48).
Negative controls modify annotations, not grammatical judgments. -/
namespace Bank.ChapterFour
open Bank.Tests Bank.ChapterThree Bank.Construction Bank.Gaps

def ix (s : String) : Info := {idx := some s}
def npWith (d : String) (n : Tree) := branch .NP [edge .Det (tri .DP d),head n]
def relNom (a b : Tree) := branch .Nom [head a,edge .Mod b]
def relPron (a b : Tree) := branch .ClauseRel [edge .Prenucleus a,head b]
def who := indexed "x" .NP "who"
def n39 := relNom (nominal "person")
  (relPron who (branch .ClauseRel [sub "I",head (base .V "met" [edge .Obj (gap "x")])]))
def ex39 := npWith "the" n39
def front40 := Tree.node (ph .Clause) [edge .Prenucleus (indexed "y" .NP "whose woods"),
  head (cl "these" (aux "are" [edge .PredComp (gap "y")]))] (ix "x")
def ex40 := pre front40 (cl "I" (base .V "think"
  [edge .Comp (cl "I" (base .V "know" [edge .Comp (gap "x")]))]))
example : moved ex40 .pre .Comp && moved front40 .pre .PredComp := by decide
example : (links front40).isEmpty = false := by decide
example : (advice doubleGap).length = 2 := by decide
example : !(audit doubleGap).violations := by decide
example : adviceFor [edge .Supplement (np ""),head (gap "x")] (head (gap "x")) =
    [.noOvertSister] := by decide
example : adviceFor [] (head (.word .Adj {text := none} (ix "x"))) = [.lexicalAnchor] := by decide

def ex42 := pre (indexed "x" .Clause "the rest") (cl "I" (base .V "keep" [edge .Comp (gap "x")]))
def ex43 := post (cl "we" (branch .VP [head (base .V "hold" [edge .Comp (gap "x")]),
  edge .Mod (tri .PP "for posterity")])) (indexed "x" .Clause "all the archaic material that has been unearthed")
def inverted (a h : Tree) (subj dep : String) := pre a (post (branch .Clause
  [edge .Subj (gap subj),head (branch .VP [head h,edge .Comp (gap dep)])]) (indexed "x" .NP "Jim"))
def ex44 := inverted (indexed "y" .Clause "it works") (leaf .V "said") "x" "y"
example : moved ex42 .pre .Comp := by decide
example : moved ex43 .post .Comp := by decide
example : sdi ex44 .Comp := by decide
example : initialAdjunct ex31 true := by decide
example : initialAdjunct (branch .Clause [edge .Mod (tri .Clause "When the president stands"),
  head (tri .Clause "nobody sits")]) false := by decide
example : initialAdjunct ex31 false = false := by decide

def question45 (p : Cat) := pre (frontAux "were" "x") (cl "you"
  (branch .VP [head (gap "x"),edge .PredComp (.triangle p "okay" {})]))
def ex45 := question45 (.one (.lex .Adj))
def ex46 := pre (.triangle (.one .coordination) "will or won’t" (ix "x"))
  (cl "you" (branch .VP [head (gap "x"),edge .Comp (tri .Clause "do it")]))
def here := indexed "y" .PP "here"
def ex47 := inverted here (leaf .Vaux "is") "x" "y"
def swapped := inverted here (leaf .Vaux "is") "y" "x"
example : sai ex45 && sai ex46 := by decide
example : links ex45 = [] := by decide
example : hasError ex45 .projection := by decide
example : clean (question45 (ph .AdjP)) := by decide
example : advice ex45 = [] := by decide
example : sdi ex47 .Comp := by decide
example : clean swapped && !sdi swapped .Comp := by decide

-- (48) prints N_pro over person. We test its index placement, not POS.
def n48 := relNom (leaf .Npro "person")
  (relPron who (branch .ClauseRel [edge .Subj (gap "x"),head (tri .VP "works")]))
def ex48 := npWith "a" n48
def person := Tree.word .N {text := some "person"} (ix "x")
def know := branch .ClauseRel [sub "you",head (branch .VP
  [head (.triangle (.one (.lex .V)) "know" {}),edge .Obj (gap "x")])]
def n49 := relNom person know
def n50 := relNom person (branch .ClauseRel [edge .Marker (leaf .Sdr "that"),head know])
example : relative n39 .wh .Obj && relative n48 .wh .Subj := by decide
example : relative n49 .bare .Obj && relative n50 .that .Obj := by decide
example : relative n49 .that .Obj = false := by decide
example : relative n50 .bare .Obj = false := by decide
example : relative n48 .wh .Obj = false := by decide
example : advice n49 = [] := by decide

def ex51 := pre who (pre (frontAux "did" "y") (cl "you" (branch .VP [head (gap "y"),
  edge .Comp (branch .Clause [head (base .V "see" [edge .Obj (gap "x")])])])))
example : openFront ex51 .Obj := by decide
example : openFront ex51 .Head = false := by decide
example : inSitu (cl "Who" (tri .VP "did that")) .Subj 0 := by decide
example : inSitu (base .V "did" [edge .Obj (tri .NP "what"),edge .Comp (tri .PP "to him")]) .Obj 1 := by decide

def liftClause := branch .Clause [head (branch .VP [edge .Marker (leaf .Sdr "to"),
  head (base .V "lift" [edge .Obj (gap "x")])])]
def ex52 := branch .Clause [edge .Subj (indexed "x" .NP "the box"),
  head (aux "was" [edge .PredComp (branch .AdjP
    [head (branch .AdjP [edge .Mod (tri .AdvP "too"),head (tri .AdjP "heavy")]),
     edge .CompInd liftClause])])]
def tough := Tree.node (ph .Nom) [edge .Mod (tri .AdjP "tough"),head (leaf .N "box")] (ix "x")
def ex53 := npWith "a" (branch .Nom [head tough,edge .CompInd liftClause])
def catching := branch .Clause [head (branch .VP [
  head (base .V "catching" [edge .Obj (tri .NP "fireflies")]),
  edge .Mod (branch .PPstrand [head (leaf .P "with"),edge .Obj (gap "x")])])]
def ex54 := npWith "a" (relNom (.word .N {text := some "jar"} (ix "x"))
  (branch .PP [head (leaf .P "for"),edge .Comp catching]))
example : hollow ex52 [0] [1,1,1] .Obj := by decide
example : hollow ex53 [1,0] [1,1] .Obj := by decide
example : hollow ex53 [1,0,1] [1,1] .Obj = false := by decide
example : hollow ex54 [1,0] [1,1,1] .Obj := by decide
example : advice ex54 = [] := by decide
example : subjectless catching && subjectless liftClause := by decide

-- §4.6 cross-reference, (78). Removing the second gap alone still
-- leaves exactly one overt partner and at least one gap.
def rightVP (es : List Edge) := branch .VP [edge .Marker (leaf .Coordinator "but"),
  head (aux "didn’t" [edge .Comp (branch .Clause [head (base .V "meet" es)])])]
def v78 (es : List Edge) := branch .VP [head (coord [base .V "saw" [edge .Obj (gap "x")],
  rightVP es]),edge .Postnucleus (indexed "x" .NP "her")]
example : delayed (v78 [edge .Obj (gap "x")]) := by decide
example : clean (cl "I" (v78 [edge .Obj (gap "x")])) := by decide
example : links (v78 []) = [] := by decide
example : delayed (v78 []) = false := by decide

-- (55–56) use explanatory blanks, not serialized trees. (57) shows
-- the absence of a subject gap in the subordinate clause.
def opening := branch .Clause [head (base .V "opening" [edge .Obj (tri .NP "the door")])]
def ex57 := branch .Clause [head (base .V "try" [edge .Comp opening])]
example : subjectless opening := by decide
example : noGapAt opening .Subj := by decide
example : noGapAt (branch .Clause [edge .Subj (gap "x"),head (vp "opening")]) .Subj = false := by decide
example : noGapAt (aux "can" []) .Comp := by decide
example : noGapAt (aux "can" [edge .Comp (gap "x")]) .Comp = false := by decide
example : noGapAt (aux "is" []) .PredComp := by decide
example : links (indexed "x" .NP "") = [([], .unusedIndex)] := by decide

set_option maxRecDepth 8192 in
set_option maxHeartbeats 800000 in
theorem diagrams : [ex39,ex40,doubleGap,ex42,ex43,ex44,ex46,ex47,ex48,npWith "a" n49,
    npWith "a" n50,ex51,ex52,ex53,ex54,ex57].all clean := by decide
#print axioms diagrams
end Bank.ChapterFour

namespace Bank.ChapterFour
open Bank.Tests Bank.ChapterThree Bank.Construction Bank.Gaps
-- Expanded control for (46), using (61)'s VP structure.
def expanded46 (x : Lex) := pre (.node (.one .coordination)
  [edge .Coordinate (base x "will" []),edge .Coordinate (branch .VP
    [edge .Marker (leaf .Coordinator "or"),head (aux "won’t" [])])] (ix "x"))
  (cl "you" (branch .VP [head (gap "x"),edge .Comp (tri .Clause "do it")]))
example : sai (expanded46 .Vaux) && clean (expanded46 .Vaux) := by decide
example : sai (expanded46 .V) = false := by decide
-- Ordinary anaphora cannot consume an index in the absence of a gap.
example : (audit (cl "I" (base .V "know" [edge .Obj
    (.word .Npro {text := some "you"} (ix "x"))]))).indexFindings =
    [([1,1],.unusedIndex)] := by decide
end Bank.ChapterFour
