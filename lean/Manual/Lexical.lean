import Manual.Lexicon
import Manual.Misc
import Manual.Graph

namespace Bank.Lexical
open Graph Construction

-- §2.3, table p. 9. Tense is evidence for modals even though the
-- annotation has only MD. Other auxiliaries share the ordinary paradigm.
inductive Tense where
  | present | preterite
  deriving Repr, DecidableEq

inductive VerbForm where
  | plainPresent | thirdSingular | preterite | plain | gerundParticiple | pastParticiple
  deriving Repr, DecidableEq

inductive Form where
  | ordinary | cardinal | listMarker | modal (tense : Tense) | verb (v : VerbForm)
  deriving Repr, DecidableEq

def tag : Form → Option String
  | .ordinary => none
  | .cardinal => some "CD"
  | .listMarker => some "LS"
  | .modal _ => some "MD"
  | .verb .plainPresent => some "VBP"
  | .verb .thirdSingular => some "VBZ"
  | .verb .preterite => some "VBD"
  | .verb .plain => some "VB"
  | .verb .gerundParticiple => some "VBG"
  | .verb .pastParticiple => some "VBN"

def permitted (c : Lex) : Form → Bool
  | .modal _ => c == .Vaux
  | .verb _ => c == .V || c == .Vaux
  | _ => c != .V && c != .Vaux

structure Analysis where
  category : Lex
  lemma : String
  form : Form
  correction : Option String := none
  deriving Repr

def realizes (a : Analysis) (t : Tree) : Bool :=
  match t with
  | .word c w _ =>
    c == a.category && permitted c a.form && !a.lemma.isEmpty &&
    Misc.lemmaOK w a.lemma &&
    matchesMorphology c w ⟨a.lemma,tag a.form,a.correction⟩
  | _ => false

theorem explicit_lemma {a : Analysis} {c w i s} (ok : realizes a (.word c w i))
    (form : Misc.corrected w = some s) (diff : s ≠ a.lemma) : w.lemma = some a.lemma := by
  simp only [realizes,Bool.and_eq_true] at ok
  exact Misc.explicit_lemma w s a.lemma form ok.1.2 diff

theorem modal_encoding (t u : Tense) : tag (.modal t) = tag (.modal u) := rfl

theorem verb_injective (a b : VerbForm) (h : tag (.verb a) = tag (.verb b)) : a = b := by
  cases a <;> cases b <;> first | rfl | contradiction

inductive Recovered where
  | exactForm (f : Form) | modal
  deriving Repr, DecidableEq

def decode : Option String → Option Recovered
  | none => some (.exactForm .ordinary)
  | some "LS" => some (.exactForm .listMarker)
  | some "CD" => some (.exactForm .cardinal)
  | some "MD" => some .modal
  | some "VBP" => some (.exactForm (.verb .plainPresent))
  | some "VBZ" => some (.exactForm (.verb .thirdSingular))
  | some "VBD" => some (.exactForm (.verb .preterite))
  | some "VB" => some (.exactForm (.verb .plain))
  | some "VBG" => some (.exactForm (.verb .gerundParticiple))
  | some "VBN" => some (.exactForm (.verb .pastParticiple))
  | _ => none

def normalize : Form → Recovered
  | .modal _ => .modal
  | f => .exactForm f

theorem decode_tag (a : Form) : decode (tag a) = some (normalize a) := by
  cases a <;> try rfl
  case verb v => cases v <;> rfl

theorem tag_collision (a b : Form) (h : tag a = tag b) :
    a = b ∨ ∃ t u, a = .modal t ∧ b = .modal u := by
  have eq := congrArg decode h
  rw [decode_tag,decode_tag] at eq
  cases a <;> cases b <;> simp_all [normalize]

-- §§2.4–2.4.1. The dictionary supplies an entry, not a closed list
-- of all the words in the category. Match against the lexical lemma.
inductive SmallCategory where
  | preposition | coordinator | subordinator | determiner
  deriving Repr, DecidableEq

def category : SmallCategory → Lex
  | .preposition => .P
  | .coordinator => .Coordinator
  | .subordinator => .Sdr
  | .determiner => .D

def entry (k : SmallCategory) (lemma : String) : Tree → Bool
  | .word x w _ => x == category k && !lemma.isEmpty && Misc.lemmaOK w lemma
  | _ => false

-- §2.4.2. Keep the special readings of (1d-ii) distinct from (1d-i).
inductive Sense where
  | inventory | provided | once | ordinal | fraction
  deriving Repr, DecidableEq

def senseOK (x : Lex) (s : String) (sense : Sense) :=
  listed x s && sense == (match x with
    | .P => if s == "as soon as" then .once
            else if s == "as long as" || s == "so long as" then .provided else .inventory
    | .Adj => .ordinal
    | .N => .fraction
    | _ => .inventory)

def item (sense : Sense) : Tree → Bool
  | .word x w _ => (Misc.corrected w).any (fun s => senseOK x s.toLower sense)
  | _ => false

theorem sense_unique {x s a b} (ha : senseOK x s a) (hb : senseOK x s b) : a = b := by
  simp [senseOK] at ha hb
  exact ha.2.trans hb.2.symm



-- §§2.2.1–2.2.2. Select the lexical head. Walk outward through
-- successive Nom or VP layers. An intervening non-head ends the chain.
inductive Endpoint where
  | np | clause | nominalModifier | standalone
  deriving Repr, DecidableEq

def climb (low : Phrase) : List Frame → Option Endpoint
  | [] => none
  | f::fs =>
    if f.tree.cat != ph low then none
    else match f.incoming, fs with
    | none, [] => some .standalone
    | some (.simple .Mod), g::_ =>
      if g.tree.cat == ph .Nom then some .nominalModifier else none
    | some (.simple .Head), g::gs =>
      if low == .Nom && g.tree.cat == ph .NP then some .np
      else if low == .VP && clause g.tree then some .clause
      else climb low (g::gs)
    | _,_ => none

def endpoint (x : Position) : Option Endpoint := do
  guard (x.incoming == some (.simple .Head))
  let .one (.lex c) := x.tree.cat | none
  let low ← projects c
  guard (low == .Nom || low == .VP)
  climb low x.ancestors

def projectedAt (x : Position) : Bool :=
  match x.tree.cat,x.incoming,x.ancestors with
  | .one (.lex c),some r,p::_ => projected c r p.tree.cat
  | _,_,_ => false

-- §2.4.3. Contrast ordinary NP names with flat lexical and
-- Compounding structures at the head of the chosen NP. An embedded
-- name in a modifier need not itself have ordinary NP structure.
def ordinaryHead : Tree → Bool
  | .word c .. => c == .N || c == .Npro
  | .node (.one (.phrase p)) es _ =>
    (p == .NP || p == .Nom) && ordinaryEdges es
  | _ => false
where
  ordinaryEdges : List (Role × Tree) → Bool
    | [] => false
    | (r,t)::es => if r == .simple .Head then ordinaryHead t else ordinaryEdges es

def ordinaryName (t : Tree) := t.cat == ph .NP && ordinaryHead t && noViolation t

-- Disjoint sources can include an NP, as in (4). A single ordinary
-- NP is not a zero-derived title. Exclude gaps as source constituents.
def sourcesOK (cs : List Cat) : Bool :=
  !cs.isEmpty && cs != [ph .NP] && !cs.contains (.one .gap)

#print axioms tag_collision
#print axioms explicit_lemma
#print axioms sense_unique
end Bank.Lexical
