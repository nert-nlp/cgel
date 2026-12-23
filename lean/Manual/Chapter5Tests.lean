import Manual.Coordination
import Manual.Chapter4Tests

/-! CGELBank v1.2, chapter 5. Diagram interiors omitted in print
remain triangles unless a test explicitly expands a bracketed example. -/
namespace Bank.ChapterFive
open Bank.Tests Bank.ChapterThree Bank.ChapterTwo Bank.Coord Bank.Gaps
open Bank.Construction

def wrap (m t : Tree) := Tree.node t.cat [edge .Marker m,head t] {}
def markC (s : String) := wrap (leaf .Coordinator s)
def pairC (a : Tree) (m : String) (b : Tree) := coord [a,markC m b]
def adj (s : String) := branch .AdjP [head (leaf .Adj s)]
def n (s : String) := tri .NP s
def cats := pairC (n "cats") "and" (n "dogs")
def ex58 := cl "I" (base .V "like" [edge .Obj cats])
def ex59 := branch .NP [edge .Det (dp "a"),head catOrDog]
def list60 := coord [n "games",n "stories",n "songs"]
def ex60 := base .V "bring" [edge .Obj list60]
def canWill := pairC (aux "can" []) "and" (aux "will" [])
def ex61 := branch .VP [head canWill,edge .Comp (tri .Clause "try")]
def sharedPP (c : Tree) (s : String) := branch .Nom [head c,edge .Comp (tri .PP s)]
def nom62 := sharedPP (pairC (nominal "development") "and" (nominal "implementation")) "of policy"
def ex62 := branch .NP [head nom62]
def ex63 := branch .AdjP [edge .Mod (tri .AdvP "very"),head (pairC (adj "friendly") "and" (adj "helpful"))]
example : basic cats && !asyndetic cats := by decide
example : shared ex59 (ph .Nom) .Det := by decide
example : shared ex59 (ph .NP) .Det = false := by decide
example : asyndetic list60 && !basic list60 := by decide
example : basic canWill && coordinatedAux canWill := by decide
example : shared ex61 (ph .VP) .Comp := by decide
example : internalPP nom62 := by decide
example : shared ex63 (ph .AdjP) .Mod := by decide
example : basic (coord [adj "friendly",branch .AdjP
    [edge .Marker (leaf .Coordinator "and"),head (leaf .Adj "helpful")]]) = false := by decide

-- (64) bracketed analyses, expanding the two explicit gap sites.
def ex64a := sharedPP (pairC (tri .Nom "photos") "and" (tri .Nom "video recordings")) "of FDR"
def member64 (d s : String) := branch .NP [edge .Det (tri .DP d),head
  (branch .Nom [head (tri .Nom s),edge .Comp (gap "i")])]
def ex64b := branch .NP [head (pairC (member64 "all" "photos") "and"
  (member64 "most" "video recordings")),edge .Postnucleus (indexed "i" .PP "of FDR")]
-- (65) the relative interior is opaque in print. Expose the indicated gap.
def ex65 := branch .NP [head (coord [n "the cat",n "and the mouse"]),
  edge .Mod (Bank.ChapterFour.relPron Bank.ChapterFour.who (branch .ClauseRel
    [edge .Subj (gap "x"),head (tri .VP "live in the basement")]))]
def ex66 := markC "and" (tri .Clause "so it begins")
def ex67 := markC "but" (n "not that")
def ex68 := pairC (tri .Clause "stay") "and" (tri .Clause "have some coffee")
def ex69 := pairC (.triangle (.one .coordination) "small and quiet" {}) "but"
  (pairC (tri .AdjP "artful") "and" (tri .AdjP "enterprising"))
def ex70 := pairC (wrap (tri .DP "neither") (tri .AdjP "artful")) "nor" (tri .AdjP "enterprising")
def inf (s : String) := wrap (leaf .Sdr "to") (tri .VP s)
def ex71 := pairC (wrap (tri .DP "either") (inf "live")) "or" (inf "let live")
def marked72 := branch .NP [edge .Marker (leaf .Coordinator "and"),
  edge .Supplement (tri .AdvP "indeed"),head (branch .NP [head (n "his family"),edge .Mod (tri .AdvP "too")])]
def ex72 := coord [n "the guests",marked72]
example : internalPP ex64a && !delayed ex64a := by decide
example : delayed ex64b && !internalPP ex64b := by decide
example : externalRelative ex65 && !delayed ex65 := by decide
example : initialMarker ex66 && initialMarker ex67 && !group ex67 := by decide
example : basic ex68 && !initialMarker ex68 := by decide
example : layeredGroup ex69 && !layeredGroup cats := by decide
example : correlative ex70 && !stacked ex70 := by decide
example : stacked ex71 := by decide
example : expanded marked72 && basic ex72 := by decide

-- (73) and (77) differ in function assignment despite their shared text.
def c73 := cl "Mo" (base .V "gave" [(objRole .Mod,ex73)])
def remnant (a : String) (f : Fn) (p : Phrase) (b : String) :=
  Tree.node (.nonce (.phrase .NP) (.phrase p) []) [sub a,edge f (tri p b)] {}
