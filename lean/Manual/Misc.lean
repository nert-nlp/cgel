import Manual.Coordination

/-! CGELBank v1.2, chapter 6, pp. 69–73. All reading-specific
predicates take the annotator's decision as input. No ellipsis tags or
new §6.4 proposals are added to the primary tree. -/
namespace Bank.Misc
open Construction

/-- §§6.1.2–7, 9. Given a visible host and the omitted functions,
exclude placeholders in those positions. Independent dependencies
elsewhere remain eligible. A hidden host cannot establish absence. -/
def omitted (host : Tree) (roles : List Fn) : Bool :=
  !roles.isEmpty && roles.all (Gaps.noGapAt host)

/-- Stronger than the no-GAP check. Use only if the entire function
is absent at this level, not for a repeated modifier or shared head. -/
def absent (host : Tree) (f : Fn) : Bool :=
  match host with
  | .node _ es _ => !es.any (roleIs f)
  | _ => false

theorem absent_no_gap (host : Tree) (f : Fn) (h : absent host f) :
    Gaps.noGapAt host f := by
  cases host <;> simp [absent,Gaps.noGapAt] at h ⊢
  grind

def strandedAux (t : Tree) : Bool :=
  t.cat == ph .VP && match daughters t with
  | [(.simple .Head,.word .Vaux ..)] => true
  | _ => false

-- §6.1.1 specifies the fused function but does not draw its parent.
def strandedTo (e : Edge) : Bool :=
  roleIs .MarkerHead e && e.2.cat == .one (.lex .Sdr) && markerHeadOK e.2

def subjectEllipsis (t : Tree) : Bool :=
  t.cat == ph .VP && !has .Subj t && has .Head t

/-- Identify the actual remnant, as opposed to a clause containing it.
The expected phrase category is supplied for the reading at hand. -/
def remnant (p : Phrase) (t : Tree) : Bool :=
  p != .Clause && p != .ClauseRel && t.cat == ph p

def reducedComplement (v : Tree) (p : Phrase) : Bool :=
  v.cat == ph .VP && (daughters v).any fun e => roleIs .Comp e && remnant p e.2

theorem stranded_no_complement {t : Tree} (ok : strandedAux t) :
    has .Comp t = false := by
  unfold strandedAux at ok
  split at ok
  · rename_i _ _ eq
    unfold has
    rw [eq]
    rfl
  · simp at ok

-- §6.2: classify the encoding, preserving absent versus empty strings.
inductive Edit where
  | unchanged | inserted | deleted | replaced | invalid
  deriving Repr, DecidableEq

def edit (w : Token) : Edit :=
  match w.text,w.correct with
  | none,none | none,some "" | some "",_ => .invalid
  | none,some _ => .inserted
  | some _,none => .unchanged
  | some _,some "" => .deleted
  | some _,some _ => .replaced

def corrected (w : Token) : Option String :=
  match edit w with
  | .deleted | .invalid => none
  | .unchanged => w.text
  | .replaced | .inserted => w.correct

/-- An independently supplied lemma must be explicit if it differs
from the corrected form. There is no corrected lexeme for deletion. -/
def lemmaOK (w : Token) (expected : String) : Bool :=
  match corrected w with
  | none => false
  | some s => w.lemma.getD s == expected

theorem explicit_lemma (w : Token) (s l : String) (h : corrected w = some s)
    (ok : lemmaOK w l) (diff : s ≠ l) : w.lemma = some l := by
  unfold lemmaOK at ok
  rw [h] at ok
  cases e : w.lemma <;> simp [e,diff] at ok ⊢
  exact ok

inductive Decision where
  | dialect | syntaxOnly | spelling (replacement lemma : String)
  | omission (replacement lemma : String) | extra
  deriving Repr, DecidableEq

def agrees (w : Token) : Decision → Bool
  | .dialect | .syntaxOnly => edit w == .unchanged
  | .spelling s l => edit w == .replaced && w.correct == some s && lemmaOK w l
  | .omission s l => edit w == .inserted && w.correct == some s && lemmaOK w l
  | .extra => edit w == .deleted

-- §§6.2.4, 6.3. Traverse terminals in tree order. A triangle cannot
-- be silently skipped, since it could hide a neighboring lexical node.
mutual
def tokens : Tree → Option (List Token)
  | .word _ w _ => some [w]
  | .gap _ => some []
  | .triangle .. => none
  | .node _ es _ => edgeTokens es
def edgeTokens : List (Role × Tree) → Option (List Token)
  | [] => some []
  | (_,t)::es => do
    let first ← tokens t
    let rest ← edgeTokens es
    return first ++ rest
end

def original (ws : List Token) : List String :=
  ws.flatMap fun w => w.before ++ w.text.toList ++ w.after

def emended (ws : List Token) : List String :=
  ws.flatMap fun w => w.before ++ (corrected w).toList ++ w.after

/-- Interior punctuation forms a run between two lexical nodes.
An opening parenthesis/bracket starts a right-attached run. All
other runs attach left. Sentence-initial runs attach right. -/
def opening (s : String) := ["(","[","{"].contains s

def boundary (left right : Token) : Bool :=
  match left.after ++ right.before with
  | [] => true
  | s::_ => if opening s then left.after.isEmpty else right.before.isEmpty

def boundaries : List Token → Bool
  | [] => true
  | [w] => !(w.after.head?.any opening)
  | a::b::ws => boundary a b && boundaries (b::ws)

def punctuation (t : Tree) : Option Bool :=
  (tokens t).map boundaries

theorem gap_transparent (g : Info) (r : Role) (es : List Edge) :
    edgeTokens ((r,.gap g)::es) = edgeTokens es := by
  simp [edgeTokens,tokens]

-- §§6.3.1–2 describe typical cues, never hard requirements.
def terminalCue (ws : List Token) : Bool :=
  ws.getLast?.any fun w => w.after.any fun s => [".","?","!","…"].contains s

def supplementCues (left scope right : List Token) : Bool × Bool :=
  let before := (left.getLast?.map Token.after).getD [] ++
    (scope.head?.map Token.before).getD []
  let after := (scope.getLast?.map Token.after).getD [] ++
    (right.head?.map Token.before).getD []
  (!before.isEmpty,!after.isEmpty)

-- §6.3.3 uses Coord.rangeMarker. §6.3.4 checks the supplied spoken
-- amount, including modifiers, then the currency symbol in tree order.
def currencyOrder (t : Tree) (amount : List String) (symbol : String) : Option Bool :=
  (tokens t).map fun ws =>
    !amount.isEmpty && !symbol.isEmpty && ws.filterMap corrected == amount ++ [symbol]

/-- Grouping in [over 300] dollars. This tests immediate NP structure
separately from the more general order check. No category is imposed
on the determiner phrase. -/
def currencyNP (t : Tree) (amount : List String) (symbol : String) : Option Bool :=
  if t.cat != ph .NP then some false else
    match daughters t with
    | [(.simple .Det,d),(.simple .Head,h)] => do
      let ds ← tokens d
      let hs ← tokens h
      return h.cat == ph .Nom && !amount.isEmpty && !symbol.isEmpty &&
        ds.filterMap corrected == amount && hs.filterMap corrected == [symbol]
    | _ => some false

/-- A caller identifies an emoji token. Apply §2.2 projection to Int
and §6.3.5 to the incoming function of the phrase. -/
def emoji (e : Edge) (s : String) : Bool :=
  roleIs .Supplement e && e.2.cat == ph .IntP &&
    match daughters e.2 with
    | [(.simple .Head,h)] => spelling .Int s h
    | _ => false

end Bank.Misc
