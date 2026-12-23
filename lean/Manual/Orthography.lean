import Manual.Sharing
import Manual.Lexical

/-! §§6.2–3. Keep the original, emended and diagram forms distinct.
No external punctuation is sent to the diagram labels. -/
namespace Bank.Orthography
open Graph Misc Construction

theorem insertion (w : Token) :
    edit w = .inserted ↔ w.text = none ∧ ∃ s, w.correct = some s ∧ s ≠ "" := by
  unfold edit
  split <;> simp_all <;> grind

theorem deletion (w : Token) :
    edit w = .deleted ↔ (∃ s, w.text = some s ∧ s ≠ "") ∧ w.correct = some "" := by
  unfold edit
  split <;> simp_all <;> grind

theorem replacement (w : Token) :
    edit w = .replaced ↔ (∃ s, w.text = some s ∧ s ≠ "") ∧
      (∃ c, w.correct = some c ∧ c ≠ "") := by
  unfold edit
  split <;> simp_all <;> grind

theorem unchanged (w : Token) (ok : agrees w .dialect ∨ agrees w .syntaxOnly) :
    w.correct = none := by
  simp [agrees,edit] at ok
  split at ok <;> simp_all

-- Check the correction against the independently declared morphology.
-- A deleted word has no emended lexeme.
def evidence (w : Token) (m : MorphEvidence) :=
  !m.lemma.isEmpty && match edit w with
  | .unchanged => lemmaOK w m.lemma
  | .inserted => m.spelling.any (fun s => agrees w (.omission s m.lemma))
  | .replaced => m.spelling.any (fun s => agrees w (.spelling s m.lemma))
  | _ => false

theorem correction_lemma {w m s} (ok : evidence w m)
    (form : corrected w = some s) (diff : s ≠ m.lemma) : w.lemma = some m.lemma := by
  apply explicit_lemma w s m.lemma form _ diff
  have h := (Bool.and_eq_true_iff.mp ok).2
  split at h
  · exact h
  · cases e : m.spelling <;> simp [e,agrees] at h
    exact h.2
  · cases e : m.spelling <;> simp [e,agrees] at h
    exact h.2
  · contradiction

-- Lexical punctuation such as an apostrophe remains inside :t.
def label (w : Token) :=
  match w.text,w.correct with
  | some s,none => s
  | some s,some c => s ++ " (" ++ c ++ ")"
  | none,some c => "(" ++ c ++ ")"
  | none,none => ""

theorem excludes_punctuation (w : Token) (xs ys : List String) :
    label {w with before := xs,after := ys} = label w := rfl

structure DisplayNode where
  path : Path
  category : Cat
  index : Option String
  caption : Option String
  deriving Repr, DecidableEq

def display (x : Position) : DisplayNode :=
  ⟨x.path,x.tree.cat,x.tree.info.idx,match x.tree with
    | .word _ w _ => some (label w)
    | .gap _ => some "–"
    | .triangle _ s _ => some s
    | .node .. => none⟩

def diagram (t : Tree) (xs : List Arc) : Option (List DisplayNode × List Arc) :=
  if Sharing.valid t xs then some ((positions t).map display,arcs t xs) else none

theorem display_structure {t xs ns es} (ok : diagram t xs = some (ns,es)) :
    ns.map (·.path) = (positions t).map (·.path) ∧ es = arcs t xs := by
  simp [diagram] at ok
  obtain ⟨_,rfl,rfl⟩ := ok
  simp [Function.comp_def,display]

-- The initial run belongs to the first word by construction. For
-- interior runs, test the entire sequence, including split runs.
def attached (a b : Token) : Prop :=
  match a.after ++ b.before with
  | [] => True
  | s::_ => if opening s then a.after = [] else b.before = []

theorem boundary_iff (a b : Token) : boundary a b ↔ attached a b := by
  unfold boundary attached
  cases a.after ++ b.before with
  | nil => simp
  | cons s rest => cases opening s <;> simp

theorem adjacent {ws : List Token} (ok : boundaries ws) {a b : Token}
    (left right : List Token) (eq : ws = left ++ a::b::right) :
    attached a b := by
  subst ws
  induction left with
  | nil => exact (boundary_iff a b).mp (Bool.and_eq_true_iff.mp ok).1
  | cons x xs ih =>
    apply ih
    cases xs <;> exact (Bool.and_eq_true_iff.mp ok).2

#print axioms insertion
#print axioms deletion
#print axioms replacement
#print axioms unchanged
#print axioms correction_lemma
#print axioms display_structure
#print axioms adjacent
end Bank.Orthography

namespace Bank.Orthography
open Graph Misc Construction

-- §§6.3.1–2. Cues are observations only. Use the indexed span of a
-- Supplement in the actual tree and its nearest lexical neighbours.
def cues (t : Tree) (x : Position) : Option (Bool × Bool) := do
  guard (x.incoming == some (.simple .Supplement))
  let _ ← tokens t
  let scope ← tokens x.tree
  guard (!scope.isEmpty)
  let left := (positions t).filterMap fun y => match y.tree with
    | .word _ w _ => if y.path < x.path then some w else none
    | _ => none
  let right := (positions t).filterMap fun y => match y.tree with
    | .word _ w _ =>
      if x.path < y.path && !Dependency.inside x.path y.path then some w else none
    | _ => none
  return supplementCues left scope right

def supplements (t : Tree) :=
  (positions t).filterMap fun x => (cues t x).map (x.path,·)

-- §6.3.4. The general order condition and the NP grouping for
-- [over 300] dollars both apply. The symbol must head the Nom.
def currency (t : Tree) (amount : List String) (s : String) :=
  currencyOrder t amount s == some true && currencyNP t amount s == some true &&
  (daughters t).any fun e => roleIs .Head e &&
    (daughters e.2).any (fun h => roleIs .Head h && spelling .N s h.2)

theorem spoken_order {t amount s} (ok : currency t amount s) :
    ∃ ws, tokens t = some ws ∧ ws.filterMap corrected = amount ++ [s] := by
  have h := (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp ok).1).1
  cases e : tokens t with
  | none => simp [currencyOrder,e] at h
  | some ws =>
    simp [currencyOrder,e] at h
    exact ⟨ws,rfl,h.2⟩

theorem emoji_projection {e s} (ok : emoji e s) :
    e.1 = .simple .Supplement ∧ e.2.cat = ph .IntP ∧
    ∃ h, daughters e.2 = [(.simple .Head,h)] ∧ spelling .Int s h := by
  simp only [emoji,roleIs,Bool.and_eq_true,beq_iff_eq] at ok
  refine ⟨ok.1.1,ok.1.2,?_⟩
  have h := ok.2
  split at h
  · exact ⟨_,by assumption,h⟩
  · contradiction

#print axioms spoken_order
#print axioms emoji_projection
end Bank.Orthography
