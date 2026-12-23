import Manual.Constructions
import Manual.Tests

/-! CGELBank Annotation Manual v1.2. Diagrams (23–38), printed pp. 25–34.
Triangle captions are kept opaque. Synthetic mutations test the rules
and do not assert additional English judgments. -/
namespace Bank.ChapterThree
open Bank.Construction Bank.Tests

def tri (p : Phrase) (s : String) := Tree.triangle (ph p) s {}
def sub (s : String) := edge .Subj (tri .NP s)
def cl (s : String) (v : Tree) := branch .Clause [sub s,head v]
def base (x : Lex) (s : String) (es : List Edge) := branch .VP (head (leaf x s)::es)
def aux (s : String) := base .Vaux s
def clean (t : Tree) := noViolation t && (links t).isEmpty

-- §3.1.4. (13) has V under VP under VP. The higher VP adds a modifier.
example : (check apples).any (fun d => d.finding == .review .layerReading) := by decide
example : !(check (coord [apples,apples])).any (fun d => d.finding == .review .layerReading) := by decide
example : hasError (base .V "" [sub ""]) .vpLayer := by decide

def fused (p front : Phrase) (s subject : String) (x : Lex) (v : String) (f : Fn) :=
  branch p [edge .Mod (branch .ClauseRel [edge .HeadPrenucleus (indexed "x" front s),
    head (branch .ClauseRel [sub subject,head (base x v [edge f (gap "x")])])])]
def nom23 := fused .Nom .NP "whichever ones" "you" .V "want" .Obj
def ex23 := branch .NP [head nom23]
def ex24 := fused .PP .PP "wherever" "you" .Vaux "are" .Comp
def ex25 := fused .AdjP .AdjP "however small" "it" .Vaux "is" .PredComp
def ex26 := fused .AdvP .AdvP "however often" "I" .V "try" .Mod
example : fusedRelative nom23 .Obj := by decide
example : fusedRelative ex24 .Comp := by decide
example : fusedRelative ex25 .PredComp := by decide
example : fusedRelative ex26 .Mod := by decide
example : fusedRelative ex26 .Obj = false := by decide
example : hasError (fused .PP .NP "" "" .V "" .Obj) .relative := by decide
example : hasError (branch .Nom [edge .Mod (tri .ClauseRel "")]) .heads := by decide
example : markerHeadOK (leaf .Sdr "to") := by decide
example : markerHeadOK (leaf .Coordinator "etc.") := by decide
example : hasError (branch .Nom [edge .MarkerHead (leaf .Coordinator "and")]) .markerHead := by decide

def ex27 := branch .NP [head (branch .NP [edge .Mod (tri .AdjP "so great"),
  head (tri .NP "a loss")]),edge .CompInd (tri .Clause "that we gave up")]
def v28 := base .V "consider" [edge .Obj (tri .NP "him"),edge .PredComp (tri .AdjP "handsome")]
def asPP (s : String) := branch .PP [head (leaf .P s),edge .PredComp (tri .AdjP "handsome")]
def v29 := base .V "regard" [edge .Obj (tri .NP "him"),edge .Comp (asPP "as")]
example : indirect ex27 [false] := by decide
example : indirect ex27 [true] = false := by decide
example : predication v28 .direct := by decide
example : predication v29 .withAs := by decide
example : predication v29 .direct = false := by decide
example : predication (base .V "" [edge .Comp (asPP "")]) .withAs = false := by decide
example : predication (base .V "consider" [edge .Obj (tri .NP "him"),
    edge .Comp (branch .Clause [head (aux "be" [edge .PredComp (tri .AdjP "handsome")])])])
    .catenative := by decide

def post (a b : Tree) := branch .Clause [head a,edge .Postnucleus b]
def pre (a b : Tree) := branch .Clause [edge .Prenucleus a,head b]
def frontAux (s x : String) := Tree.word .Vaux {text := some s} {idx := some x}
def ex30 := post (cl "he" (base .V "gave" [edge .Obj (gap "x"),edge .Comp (tri .PP "to charity")]))
  (indexed "x" .NP "everything he had earned from the years of toil")
def inv31 (f : Fn) := pre (frontAux "had" "y") (cl "they" (branch .VP [edge f (gap "y"),
  edge .Comp (branch .Clause [head (base .V "parted" [edge .Mod (gap "x")])])]))
def ex31 := pre (indexed "x" .AdvP "thus") (inv31 .Head)
def v32 := aux "is" [edge .DisplacedSubj (tri .NP "something"),
  edge .PredComp (branch .AdjP [head (leaf .Adj "wrong")])]
