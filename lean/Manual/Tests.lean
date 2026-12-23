import Manual.Lexicon
import Manual.Links
namespace Bank.Tests

def np (s : String) := branch .NP [head (branch .Nom [head (leaf .N s)])]
def vp (s : String) := branch .VP [head (leaf .V s)]
def hasError (t : Tree) (f : Fault) := (check t).any fun d => d.finding == .error f

-- §3.1 (8–9), (11), (13–15), (17). Triangles hide internal details.
def simple := branch .VP [head (leaf .V "eat"), edge .Obj (np "apples")]
def children := branch .NP [edge .Det (branch .DP [head (leaf .D "some")]),
  head (branch .Nom [head (leaf .N "children")])]
def apples := branch .VP [edge .Mod (.triangle (ph .AdvP) "quickly" {}),
  head (branch .VP [head (leaf .V "eat"), edge .Obj (np "apples")])]
def giveVP := branch .VP [head (leaf .V "give"),
  edge .ObjInd (.triangle (ph .NP) "us" {}), edge .ObjDir (.triangle (ph .NP) "the apples" {})]
def fromPP := branch .PP [head (leaf .P "from"), edge .Obj (np "Boston"),
  edge .Comp (branch .PP [head (leaf .P "to"), edge .Obj (np "Providence")])]
def supplement := branch .Clause [edge .Subj (np "Jill"),
  head (.triangle (ph .VP) "sold her internet shares in January" {}),
  edge .Supplement (.triangle (ph .NP) "a very astute move" {}),
  edge .Supplement (.triangle (ph .AdvP) "frankly" {})]

example : check children = [] := by decide
example : check simple = [] := by decide
example : [apples,giveVP,fromPP,supplement].all noViolation := by decide
example : check fromPP = [⟨[],.review .ppFrame⟩] := by decide
example : check (branch .Clause [edge .Prenucleus (leaf .Vaux "are"),
    head (.triangle (ph .Clause) "" {})]) = [⟨[1],.review .interior⟩] := by decide
example : check (branch .NP [head (leaf .N "")]) =
    [⟨[],.error .projection⟩,⟨[],.error .npHead⟩] := by decide
example : hasError (branch .Clause [head children]) .clauseHead := by decide
example : hasError (branch .Nom [head (leaf .N ""),head (leaf .N "")]) .heads := by decide
example : hasError (branch .VP [head giveVP, edge .Comp children]) .vpLayer := by decide
example : hasError (branch .VP [head (vp "")]) .unary := by decide
example : hasError (branch .PP [head (leaf .P ""),edge .Obj children,edge .Mod children]) .arity := by decide
example : hasError (branch .VP [head (leaf .V ""),edge .Mod children,edge .Obj children]) .modifier := by decide
example : hasError (branch .DP []) .empty := by decide
example : hasError (leaf .N "") .projection := by decide
example : check (branch .VP [head (leaf .V ""), edge .Obj (.gap {idx := some "x"})]) =
    [⟨[1],.review .gapLink⟩] := by decide
example : check (branch .Clause [edge .Subj (.triangle (ph .NP) "" {}),
    head (branch .VP [head (leaf .N "")])]) =
    [⟨[0],.review .interior⟩,⟨[1],.error .projection⟩] := by decide

#print axioms Bank.supplement_invariant
end Bank.Tests

namespace Bank.Tests
def indexed (x : String) (p : Phrase) (s : String) := Tree.triangle (ph p) s {idx := some x}
def gap (x : String) := Tree.gap {idx := some x}
-- (41), retaining the category printed in the diagram.
def doubleGap := branch .Clause [edge .Prenucleus (indexed "x" .NP "how tall"),
  head (branch .Clause [edge .Prenucleus (.word .Vaux {text := some "is"} {idx := some "y"}),
    head (branch .Clause [edge .Subj (.triangle (ph .NP) "that tree" {}),
      head (branch .VP [head (gap "y"), edge .PredComp (gap "x")])])])]
example : links doubleGap = [] := by decide
example : (audit doubleGap).violations = false := by decide
example : links (.gap {}) = [([], .unindexedGap)] := by decide
example : links (gap "x") = [([], .missingOvert)] := by decide
example : links (indexed "x" .NP "") = [([], .unusedIndex)] := by decide
example : links (branch .Clause [edge .Subj (indexed "x" .NP ""),head (gap "x"),
    edge .Comp (gap "x")]) = [] := by decide
example : (audit (branch .Clause [edge .Subj (indexed "x" .NP ""),
    head (gap "x"),edge .Comp (indexed "x" .NP "")])).violations := by decide
#print axioms Bank.clean_indices
end Bank.Tests

