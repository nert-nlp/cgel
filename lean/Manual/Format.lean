import Manual.Core
import Std.Internal.Parsec.String

/-! CGELBank v1.2, Appendix B. Typed primary trees only.
Header lines stay ordered, including additional metadata. Checking
grammatical conventions is a separate operation from reading a tree. -/
namespace Bank.Format

structure Record where
  headers : List String
  tree : Tree
  deriving Repr

def atoms : List (String × Atom) := [
  ("N",.lex .N),("N_pro",.lex .Npro),("V",.lex .V),("V_aux",.lex .Vaux),
  ("P",.lex .P),("D",.lex .D),("Adj",.lex .Adj),("Adv",.lex .Adv),
  ("Sdr",.lex .Sdr),("Coordinator",.lex .Coordinator),("Int",.lex .Int),
  ("Nom",.phrase .Nom),("NP",.phrase .NP),("VP",.phrase .VP),
  ("Clause",.phrase .Clause),("Clause_rel",.phrase .ClauseRel),
  ("AdjP",.phrase .AdjP),("AdvP",.phrase .AdvP),("PP",.phrase .PP),
  ("PP_strand",.phrase .PPstrand),("DP",.phrase .DP),("IntP",.phrase .IntP),
  ("Coordination",.coordination),("GAP",.gap)]

def functions : List (String × Fn) := [
  ("Head",.Head),("Mod",.Mod),("Supplement",.Supplement),("Vocative",.Vocative),
  ("Coordinate",.Coordinate),("Flat",.Flat),("Compounding",.Compounding),
  ("Marker",.Marker),("Det",.Det),("Comp",.Comp),("Comp_ind",.CompInd),
  ("Subj",.Subj),("Postnucleus",.Postnucleus),("Prenucleus",.Prenucleus),
  ("Particle",.Particle),("Obj",.Obj),("Obj_ind",.ObjInd),("Obj_dir",.ObjDir),
  ("ExtraposedObj",.ExtraposedObj),("ExtraposedSubj",.ExtraposedSubj),
  ("DisplacedSubj",.DisplacedSubj),("PredComp",.PredComp),
  ("Head-Prenucleus",.HeadPrenucleus),("Marker-Head",.MarkerHead),
  ("Mod-Head",.ModHead),("Det-Head",.DetHead)]

def parseCat (s : String) : Option Cat := do
  match ← (s.splitOn "+").mapM (fun x => atoms.lookup x) with
  | [a] => return .one a
  | a::b::xs => return .nonce a b xs
  | _ => none

def parseSlot (s : String) : Option Slot := do
  let f::fs ← (s.splitOn "/").mapM (fun x => functions.lookup x) | none
  return ⟨f,fs⟩

def parseRole (s : String) : Option Role := do
  match ← (s.splitOn "+").mapM parseSlot with
  | [⟨f,[]⟩] => return .simple f
  | a::b::xs => return .nonce a b xs
  | _ => none

def nameOf [BEq α] (table : List (String × α)) (x : α) : String :=
  ((table.find? (fun p => p.2 == x)).map Prod.fst).getD "?"

def catName : Cat → String
  | .one a => nameOf atoms a
  | .nonce a b xs => String.intercalate "+" ((a::b::xs).map (nameOf atoms))

def slotName (s : Slot) : String :=
  String.intercalate "/" ((s.first::s.alternatives).map (nameOf functions))

def roleName : Role → String
  | .simple f => nameOf functions f
  | .nonce a b xs => String.intercalate "+" ((a::b::xs).map slotName)

namespace Read
open Std.Internal.Parsec Std.Internal.Parsec.String

def bare (c : Char) : Bool := !c.isWhitespace && !['(',')',':','"','#'].contains c

def label (slash : Bool) : Parser String := do
  let a ← many1 (satisfy (fun c => bare c && (slash || c != '/')))
  ws
  return String.ofList a.toList