def ex74 := pairC (cl "Kim" (tri .VP "is an engineer")) "and" (remnant "Pat" .PredComp .NP "a barrister")
def ex75 := pairC (cl "his father" (tri .VP "wanted him to marry Sue")) "but"
  (remnant "his mother" .Obj .NP "Louise")
-- (76) prints NP + PP but Comp:NP for on leaving. Keep the conflict.
def c76 (p : Phrase) := pairC (remnant "Jill" .PredComp .AdjP "intent on staying") "and"
  (.node (.nonce (.phrase .NP) (.phrase .PP) []) [sub "Pat",edge .Comp (tri p "on leaving")] {})
def ex76 (p : Phrase) := branch .PP [head (leaf .P "with"),edge .Comp (c76 p)]
def ex77 := pairC (cl "Mo" (branch .VP [head (base .V "gave" [edge .ObjInd (n "me"),
  edge .ObjDir (n "one")]),edge .Mod (tri .PP "before")])) "and"
  (.node triple [sub "Jo",edge .ObjDir (n "two"),edge .Mod (tri .PP "after")] {})
example : rightNonce (objRole .Mod,ex73) && !gapped ex73 := by decide
example : rightNonce (objRole .Comp,ex73) = false := by decide
example : gapped ex74 && gapped ex75 := by decide
example : hasError (ex76 .NP) .nonceShape := by decide
example : clean (ex76 .PP) && gapped (c76 .PP) := by decide
example : gapped ex77 && !rightNonce (objRole .Mod,ex77) := by decide

def ex78 := Bank.ChapterFour.v78 [edge .Obj (gap "x")]
def pp79 (s : String) := branch .PP [head (leaf .P s),edge .Comp (gap "x")]
def ex79 := branch .AdjP [head (pairC (branch .AdjP [head (tri .AdjP "as old"),
  edge .CompInd (pp79 "as")]) "or" (branch .AdjP [head (leaf .Adj "older"),
  edge .Comp (pp79 "than")])),edge .Postnucleus (indexed "x" .NP "me")]
def v80 := branch .VP [head (base .V "made" [edge .Obj (coord [n "this one",gap "x"]),
  edge .PredComp (tri .AdjP "too sweet")]),edge .Postnucleus (indexed "x" .NP "but not that one")]
def ex81 := branch .Clause [sub "I",head (tri .VP "knew her"),edge .Supplement (tri .AdvP "but not well")]
def ex82 := branch .Clause [sub "I",head (tri .VP "met her"),edge .Supplement
  (branch .AdvP [edge .Marker (leaf .Coordinator "but"),head (leaf .Adv "briefly")])]
example : delayed ex78 && delayed ex79 := by decide
example : postposedCoordinate v80 && !delayed v80 := by decide
example : postposedCoordinate ex78 = false := by decide
example : supplementAt ex82 2 && !group ex82 := by decide
example : supplementAt ex81 2 = false := by decide -- marker hidden

-- (83–84). (84) shows VP immediately above the auxiliary gap.
def prescient := cl "he" (aux "was" [edge .PredComp (tri .AdjP "prescient")])
def first83 := cl "he" (aux "was" [edge .PredComp (branch .AdjP
  [edge .Mod (tri .AdvP "not only"),head (leaf .Adj "right")])])
def ex83 := pairC first83 "but" prescient
def first84 := pre (indexed "x" .AdvP "not only") (pre (frontAux "was" "y")
  (cl "he" (branch .VP [head (branch .VP [head (gap "y")]),edge .PredComp
    (branch .AdjP [edge .Mod (gap "x"),head (leaf .Adj "right")])])))
def ex84 := pairC first84 "but" prescient
def role85 := Role.nonce ⟨.Marker,[]⟩ ⟨.Prenucleus,[]⟩ []
def c85 := pairC (leaf .Sdr "whether") "and" (tri .PP "to what extent")
def ex85 := branch .Clause [(role85,c85),head (tri .Clause "it works")]
def ex86 := coord [n "books",n "pencils",etc]
def range87 (s : String) := pairC (n "Mon") s (n "Fri")
def v88 := base .V "said" [edge .Supplement (markC "and" (tri .Clause "I still believe it")),
  edge .Comp (tri .Clause "that you should try")]
example : notOnly ex83 [1,1] false && !correlative ex83 := by decide
example : notOnly ex84 [] true := by decide
example : notOnly (coord [first84,prescient]) [] true := by decide
example : whether (role85,c85) && !basic c85 := by decide
example : whether (.simple .Marker,c85) = false := by decide
example : etcFinal ex86 && !etcFinal cats := by decide
example : ["–","-","/","to"].all (fun s => rangeMarker (range87 s)) := by decide
example : rangeMarker (range87 "but") = false := by decide
example : asyndetic (coord [nominal "Earth",nominal "Moon"]) := by decide
example : supplementAt v88 1 && !group v88 := by decide

