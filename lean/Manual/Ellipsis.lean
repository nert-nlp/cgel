import Manual.Packaging
import Manual.Sharing

/-! §6.1. Interpretation comes from the analyst (§6.4.2).
Check the surviving material and the selected omission sites without
adding features, antecedents or empty categories to the tree. -/
namespace Bank.Manual
open Graph Construction

inductive Ellipsis where
  | postmodifier | answer | lets | reducedQuestion | subclausal | complement | determiner
  deriving Repr, DecidableEq

-- A visible remnant must contain at least one surviving word. A
-- correction of a missing word alone cannot serve as that remnant.
def overt (t : Tree) :=
  (positions t).any fun x => match x.tree with
  | .word _ w _ => w.text.isSome && (Misc.corrected w).isSome
  | _ => false

-- §§3.2.1, 6.1.9. A Det-Head supplies Det remotely. Test the
-- actual NP, so a Det in an embedded NP does not disqualify it.
def suppliesDet (a : Arc) := a.parent == [] && a.fn == .simple .Det

def noDeterminer (t : Tree) :=
  t.cat == ph .NP && Misc.absent t .Det &&
  !(targets t).any (fun x => (candidates x).any suppliesDet)

theorem no_restored_det {t xs} (ok : noDeterminer t) (res : resolves t xs) :
    ∀ a ∈ xs, ¬ suppliesDet a := by
  simp only [resolves,Bool.and_eq_true,beq_iff_eq,List.all_eq_true] at res
  intro a mem
  obtain ⟨i,hi,rfl⟩ := List.mem_iff_getElem.mp mem
  have hx : i < (targets t).length := res.1.2 ▸ hi
  have pair : ((targets t)[i],xs[i]) ∈ (targets t).zip xs :=
    List.mem_iff_getElem.mpr ⟨i,by rw [List.length_zip]; omega,by simp⟩
  have member := res.2 _ pair
  simp at member
  simp [noDeterminer] at ok
  exact fun h => Bool.noConfusion ((ok.2 _ (List.getElem_mem hx) _ member).symm.trans h)

-- §6.1.4. Accept either single-token or split clitic spellings.
def letsWords : List String → Bool
  | [] => false
  | s::ss => s == "let's" || (s == "let" && ss.head? == some "'s") || letsWords ss

def hasLets (t : Tree) :=
  (Misc.tokens t).any fun ws =>
    letsWords ((ws.filterMap Misc.corrected).map fun s => s.toLower.replace "’" "'")

-- §6.1.7. Search through Head projections only, excluding an
-- auxiliary with an embedded lexical verb in complement function.
def lexicalHost (t : Tree) :=
  (positions t).any fun x => atHead x.toFrame &&
    x.ancestors.dropLast.all (fun f => atHead f && f.tree.cat == t.cat) &&
    ((t.cat == ph .VP && x.tree.cat == .one (.lex .V)) ||
     (t.cat == ph .AdjP && x.tree.cat == .one (.lex .Adj)))

-- An outer layer cannot conceal a determiner on the same NP
-- projection. Stop before modifiers, complements and embedded NPs.
def bareNP (t : Tree) :=
  noDeterminer t && (positions t).all fun x =>
    !(atHead x.toFrame && x.tree.cat == ph .NP &&
      x.ancestors.dropLast.all (fun a => atHead a && a.tree.cat == ph .NP)) ||
    noDeterminer x.tree

-- A stranded auxiliary is the sole core daughter. Fused to also
-- needs an actual higher Marker host in the sentence.
def strandedToAt (x : Position) :=
  x.incoming.any (fun r => Misc.strandedTo (r,x.tree)) &&
    overt x.tree && !(candidates x).isEmpty

def ellipsis (t : Tree) (kind : Ellipsis) (fs : List Fn) :=
  Misc.omitted t fs && overt t && match kind with
  | .postmodifier => fs == [.Mod]
  | .complement => lexicalHost t &&
      fs.all (fun f => internal (.simple f) && f != .DisplacedSubj)
  | .determiner => fs == [.Det] && bareNP t
  | .lets => hasLets t
  | .answer | .reducedQuestion | .subclausal => true

-- The selected omission site may be lower than the marked coordinate.
def inGroup : List Frame → Bool
  | x::p::rest => (x.incoming == some (.simple .Coordinate) &&
      !clause x.tree && Coord.group p.tree) || inGroup (p::rest)
  | _ => false

def omittedAt (x : Position) (k : Ellipsis) (fs : List Fn) :=
  ellipsis x.tree k fs && (k != .subclausal || inGroup (x.toFrame::x.ancestors))

theorem no_placeholders {x k fs} (ok : omittedAt x k fs) :
    fs ≠ [] ∧ ∀ f ∈ fs, Gaps.noGapAt x.tree f := by
  have h := (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp
    (Bool.and_eq_true_iff.mp ok).1).1).1
  simpa [Misc.omitted] using h

-- §§6.1.8, 10, 12. These are readings of the whole utterance.
-- Selecting a VP inside a Clause does not establish a VP fragment.
def subjectFragment (x : Position) :=
  x.path.isEmpty && Misc.subjectEllipsis x.tree && overt x.tree

theorem sentence_vp {x : Position} (ok : subjectFragment x) :
    x.path = [] ∧ x.tree.cat = ph .VP ∧ has .Subj x.tree = false := by
  simp [subjectFragment,Misc.subjectEllipsis] at ok
  exact ⟨ok.1.1,ok.1.2.1.1,ok.1.2.1.2⟩

-- Both discourse readings use the same phrasal test. The distinction
-- is supplied, since the tree does not encode the dialogue.
inductive Reply where
  | openQuestion | declarative
  deriving Repr, DecidableEq

def reply (x : Position) (_kind : Reply) (p : Phrase) :=
  x.path.isEmpty && Misc.remnant p x.tree && overt x.tree

-- §6.1.11. The identified phrase itself must be Comp.
def subordinate (v : Tree) (p : Path) (cat : Phrase) :=
  v.cat == ph .VP && Packaging.direct v p .Comp &&
  (Dependency.site v p).any (fun x => Misc.remnant cat x.tree && overt x.tree)

theorem phrase_reply {x k p} (ok : reply x k p) :
    x.path = [] ∧ x.tree.cat = ph p ∧ p ≠ .Clause ∧ p ≠ .ClauseRel := by
  simp [reply,Misc.remnant] at ok
  exact ⟨ok.1.1,ok.1.2.2,ok.1.2.1.1,ok.1.2.1.2⟩

theorem determiner_excluded {x fs xs} (ok : omittedAt x .determiner fs)
    (res : resolves x.tree xs) :
    Misc.absent x.tree .Det ∧ ∀ a ∈ xs, ¬ suppliesDet a := by
  simp only [omittedAt,ellipsis,bareNP,Bool.and_eq_true] at ok
  have h := ok.1.2.2.1
  exact ⟨(Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp h).1).2,no_restored_det h res⟩

#print axioms sentence_vp
#print axioms determiner_excluded
#print axioms no_placeholders
#print axioms no_restored_det
#print axioms phrase_reply
end Bank.Manual
