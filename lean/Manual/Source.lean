import Manual.FileAudit

/-! Appendix B. The external comparison is distinct from internal
consistency. Supply exact original text, normalized CGEL tokens in
tree order, external punctuation and aligned UD pieces. Any confidence
in the independent annotation is an input, not a result of this test. -/
namespace Bank.Source
open Graph Manual

inductive Unit where
  | word (normalized : String) (finer : List Segment := [])
  | punctuation (s : String)
  | gap
  deriving Repr, DecidableEq

structure Reference where
  id : String
  number : Nat
  text : String
  units : List Unit
  deriving Repr, DecidableEq

-- Retain a deleted :t, omit inserted :correct, and never use the
-- corrected spelling in place of a misspelled original.
def units (t : Tree) : List Unit :=
  (positions t).flatMap fun x => match x.tree with
  | .word _ w _ =>
    w.before.map Unit.punctuation ++
    (w.text.toList.map fun s => Unit.word s w.subtokens) ++
    w.after.map Unit.punctuation
  | .gap _ => [.gap]
  | _ => []

def observed (h : Document.Header) (t : Tree) : Reference :=
  ⟨h.id,h.number,h.text,units t⟩

def aligned (r : Bank.Format.Record) (ref : Reference) : Bool :=
  match Document.checked r with
  | .error _ => false
  | .ok h => decide (observed h r.tree = ref)

theorem alignment {r ref} (ok : aligned r ref) :
    ∃ h, Document.decode r.headers = .ok h ∧
      h.id = ref.id ∧ h.number = ref.number ∧ h.text = ref.text ∧
      units r.tree = ref.units ∧
      Document.words h.sent = (Document.terminals r.tree).flatMap Document.words ∧
      Surface.malformed r.tree = [] ∧ Surface.agrees h.text r.tree := by
  unfold aligned at ok
  split at ok
  · contradiction
  · rename_i h e
    have eq := of_decide_eq_true ok
    subst ref
    have result := Document.checked_fields e
    exact ⟨h,result.1,rfl,rfl,rfl,rfl,result.2⟩

def file (rs : List Bank.Format.Record) (ss : List Submission) (refs : List Reference) :=
  fileOK rs ss && rs.length == refs.length && (rs.zip refs).all (fun (r,h) => aligned r h)

theorem every_source {rs ss refs} (ok : file rs ss refs) (i : Nat) (hi : i < rs.length) :
    ∃ (hs : i < ss.length) (hr : i < refs.length),
      recordOK rs[i] ss[i] ∧ aligned rs[i] refs[i] := by
  simp only [file,Bool.and_eq_true,beq_iff_eq,List.all_eq_true] at ok
  have f := ok.1.1
  unfold fileOK at f
  split at f
  · contradiction
  · simp only [Bool.and_eq_true,beq_iff_eq,List.all_eq_true] at f
    have hs : i < ss.length := f.1.2 ▸ hi
    have hr : i < refs.length := ok.1.2 ▸ hi
    refine ⟨hs,hr,f.2 (rs[i],ss[i]) ?_,ok.2 (rs[i],refs[i]) ?_⟩
    all_goals exact List.mem_iff_getElem.mpr ⟨i,by rw [List.length_zip]; omega,by simp⟩

-- An end-to-end check of raw input. The writer normalizes layout
-- while retaining all typed features and header lines.
def certify (raw : String) (ss : List Submission) (refs : List Reference) :
    Except String String :=
  match Bank.Format.read raw with
  | .error msg => .error msg
  | .ok rs => if file rs ss refs then Bank.Format.write rs
             else .error "record, submission or source mismatch"

theorem certificate {raw ss refs out} (ok : certify raw ss refs = .ok out) :
    ∃ rs, Bank.Format.read raw = .ok rs ∧ file rs ss refs ∧
      Bank.Format.read out = .ok rs := by
  unfold certify at ok
  split at ok
  · contradiction
  · rename_i rs readOK
    split at ok
    · exact ⟨rs,readOK,by assumption,Bank.Format.read_write rs out ok⟩
    · contradiction

#print axioms alignment
#print axioms every_source
#print axioms certificate
end Bank.Source
