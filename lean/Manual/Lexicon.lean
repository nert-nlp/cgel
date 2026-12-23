import Manual.Core
/-! Chapter 2 of CGELBank v1.2. Call these construction-specific checks
after identifying the intended lexical reading. A surface match alone
cannot establish that the expression is one lexeme. -/
namespace Bank

def tens := ["twenty","thirty","forty","fifty","sixty","seventy","eighty","ninety"]
def units := ["one","two","three","four","five","six","seven","eight","nine"]
def ordinals := ["first","second","third","fourth","fifth","sixth","seventh","eighth","ninth"]

def series (xs : List String) (s : String) : Bool :=
  tens.any fun a => xs.any fun b => s == a ++ " " ++ b

-- §2.4.2 (1), canonical spellings. No inference of the relevant senses
-- of as long as, as soon as, so long as, or of ordinal versus fraction.
def listed (x : Lex) (s : String) : Bool :=
  match x with
  | .D => ["a certain","a few","a great many","a little","many a","no one"].contains s ||
      series units s
  | .Adj | .N => series ordinals s
  | .P => ["as for","as from","as if","as of","as per","as though","as to",
      "in case","in charge","in front","in order","in spite","in view","no matter",
      "on board","on purpose","on to","on top","à la","as long as","as soon as",
      "so long as"].contains s
  | .Sdr => ["whether or not","whether or no"].contains s
  | .Coordinator => ["as well as","rather than"].contains s
  | _ => false

def complexLexeme : Tree → Bool
  | .word x w _ => ((w.correct.orElse fun _ => w.text).map (listed x)).getD false
  | _ => false

namespace Numeral
-- §2.4.4. A lexicon supplies the numerical reading. The checker
-- inspects the actual categories, functions, order and bracketing.
inductive UnitKind where
  | basic (value : Fin 100)
  | magnitude (value : Nat)
  deriving Repr, DecidableEq

abbrev Reading := String → Option UnitKind

structure Value where
  n : Nat
  last : Lex
  basic : Bool
  marked : Bool := false
  deriving Repr, DecidableEq

inductive Part where
  | atom (x : Lex) (u : UnitKind)
  | marker
  | group (v : Value)
  | invalid
  deriving Repr, DecidableEq

def numericCat (c : Cat) (x : Lex) : Bool :=
  (x == .D || x == .Adj || x == .N) && projects x == some (match c with
    | .one (.phrase p) => p
    | _ => .IntP)

def atomic (c : Cat) (x : Lex) (u : UnitKind) : Part :=
  if !numericCat c x then .invalid else
    match u with
    | .basic k => .group ⟨k.val,x,true,false⟩
    | .magnitude n => if n >= 100 then .group ⟨n,x,false,false⟩ else .invalid

def mark (v : Value) : Part :=
  if v.basic && v.n >= 1 && v.n <= 99 && !v.marked then .group {v with marked := true}
  else .invalid

def additions : List (Role × Part) → Option Value
  | [(.simple .Coordinate,.group v)] => some v
  | (.simple .Coordinate,.group v)::w::ws => do
    guard (v.last == .D && !v.marked)
    let rest ← additions (w::ws)
    return {rest with n := v.n + rest.n, basic := false, marked := false}
  | _ => none

def reduce (c : Cat) (xs : List (Role × Part)) : Part :=
  if c == .one .coordination then
    if xs.length < 2 then .invalid else
      match additions xs with
      | some v => .group v
      | none => .invalid
  else match xs with
    | [(.simple .Head,.atom x u)] => atomic c x u
    | [(.simple .Mod,.group v),(.simple .Head,.atom x (.magnitude n))] =>
      if numericCat c x && v.last == .D && !v.marked && n >= 100 then
        .group ⟨v.n * n,x,false,false⟩
      else .invalid
    -- (5) has Marker:Coordinator and Head:Adj directly under AdjP.
    -- The marked coordinate itself projects the lexical head.
    | [(.simple .Marker,.marker),(.simple .Head,.atom x u)] =>
      match atomic c x u with
      | .group v => mark v
      | _ => .invalid
    | [(.simple .Marker,.marker),(.simple .Head,.group v)] =>
      if numericCat c v.last then mark v else .invalid
    | _ => .invalid