def quoted : Parser String := do
  skipChar '"'
  let a ← many (do
    let c ← satisfy (fun c => c != '"' && c != '\n' && c != '\r')
    if c != '\\' then return c
    let d ← any
    if d == '"' || d == '\\' then return d
    fail "invalid escape")
  skipChar '"'
  ws
  return String.ofList a.toList

def header : Parser String := do
  skipChar '#'
  let a ← many (satisfy (fun c => c != '\n' && c != '\r'))
  ws
  return "#" ++ String.ofList a.toList

structure Fields where
  info : Info
  w : Token := {text := none}
  features : Bool := false

def add (a : Fields) (k v : String) : Parser Fields := do
  let w := a.w
  let put := fun (u : Token) => {a with w := u, features := true}
  match k with
  | "note" => if a.info.note.isSome then fail "duplicate note"
              else return {a with info.note := some v}
  | "p" => if w.text.isSome then return put {w with after := w.after ++ [v]}
           else return put {w with before := w.before ++ [v]}
  | "subt" => return put {w with subtokens := w.subtokens ++ [.token v]}
  | "subp" => return put {w with subtokens := w.subtokens ++ [.punct v]}
  | "t" => if w.text.isSome || v.isEmpty then fail "duplicate or empty token"
           else return put {w with text := some v}
  | "correct" => if w.correct.isSome then fail "duplicate correction"
                 else return put {w with correct := some v}
  | "l" => if w.lemma.isSome then fail "duplicate lemma" else return put {w with lemma := some v}
  | "xpos" => if w.xpos.isSome then fail "duplicate xpos" else return put {w with xpos := some v}
  | _ => fail ("unknown feature :" ++ k)

def finish (c : Cat) (a : Fields) (es : List Edge) : Parser Tree := do
  if a.features then
    let .one (.lex x) := c | fail "token fields on nonlexical node"
    unless es.isEmpty do fail "token with daughters"
    unless a.w.text.isSome || (a.w.correct.getD "") != "" do fail "missing token or insertion"
    return .word x a.w a.info
  if c == .one .gap then
    unless es.isEmpty do fail "GAP with daughters"
    return .gap a.info
  if es.isEmpty then fail "empty constituent"
  return .node c es a.info

def tree : Nat → Parser Tree
  | 0 => fail "tree depth exceeds input length"
  | fuel+1 => do
    skipChar '('
    ws
    let first ← label false
    let (idx,s) ← if (← peek?) == some '/' then do
        skipChar '/'
        ws
        pure (some first, ← label false)
      else pure (none, first)
    let some c := parseCat s | fail ("unknown category " ++ s)
    let mut a : Fields := {info := {idx := idx}}
    let mut es := []
    while (← peek?) == some ':' do
      skipChar ':'
      let k ← label true
      if (← peek?) == some '(' then
        let some f := parseRole k | fail ("unknown function :" ++ k)
        es := (f, ← tree fuel)::es
      else
        a ← add a k (← quoted)
    skipChar ')'
    ws
    finish c a es.reverse

def record (fuel : Nat) : Parser Record := do
  let hs ← many header
  return ⟨hs.toList, ← tree fuel⟩

def file (fuel : Nat) : Parser (List Record) := do
  ws
  let rs ← many1 (record fuel)
  eof
  return rs.toList

end Read
def read (s : String) := (Read.file (s.utf8ByteSize + 1)).run s

def quote (s : String) : String :=
  "\"" ++ ((s.replace "\\" "\\\\").replace "\"" "\\\"") ++ "\""

def attr (k v : String) := " :" ++ k ++ " " ++ quote v
def opt (k : String) (v : Option String) := (v.map (attr k)).getD ""
def punct (xs : List String) := String.join (xs.map (attr "p"))

def features (w : Token) :=
  punct w.before ++ opt "t" w.text ++ opt "correct" w.correct ++ opt "l" w.lemma ++
  opt "xpos" w.xpos ++ String.join (w.subtokens.map fun
    | .token s => attr "subt" s
    | .punct s => attr "subp" s) ++ punct w.after

def start (c : Cat) (i : Info) :=
  "(" ++ (i.idx.map (· ++ " / ")).getD "" ++ catName c