def v33 := branch .VP [head (aux "is" [edge .PredComp (tri .AdjP "hard")]),
  edge .ExtraposedSubj (tri .Clause "to keep it up")]
example : moved ex30 .post .Obj := by decide
example : moved ex30 .pre .Obj = false := by decide
example : moved ex30 .post .Subj = false := by decide
example : triggered ex31 .Mod := by decide
example : inversion (inv31 .Obj) = false := by decide
example : existential v32 := by decide
example : hasError (branch .Clause [edge .DisplacedSubj (tri .NP ""),head v32]) .misplaced := by decide
example : extraposition v33 := by decide
example : hasError (aux "is" [edge .ExtraposedSubj (tri .Clause "")]) .vpLayer := by decide

def nucleus34 := cl "it" (aux "was" [edge .PredComp (indexed "x" .NP "a bee")])
def rel34 (i : Info) := Tree.node (ph .ClauseRel) [edge .Marker (leaf .Sdr "that"),
  head (branch .Clause [edge .Subj (gap "x"),head (tri .VP "stung me")])] i
def ex34 := post nucleus34 (rel34 {})
def inner35 := post (cl "it" (branch .VP [head (gap "x"),edge .PredComp (tri .NP "a bee")]))
  (branch .Clause [head (tri .VP "making all that noise")])
def ex35 := pre (frontAux "was" "x") inner35
example : cleft ex34 true := by decide
example : moved ex34 .post .Subj = false := by decide
example : cleft (post nucleus34 (rel34 {idx := some "x"})) true = false := by decide
example : cleft inner35 false && inversion ex35 := by decide
example : cleft inner35 true = false := by decide

def passiveClause (v : Tree) := cl "it" (aux "was" [edge .Comp (branch .Clause [head v])])
def v36 := base .V "followed" [edge .Comp (tri .PP "by a comma")]
def v37 := base .V "touched" [edge .Comp (branch .PPstrand [head (leaf .P "on")]),
  edge .Comp (tri .PP "by the analysis")]
def ex38 := branch .Clause [edge .Supplement (tri .NP "me"),sub "I",head (tri .VP "wouldn't do it")]
example : passive v36 1 false := by decide
example : passive v37 2 true := by decide
example : passive v36 1 true = false := by decide
example : passive v37 0 true = false := by decide
example : dislocation ex38 0 := by decide
example : dislocation ex38 1 = false := by decide

set_option maxRecDepth 8192 in
set_option maxHeartbeats 800000 in
theorem diagrams : [ex23,ex24,ex25,ex26,ex27,cl "I" v28,cl "I" v29,ex30,ex31,
  cl "there" v32,cl "it" v33,ex34,ex35,passiveClause v36,passiveClause v37,ex38].all clean := by decide
#print axioms diagrams
#print axioms lowest
end Bank.ChapterThree

namespace Bank.ChapterThree
open Bank.Construction Bank.Tests

def movedIndex := post (branch .Clause [edge .Subj (indexed "x" .NP "it"),
  head (aux "was" [edge .PredComp (tri .NP "a bee")])]) (rel34 {})
-- The altered tree still satisfies endpoint counts, but fails (34).
example : links movedIndex = [] := by decide
example : cleft movedIndex true = false := by decide

def nominal (s : String) := branch .Nom [head (leaf .N s)]
def ex12 := branch .NP [head (branch .Nom [edge .Mod (nominal "desert"),
  head (branch .Nom [edge .Mod (nominal "weather"),head (leaf .N "stations")])])]
example : clean ex12 := by decide
example : hasError (branch .Nom [edge .Mod (nominal "desert"),
  edge .Mod (nominal "weather"),head (leaf .N "stations")]) .modifier := by decide
-- §3.1.2, p. 21. A modifier can intervene between auxiliary and complement.
def mayNot := branch .VP [head (aux "may" [edge .Mod (tri .AdvP "not")]),
  edge .Comp (tri .Clause "go")]
example : clean mayNot := by decide
-- §5.4.3 (86) supplies a complete Marker-Head context.
def etc := branch .NP [head (branch .Nom [edge .MarkerHead (leaf .Coordinator "etc.")])]
example : clean (coord [tri .NP "books",tri .NP "pencils",etc]) := by decide
-- Confirm that a visible gap elsewhere cannot supply the inversion link.
example : inversion (pre (frontAux "had" "y")
    (cl "they" (base .V "parted" [edge .Mod (gap "y")]))) = false := by decide
end Bank.ChapterThree
