import Manual.Format
import Manual.Graph

/-! §§2.2 and 2.5. The taxonomy includes superordinate descriptions
which are not additional strings in the file format. -/
namespace Bank.Taxonomy

def family : Lex → Lex
  | .Vaux => .V
  | .Npro => .N
  | c => c

def phraseFamily : Phrase → Phrase
  | .ClauseRel => .Clause
  | .PPstrand => .PP
  | c => c

def higher : Phrase → Option Phrase
  | .Nom => some .NP
  | .VP => some .Clause
  | _ => none

theorem lexical_projection (x : Lex) : projects (family x) = projects x := by
  cases x <;> rfl

theorem two_levels (x : Lex) : (projects x).bind higher = some .NP ↔ family x = .N := by
  cases x <;> decide

theorem clause_levels (x : Lex) : (projects x).bind higher = some .Clause ↔ family x = .V := by
  cases x <;> decide

-- Figure 2.2. Paths give the ancestors of each function. A general
-- label (e.g. Obj) can itself name a parent of more specific labels.
inductive Class where
  | dependent | adjunct | complement | external | internal | extranuclear
  | extraposed | object | supplement | fused | head | nonce
  deriving Repr, DecidableEq

def classes : Role → List Class
  | .nonce .. => [.dependent,.nonce]
  | .simple f => match f with
    | .Head => [.head]
    | .DetHead | .ModHead | .MarkerHead | .HeadPrenucleus => [.fused]
    | .Mod => [.dependent,.adjunct]
    | .Supplement | .Vocative => [.dependent,.adjunct,.supplement]
    | .Coordinate | .Compounding | .Flat | .Marker | .Det => [.dependent]
    | .Comp | .CompInd => [.dependent,.complement]
    | .Subj => [.dependent,.complement,.external]
    | .Prenucleus | .Postnucleus => [.dependent,.complement,.external,.extranuclear]
    | .Particle | .DisplacedSubj | .PredComp => [.dependent,.complement,.internal]
    | .Obj | .ObjInd | .ObjDir => [.dependent,.complement,.internal,.object]
    | .ExtraposedObj | .ExtraposedSubj => [.dependent,.complement,.internal,.extraposed]

-- §3.1.4 fn. 4 includes the unspecialized Comp in the VP test.
theorem vp_internal (f : Fn) :
    internal (.simple f) ↔ f = .Comp ∨
    (.internal ∈ classes (.simple f) ∧ .extraposed ∉ classes (.simple f)) := by
  cases f <;> decide

theorem peripheral (f : Fn) : isSupplement (.simple f) ↔
    .supplement ∈ classes (.simple f) := by cases f <;> decide

theorem fused (f : Fn) : (Graph.splitRole (.simple f)).2.isSome ↔
    .fused ∈ classes (.simple f) := by cases f <;> decide

inductive CGELHead where
  | head | predicate | predicator
  deriving Repr, DecidableEq

def bankHead : CGELHead → Fn
  | .head | .predicate | .predicator => .Head

theorem shared_label (f g : CGELHead) : bankHead f = bankHead g := by
  cases f <;> cases g <;> rfl

-- Exhaustive label checks, including the four fusions and subcategories.
theorem fn_roundtrip (f : Fn) :
    Bank.Format.functions.lookup (Bank.Format.roleName (.simple f)) = some f := by
  cases f <;> decide

theorem atom_roundtrip (a : Atom) :
    Bank.Format.atoms.lookup (Bank.Format.catName (.one a)) = some a := by
  cases a with
  | lex x => cases x <;> decide
  | phrase p => cases p <;> decide
  | coordination | gap => decide

#guard Bank.Format.functions.all (fun (s,f) => Bank.Format.parseRole s == some (.simple f))
#guard Bank.Format.atoms.all (fun (s,a) => Bank.Format.parseCat s == some (.one a))
#guard (Bank.Format.parseRole "Predicate").isNone && (Bank.Format.parseRole "Predicator").isNone
#guard (Bank.Format.parseRole "Adjunct").isNone && (Bank.Format.parseRole "Internal").isNone
#print axioms fn_roundtrip
#print axioms atom_roundtrip
#print axioms vp_internal
end Bank.Taxonomy