mutual
def render (indent : String) : Tree → Except String String
  | .triangle .. => .error "diagram triangle has no raw annotation"
  | .gap i => .ok (start (.one .gap) i ++ opt "note" i.note ++ ")")
  | .word x w i => .ok (start (.one (.lex x)) i ++ features w ++ opt "note" i.note ++ ")")
  | .node c es i => do
    return start c i ++ opt "note" i.note ++ (← renderEdges (indent ++ "    ") es) ++ ")"
def renderEdges (indent : String) : List (Role × Tree) → Except String String
  | [] => .ok ""
  | (r,t)::es => do
    return "\n" ++ indent ++ ":" ++ roleName r ++ " " ++ (← render indent t) ++
      (← renderEdges indent es)
end

def canonical (rs : List Record) : Except String String := do
  let blocks ← rs.mapM fun r => do
    return String.intercalate "\n" (r.headers ++ [← render "" r.tree])
  return String.intercalate "\n\n" blocks ++ "\n"

-- Compare the typed trees independently of formatting. No stringified
-- tree or hash serves as the equality witness.
mutual
def same : Tree → Tree → Bool
  | .word x w i, .word y u j => decide (x = y ∧ w = u ∧ i = j)
  | .gap i, .gap j => decide (i = j)
  | .triangle c s i, .triangle d r j => decide (c = d ∧ s = r ∧ i = j)
  | .node c es i, .node d fs j => decide (c = d ∧ i = j) && sameEdges es fs
  | _,_ => false
def sameEdges : List (Role × Tree) → List (Role × Tree) → Bool
  | [],[] => true
  | (r,t)::es,(s,u)::fs => decide (r = s) && same t u && sameEdges es fs
  | _,_ => false
end

mutual
theorem same_sound (t u : Tree) (h : same t u) : t = u := by
  cases t <;> cases u <;> simp [same] at h ⊢
  · exact h
  · exact h
  · exact ⟨h.1.1,sameEdges_sound _ _ h.2,h.1.2⟩
  · exact h
theorem sameEdges_sound (xs ys : List (Role × Tree)) (h : sameEdges xs ys) : xs = ys := by
  match xs,ys with
  | [],[] => rfl
  | (r,t)::es,(s,u)::fs =>
    simp [sameEdges] at h
    rw [h.1.1,same_sound t u h.1.2,sameEdges_sound es fs h.2]
  | [],_::_ | _::_,[] => contradiction
end

def sameFile : List Record → List Record → Bool
  | [],[] => true
  | r::rs,s::ss => decide (r.headers = s.headers) && same r.tree s.tree && sameFile rs ss
  | _,_ => false

theorem sameFile_sound (xs ys : List Record) (h : sameFile xs ys) : xs = ys := by
  match xs,ys with
  | [],[] => rfl
  | ⟨hs,t⟩::rs,⟨ks,u⟩::ss =>
    simp [sameFile] at h
    rw [h.1.1,same_sound t u h.1.2,sameFile_sound rs ss h.2]
  | [],_::_ | _::_,[] => contradiction

/-- Fail closed on anything that cannot be encoded without loss. -/
def write (rs : List Record) : Except String String :=
  match canonical rs with
  | .error e => .error e
  | .ok s => match read s with
    | .error e => .error e
    | .ok out => if sameFile out rs then .ok s else .error "annotation changed during serialization"

theorem read_write (rs : List Record) (s : String) (h : write rs = .ok s) :
    read s = .ok rs := by
  unfold write at h
  split at h
  · contradiction
  · split at h
    · contradiction
    · rename_i out parsed
      split at h
      · rename_i eq
        cases h
        rw [parsed, sameFile_sound out rs eq]
      · contradiction
theorem write_unique {xs ys : List Record} {s : String}
    (hx : write xs = .ok s) (hy : write ys = .ok s) : xs = ys := by
  exact Except.ok.inj ((read_write xs s hx).symm.trans (read_write ys s hy))

#print axioms read_write
#print axioms write_unique
end Bank.Format
