import Manual.Surface
import Manual.Format
import Manual.Graph
import Manual.Misc

namespace Bank.Document
open Bank.Format Graph

-- Appendix B. Keep the original headers in Record, including extra fields.
def field (s : String) : Option (String × String) := do
  guard (s.startsWith "# ")
  let k::v::vs := (s.drop 2).toString.splitOn " = " | none
  guard (!k.isEmpty && !k.toList.any Char.isWhitespace)
  return (k,String.intercalate " = " (v::vs))

structure Header where
  id : String
  number : Nat
  text : String
  sent : String
  deriving Repr, DecidableEq

def decode (hs : List String) : Except String Header := do
  let some fields := hs.mapM field | throw "expected # key = value"
  let keys := fields.map Prod.fst
  unless keys.eraseDups.length == keys.length do throw "duplicate header key"
  let get := fun k => match fields.lookup k with
    | some v => if v.trimAscii.isEmpty then Except.error ("empty " ++ k) else .ok v
    | none => .error ("missing " ++ k)
  let id ← get "sent_id"
  let some n := (← get "sent_num").toNat? | throw "invalid sent_num"
  return ⟨id,n,← get "text",← get "sent"⟩

-- Like the reference reader's default yield, use the original :t,
-- skipping lexical insertions and retaining original misspellings.
def terminals (t : Tree) : List String :=
  (positions t).filterMap fun p => match p.tree with
    | .word _ w _ => w.text
    | .gap _ => some "--"
    | _ => none

def words (s : String) := (s.split Char.isWhitespace).toList.map String.Slice.toString |>.filter (!·.isEmpty)
def agrees (h : Header) (t : Tree) :=
  words h.sent == (terminals t).flatMap words

def verbMissing (p : Position) := match p.tree with
  | .word x w _ => (x == Lex.V || x == Lex.Vaux) && w.xpos.isNone
  | _ => false

-- A file excerpt can start at any number. Require increasing order
-- without silently renumbering excerpts or assuming contiguity.
def ordered : List Header → Bool
  | [] => true
  | h::hs => hs.all (fun k => h.id != k.id && h.number < k.number) && ordered hs

theorem distinct_order (h : Header) (hs : List Header) (ok : ordered (h::hs))
    (k : Header) (mem : k ∈ hs) : h.id ≠ k.id ∧ h.number < k.number := by
  simp only [ordered, Bool.and_eq_true, List.all_eq_true] at ok
  have a := ok.1 k mem
  simpa using a

def checked (r : Record) : Except String Header := do
  let h ← decode r.headers
  unless agrees h r.tree do throw (h.id ++ " inconsistent sent")
  unless (Surface.malformed r.tree).isEmpty do throw (h.id ++ " invalid token or subtokens")
  unless Surface.agrees h.text r.tree do throw (h.id ++ " inconsistent text")
  return h

theorem checked_fields {r h} (ok : checked r = .ok h) :
    decode r.headers = .ok h ∧
    words h.sent = (terminals r.tree).flatMap words ∧
    Surface.malformed r.tree = [] ∧ Surface.agrees h.text r.tree := by
  unfold checked at ok
  cases e : decode r.headers with
  | error _ => rw [e] at ok; contradiction
  | ok d =>
    rw [e] at ok
    by_cases s : agrees d r.tree
    · by_cases m : (Surface.malformed r.tree).isEmpty
      · by_cases t : Surface.agrees d.text r.tree
        · simp [s,m,t,bind,Except.bind,pure,Except.pure] at ok
          subst h
          exact ⟨rfl,beq_iff_eq.mp s,List.isEmpty_iff.mp m,t⟩
        · simp [s,m,t,bind,Except.bind,pure,Except.pure] at ok
      · simp [s,m,bind,Except.bind,pure,Except.pure] at ok
    · simp [s,bind,Except.bind] at ok

#print axioms checked_fields

def validate (rs : List Record) : Except String (List Header) := do
  if rs.isEmpty then throw "empty document"
  let hs ← rs.mapM checked
  unless ordered hs do throw "repeated sent_id or out-of-order sent_num"
  return hs

end Bank.Document