namespace Bank.Tests
-- §5.2 (59–60), §5.4.2 (85). The checker leaves interpretation open.
def coord (ts : List Tree) := Tree.node (.one .coordination) (ts.map (edge .Coordinate)) {}
def markedDog := branch .Nom [edge .Marker (leaf .Coordinator "or"),
  head (branch .Nom [head (leaf .N "dog")])]
def catOrDog := coord [branch .Nom [head (leaf .N "cat")],markedDog]
example : noViolation (branch .NP [edge .Det (branch .DP [head (leaf .D "a")]),head catOrDog]) := by decide
example : hasError (branch .NP [head catOrDog]) .coordinates := by decide
example : noViolation (coord [np "games",np "stories",np "songs"]) := by decide
example : hasError (coord [leaf .N "cat",leaf .N "dog"]) .coordinates := by decide
example : noViolation (coord [leaf .Sdr "whether",.triangle (ph .AdvP) "and why" {}]) := by decide
-- §§6.2.1–4 (90–92). Test the token layer independently of projection.
example : tokenChecks .Npro {text := none, correct := some "he"} = [] := by decide
example : tokenChecks .D {text := some "the", correct := some ""} = [] := by decide
example : tokenChecks .V {text := some "microwaved", lemma := some "microwave", xpos := some "VBN", before := ["("], after := ["?",")",","]} = [] := by decide
example : tokenChecks .V {text := some "microwaved", xpos := some "MD"} =
    [.error .xpos] := by decide
example : tokenChecks .N {text := none, correct := some ""} = [.error .token] := by decide
end Bank.Tests

namespace Bank.Tests
-- (5) first coordinate, plus a single function mutation.
def million (f : Fn) := branch .DP [edge f (branch .DP [head (leaf .D "two")]),
  head (leaf .D "million")]
example : check (million .Mod) = [] := by decide
example : factorMagnitude (million .Mod) := by decide
example : factorMagnitude (million .Comp) = false := by decide
#print axioms Bank.projection_required
end Bank.Tests

namespace Bank.ChapterTwo
open Tests Numeral

-- §2.4.2 (1). Holding the spelling fixed does not decide the reading.
example : complexLexeme (leaf .N "twenty first") := by decide
example : complexLexeme (leaf .Adj "twenty first") := by decide
example : complexLexeme (leaf .D "twenty one") := by decide
example : complexLexeme (leaf .P "so as") = false := by decide
example : complexLexeme (leaf .Sdr "whether or not") := by decide
example : complexLexeme (leaf .Coordinator "rather than") := by decide
example : complexLexeme (leaf .D "one hundred") = false := by decide

-- (2)–(4), preserving the manual's triangles.
def name := Tree.node (.one (.lex .N))
  (["Osama","bin","Laden"].map fun s => edge .Flat (leaf .N s)) {}
def named := branch .NP [head (branch .Nom [head name])]
example : check named = [] := by decide
example : hasError (branch .NP [head name]) .projection := by decide
example : hasError (.node (.one (.lex .N)) [edge .Flat (leaf .N "")] {}) .flat := by decide

def quotedVP := branch .VP [head (leaf .V "Let"), edge .Obj (leaf .Npro "It"),
  edge .Comp (.triangle (ph .Clause) "Be" {})]
def titleNP (ts : List Tree) :=
  branch .NP [head (branch .Nom (ts.map (edge .Compounding)))]
def song := branch .NP [edge .Det (.triangle (ph .DP) "the" {}),
  head (branch .Nom [head (branch .Nom [head (leaf .N "song")]),
    edge .Mod (titleNP [quotedVP])])]
def reading := branch .VP [head (leaf .V "reading"),edge .Obj
  (titleNP [leaf .P "If",.triangle (ph .PP) "on a Winter’s Night" {},
    .triangle (ph .NP) "a Traveler" {}])]
example : noViolation song && noViolation reading := by decide
example : hasError quotedVP .projection := by decide
example : hasError (branch .Nom [edge .Compounding quotedVP,head (leaf .N "")]) .compound := by decide

-- Supplied lexical values, no spelling inference. Fig. 2.1 expands
-- triangles for one and twenty. The caption and prose disagree on
-- the digits. The expected value follows the diagram and caption.
def values : Reading
  | "zero" => some (.basic 0)
  | "one" => some (.basic 1)
  | "two" => some (.basic 2)
  | "seventh" => some (.basic 7)
  | "twenty" => some (.basic 20)
  | "ninety-nine" => some (.basic 99)
  | "hundred" | "hundredth" => some (.magnitude 100)
  | "million" => some (.magnitude 1000000)
  | _ => none

