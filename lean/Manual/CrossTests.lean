import Manual.Source
import Manual.Chapter5Tests
namespace Bank.Cross
open Bank.Tests Bank.ChapterThree Bank.ChapterFour Bank.ChapterFive Bank.ChapterTwo Bank.Construction
def diagrams : List Tree := [ex23,ex24,ex25,ex26,ex27,cl "I" v28,cl "I" v29,ex30,ex31,
  cl "there" v32,cl "it" v33,ex34,ex35,passiveClause v36,passiveClause v37,ex38] ++
[ex39,ex40,doubleGap,ex42,ex43,ex44,ex46,ex47,ex48,npWith "a" n49,
    npWith "a" n50,ex51,ex52,ex53,ex54,ex57] ++
[ex58,ex59,ex60,ex61,ex62,ex63,ex64a,ex64b,ex65,ex66,ex67,ex68,
  ex69,ex70,ex71,ex72,c73,ex74,ex75,ex77,cl "I" ex78,ex79,cl "I" v80,ex81,ex82,
  ex83,ex84,ex85,ex86,range87 "–",cl "I" v88]
def faults (t : Tree) :=
  ((Projection.issues t).filter (·.2 != .hidden), Coord.issues t, Branching.issues t, Dependency.missingRelatives t)

-- Same lists as ChapterThree/Four/Five.diagrams. No assertion about
-- the internal structure of triangles, token tags or analyst decisions.
theorem visible : diagrams.length = 63 ∧
    diagrams.all (fun t => faults t == ([],[],[],[])) := by decide

def checkedWord (t : Tree) (path : Graph.Path) (c : Lex) (s : String) :=
  Manual.passes t {assessments := [⟨path,some [.lexical c s]⟩]}

def nounPhrase := branch .NP [head (nominal "test")]
example : checkedWord nounPhrase [0,0] .N "test" := by decide
example : !checkedWord (branch .VP [head nounPhrase]) [0,0,0] .N "test" := by decide
example : !checkedWord (branch .Nom [head (adj "red")]) [0,0] .Adj "red" := by decide
example : !checkedWord (branch .AdjP [head (leaf .Sdr "that")]) [0] .Sdr "that" := by decide
example : !checkedWord (branch .VP [head (pairC (adj "red") "or" (adj "blue"))])
    [0,0,0] .Adj "red" := by decide

-- A marked wrapper around a nested group preserves the outer restriction.
def nestedHead (c : Tree) := branch .VP [head (pairC (aux "can" []) "or" c)]
example : Projection.issues (nestedHead canWill) = [] := by decide
example : Projection.issues (nestedHead (pairC (adj "red") "and" (adj "blue"))) ≠ [] := by decide

-- Appendix A (97) with the shared complement expanded, compared
-- with (96), whose first coordinate and marked head are lexical.
def taggedVP (c : Lex) (s tag : String) := branch .VP
  [head (.word c {text := some s,xpos := some tag} {})]
def unaryPair := pairC (taggedVP .Vaux "can" "MD") "and" (taggedVP .Vaux "will" "MD")
def sharedTry (c : Tree) := branch .VP [head c,edge .Comp
  (branch .Clause [head (taggedVP .V "try" "VB")])]
def mixed96 := coord [leaf .Vaux "can",branch .VP
  [edge .Marker (leaf .Coordinator "and"),head (leaf .Vaux "will")]]
theorem unary97 : checkedWord (sharedTry unaryPair) [0,0,0] .Vaux "can" := by decide
example : Coord.issues (sharedTry mixed96) ≠ [] ∧
    Projection.issues (sharedTry mixed96) ≠ [] := by decide

def misplaced := branch .VP [head (leaf .V "gave"),
  (.nonce ⟨.Obj,[]⟩ ⟨.Comp,[]⟩ [],nounPhrase)]
example : Coord.issues misplaced = [([1],.nonceContext)] := by decide
#print axioms visible
#print axioms unary97
end Bank.Cross
