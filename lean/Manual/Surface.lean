import Manual.Graph
import Manual.Misc

/-! Appendix B.1 and §6.3.4. Check what can be recovered without
an external copy of the untokenized source. Spacing and capitalization
are checked separately against independent evidence in Source. -/
namespace Bank.Surface
open Graph Construction

def compact (s : String) := String.ofList (s.toList.filter (!·.isWhitespace))
def folded (s : String) := (compact s).toLower
def piece : Segment → String
  | .token s | .punct s => s

def segmentation (w : Token) :=
  w.subtokens.isEmpty || (w.text.any fun original =>
    w.subtokens.length ≥ 2 && w.subtokens.all (fun s => !(compact (piece s)).isEmpty) &&
    compact (String.join (w.subtokens.map piece)) == compact original)

theorem reassemble {w : Token} (ok : segmentation w) (split : w.subtokens ≠ []) :
    ∃ original, w.text = some original ∧ w.subtokens.length ≥ 2 ∧
      compact (String.join (w.subtokens.map piece)) = compact original := by
  cases e : w.text with
  | none => simp [segmentation,split,e] at ok
  | some s =>
    simp [segmentation,split,e] at ok
    exact ⟨s,rfl,ok.1.1,ok.2⟩

def tokenOK (w : Token) :=
  w.text.all (fun s => !(compact s).isEmpty) && segmentation w &&
  (w.subtokens.isEmpty || w.subtokens.any fun
    | .token _ => true
    | .punct _ => false)

def malformed (t : Tree) := (positions t).filterMap fun x => match x.tree with
  | .word _ w _ => if tokenOK w then none else some x.path
  | _ => none

-- Only a currency N heading Nom in a quantity NP may appear
-- before its amount in the source. Include common prefixed forms.
def currencySign (s : String) := s.toList.getLast?.any fun c =>
  ['$', '¢', '£', '¤', '¥', '֏', '؋', '৳', '฿', '៛', '￥', '＄'].contains c ||
    (0x20A0 ≤ c.toNat && c.toNat ≤ 0x20CF)

def currencyHead (t : Tree) : Option String := do
  guard (t.cat == ph .Nom)
  let [(.simple .Head,.word .N w _)] := daughters t | none
  let s ← w.text
  guard (currencySign s)
  return s

-- Insert a prefix currency symbol at a token boundary inside Det.
-- Include the unreordered form for source orthographies with suffixes.
def prefixes (s : String) : List String → List (List String)
  | [] => []
  | a::as => (s::a::as) :: (prefixes s as).map (a::·)

mutual
def spellings : Tree → List (List String)
  | .word _ w _ => [Misc.original [w]]
  | .gap _ => [[]]
  | .triangle .. => []
  | .node c es _ =>
    let raw := combinations es
    if c != ph .NP then raw else
      match es with
      | [(.simple .Det,d),(.simple .Head,n)] =>
        match currencyHead n, Misc.tokens n with
        | some s,some [w] => raw ++ (spellings d).flatMap fun ds =>
          (prefixes s ds).map (fun xs => w.before ++ xs ++ w.after)
        | _,_ => raw
      | _ => raw

def combinations : List (Role × Tree) → List (List String)
  | [] => [[]]
  | (_,t)::es =>
    let rest := combinations es
    (spellings t).flatMap (fun xs => rest.map (xs ++ ·))
end

def agrees (text : String) (t : Tree) :=
  (spellings t).any (fun xs => folded (String.join xs) == folded text)

theorem spelled {text t} (ok : agrees text t) :
    ∃ xs ∈ spellings t, folded (String.join xs) = folded text := by
  simpa [agrees] using ok

#print axioms reassemble
#print axioms spelled
end Bank.Surface