def dp (s : String) := branch .DP [head (leaf .D s)]
def timesMag (t : Tree) (m : String) := branch .DP [edge .Mod t,head (leaf .D m)]
def plusAnd (p : Phrase) (t : Tree) := branch p [edge .Marker (leaf .Coordinator "and"),head t]
def factor120 := coord [timesMag (dp "one") "hundred", dp "twenty"]
def last99 := plusAnd .DP (dp "ninety-nine")
def fig21 := coord [timesMag factor120 "million",timesMag (dp "two") "hundred",last99]
def ex5 := coord [million .Mod,plusAnd .AdjP (branch .AdjP [head (leaf .Adj "seventh")])]
set_option maxRecDepth 8192 in
theorem figure21_value : evaluate values .D fig21 = some 120000299 := by decide
example : noViolation fig21 := by decide
-- The printed (5) has a direct Head:Adj under the marked AdjP.
-- Keep that reading separate from the expanded projection in ex5.
def printed5 := coord [million .Mod,plusAnd .AdjP (leaf .Adj "seventh")]
example : evaluate values .Adj printed5 = some 2000007 := by decide
example : noViolation printed5 := by decide
example : evaluate values .D (coord [dp "one",plusAnd .DP (leaf .D "zero")]) = none := by decide
example : evaluate values .D (coord [dp "one",plusAnd .DP (leaf .D "hundred")]) = none := by decide
example : evaluate values .Adj (coord [dp "one",plusAnd .DP (leaf .Adj "seventh")]) = none := by decide
def ordinalMagnitude := branch .AdjP [edge .Mod (dp "two"),head (leaf .Adj "hundredth")]
example : factorMagnitude ordinalMagnitude := by decide
example : evaluate values .Adj ordinalMagnitude = some 200 := by decide
example : evaluate values .Adj ex5 = some 2000007 := by decide
example : evaluate values .D ex5 = none := by decide
example : evaluate values .N (branch .Nom [edge .Mod (dp "two"),head (leaf .N "million")]) =
    some 2000000 := by decide
example : evaluate values .D (million .Comp) = none := by decide
example : evaluate values .D (coord [last99, dp "one"]) = none := by decide
example : evaluate values .D (coord [dp "one",plusAnd .DP (dp "zero")]) = none := by decide
example : evaluate values .D (coord [dp "one",plusAnd .DP (dp "hundred")]) = none := by decide
example : evaluate values .D (coord [branch .AdjP [head (leaf .Adj "seventh")],dp "one"]) =
    none := by decide

-- §§2.5.4 and 5.3.1 (73). A marker wraps the second row.
def triple := Cat.nonce (.phrase .NP) (.phrase .NP) [.phrase .PP]
def objects (a b c : String) := Tree.node triple [edge .ObjInd (.triangle (ph .NP) a {}),
  edge .ObjDir (.triangle (ph .NP) b {}),edge .Mod (.triangle (ph .PP) c {})] {}
def ex73 := coord [objects "me" "one" "before",.node triple
  [edge .Marker (leaf .Coordinator "and"),head (objects "Jo" "two" "after")] {}]
def objRole (last : Fn) := Role.nonce ⟨.ObjInd,[]⟩ ⟨.ObjDir,[]⟩ [⟨last,[]⟩]
example : nonceCheck (objRole .Mod,ex73) = [] := by decide
example : nonceCheck (objRole .Comp,ex73) = [.error .nonceFunction] := by decide
example : hasError (.node triple [head (np "")] {}) .nonceShape := by decide
example : slotMatches ⟨.PredComp,[.Comp]⟩ [.PredComp,.Comp] := by decide
example : slotMatches ⟨.PredComp,[.Comp]⟩ [.Comp,.PredComp] = false := by decide
#print axioms factor_is_modifier
#print axioms marked_basic
#print axioms figure21_value
end Bank.ChapterTwo

namespace Bank.ChapterTwo
def flower (f : Fn) := branch .Nom [edge f (branch .Nom [head (leaf .N "flower")]),
  head (leaf .N "seller")]
example : attributive (flower .Mod) := by decide
example : attributive (flower .Comp) = false := by decide
example : adjunctDefault .undecided = none := by decide
example : adjunctDefault .address = some .Vocative := by decide
-- §2.3 and (89), (92)
example : matchesMorphology .Npro {text := some "out",correct := some "our",lemma := some "we"}
    ⟨"we",none,some "our"⟩ := by decide
example : matchesMorphology .V {text := some "microwaved",xpos := some "VBN"}
    ⟨"microwave",some "VBN",none⟩ = false := by decide
example : matchesMorphology .V {text := some "microwaved",lemma := some "microwave",xpos := some "VBN"}
    ⟨"microwave",some "VBN",none⟩ := by decide
-- Check the integrated paths alongside the individual rules.
example : noViolation ex73 := by decide
example : Tests.hasError (branch .VP [head (leaf .V "gave"),(objRole .Comp,ex73)]) .nonceFunction := by decide
example : noViolation ex5 := by decide
example : factorMagnitude (timesMag factor120 "million") := by decide
end Bank.ChapterTwo