mutual
def readPart (lookup : Reading) : Tree → Part
  | .word x w _ =>
    match w.correct.orElse (fun _ => w.text) with
    | none => .invalid
    | some s =>
      if x == .Coordinator && s == "and" then .marker
      else match lookup s with
        | some u => .atom x u
        | none => .invalid
  | .node c es _ => reduce c (readParts lookup es)
  | _ => .invalid
def readParts (lookup : Reading) : List (Role × Tree) → List (Role × Part)
  | [] => []
  | (r,t)::xs => (r,readPart lookup t)::readParts lookup xs
end

/-- Supply D for determiner and the two numeral fusion uses, Adj for
ordinals, N for a nominal use. Input is the numeral itself. -/
def evaluate (lookup : Reading) (expected : Lex) (t : Tree) : Option Nat :=
  match readPart lookup t with
  | .group v => if v.last == expected && !v.marked then some v.n else none
  | _ => none

theorem marked_basic {v w : Value} (h : mark v = .group w) :
    v.basic = true ∧ 1 ≤ v.n ∧ v.n ≤ 99 := by
  unfold mark at h
  split at h
  · rename_i ok
    simp at ok
    exact ⟨ok.1.1.1,ok.1.1.2,ok.1.2⟩
  · contradiction

theorem factor_is_modifier {c : Cat} {r : Role} {v w : Value} {x : Lex} {n : Nat}
    (h : reduce c [(r,.group v),(.simple .Head,.atom x (.magnitude n))] = .group w) :
    r = .simple .Mod ∧ v.last = .D ∧ w.n = v.n * n := by
  unfold reduce at h
  split at h
  · cases r with
    | simple f => cases f <;> simp [additions] at h
    | nonce a b m => simp [additions] at h
  · cases r with
    | nonce a b m => contradiction
    | simple f =>
      cases f <;> try contradiction
      simp at h
      split at h
      · rename_i ok
        simp at ok h
        subst w
        exact ⟨rfl,ok.1.1.2,rfl⟩
      · contradiction
end Numeral
end Bank

namespace Bank
-- §2.3. Use only with lexical evidence supplied independently.
-- Absent fields on the illustrations are not evidence about verb forms.
structure MorphEvidence where
  lemma : String
  xpos : Option String
  spelling : Option String := none
  deriving Repr

def matchesMorphology (x : Lex) (w : Token) (e : MorphEvidence) : Bool :=
  let form := w.correct.orElse fun _ => w.text
  tokenChecks x w == [] && w.correct == e.spelling && w.xpos == e.xpos &&
    (w.lemma.orElse fun _ => form) == some e.lemma &&
    (if x == .V || x == .Vaux then w.xpos.isSome else true)

-- §2.5.1. This supplies a default, not a diagnostic based on punctuation.
inductive AdjunctReading where
  | integrated | addendum | address | undecided
  deriving Repr, DecidableEq

def adjunctDefault : AdjunctReading → Option Fn
  | .integrated => some .Mod
  | .addendum => some .Supplement
  | .address => some .Vocative
  | .undecided => none

-- §2.5.2. Apply only to identified attributive dependents of the
-- flower seller type. Position alone cannot identify that construction.
def attributive (t : Tree) : Bool :=
  match t with
  | .node (.one (.phrase .Nom)) es _ =>
    match core es with
    | [(.simple .Mod,_),(r,_)] => isHead r
    | _ => false
  | _ => false

theorem attributive_not_comp (t h : Tree) :
    attributive (branch .Nom [edge .Comp t,head h]) = false := by rfl
end Bank