set_option maxRecDepth 8192 in
set_option maxHeartbeats 1200000 in
theorem diagrams : [ex58,ex59,ex60,ex61,ex62,ex63,ex64a,ex64b,ex65,ex66,ex67,ex68,
  ex69,ex70,ex71,ex72,c73,ex74,ex75,ex77,cl "I" ex78,ex79,cl "I" v80,ex81,ex82,
  ex83,ex84,ex85,ex86,range87 "–",cl "I" v88].all clean := by decide
#print axioms basic_marked
#print axioms two_or_more
#print axioms diagrams
-- §2.5.4. One function per row in the variable column, in order.
def rolePair (f : Fn) := Tree.node (.nonce (.phrase .NP) (.phrase .PP) [])
  [edge .Obj (n "it"),edge f (tri .PP "to Kim")] {}
def withAside := Tree.node (rolePair .Comp).cat [edge .Marker (leaf .Coordinator "and"),
  edge .Supplement (tri .AdvP "frankly"),head (rolePair .Comp)] {}
def mixed := coord [rolePair .PredComp,withAside]
def varying := Role.nonce ⟨.Obj,[]⟩ ⟨.PredComp,[.Comp]⟩ []
example : Nonce.infer ex73 = some (objRole .Mod) := by decide
example : Nonce.infer ex77 = none := by decide
example : Nonce.infer c85 = none := by decide
example : Nonce.infer (c76 .NP) = none := by decide
example : Nonce.infer mixed = some varying := by decide
example : rightNonce (varying,mixed) := by decide
example : !rightNonce (.nonce ⟨.Obj,[]⟩ ⟨.Comp,[.PredComp]⟩ [],mixed) := by decide
example : Nonce.infer (coord [rolePair .PredComp,rolePair .Comp,withAside]) =
    some (.nonce ⟨.Obj,[]⟩ ⟨.PredComp,[.Comp,.Comp]⟩ []) := by decide
example : Nonce.infer (coord [rolePair .Comp,objects "me" "one" "before"]) = none := by decide
example : Nonce.infer (coord [rolePair .Comp]) = none := by decide
example : Nonce.infer (coord [rolePair .Comp,withAside]) =
    some (.nonce ⟨.Obj,[]⟩ ⟨.Comp,[]⟩ []) := by decide

-- §2.2.4. The complement in with the kids in tow.
def inTow := remnant "the kids" .Comp .PP "in tow"
example : Nonce.classification inTow .subordinateVerbless := by decide
example : !Nonce.classification inTow .subordinateForm := by decide
example : Nonce.classification (tri .PP "if only I could") .conditionalFragment := by decide
example : !Nonce.classification (tri .Clause "if only I could") .conditionalFragment := by decide
example : Nonce.classification (tri .PP "out of my way") (.verblessDirective .PP) := by decide
example : !Nonce.classification (tri .Clause "this way") (.verblessDirective .Clause) := by decide
example : Nonce.classification (tri .Clause "that it were true") .subordinateForm := by decide
example : Nonce.classification (tri .PPstrand "around") (.preposition true) := by decide
example : !Nonce.classification (tri .PP "around") (.preposition true) := by decide
-- Test categories and order only. The manual supplies no daughter
-- functions for the parallel example, so Mod is a test input.
def parallelPair := Tree.node (.nonce (.phrase .AdvP) (.phrase .AdjP) [])
  [edge .Mod (tri .AdvP "the sooner"),edge .Mod (tri .AdjP "the better")] {}
example : Nonce.category [edge .Subj (n "the kids"),head (tri .PP "in tow")] = none := by decide
example : Nonce.category [edge .Subj (n "the kids"),edge .Comp (tri .PP "in tow")] =
    some inTow.cat := by decide
example : Nonce.classification parallelPair (.parallel .AdvP .AdjP) := by decide
example : !Nonce.classification parallelPair (.parallel .AdjP .AdvP) := by decide
end Bank.ChapterFive

namespace Bank.ChapterFive
open Bank.Coord Bank.ChapterThree Bank.Tests
def source := branch .PP [head (leaf .P "from"),edge .Obj (n "Toronto")]
def goal := branch .PP [head (leaf .P "to"),edge .Obj (n "Georgetown")]
def travel := base .V "went" [edge .Comp source,edge .Comp goal]
def route := branch .PP [head (leaf .P "to"),edge .Obj (n "Georgetown"),edge .Comp source]
example : sourceGoal travel && !rangeMarker travel && clean travel := by decide
example : sourceGoal route && !rangeMarker route && clean route := by decide
example : sourceGoal (range87 "to") = false := by decide
example : delayedNP ex64b && !delayedNP ex64a := by decide
example : group (coord [n "a"]) = false := by decide
example : group (coord [.triangle (.one (.lex .N)) "cat" {},n "dogs"]) = false := by decide
example : group (coord [leaf .Sdr "whether or not",n ""]) = false := by decide
example : markedBy marked72 coordinator := by decide
example : hasError (ex76 .NP) .nonceShape && !hasError (ex76 .PP) .nonceShape := by decide
end Bank.ChapterFive
