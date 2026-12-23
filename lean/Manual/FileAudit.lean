import Manual.Conformance

namespace Bank.Manual
open Graph

-- Totality of an analyst's assignment is independent of its correctness.
-- One entry per position, in preorder. 'ordinary' asserts that none of
-- the reading-specific rules applies. Diagnostics must be acknowledged separately, including on ordinary sites.
inductive Decision where
  | ordinary
  | applies (first : Reading) (more : List Reading := [])
  | undecided
  deriving Repr

structure Assignment where
  path : Path
  decision : Decision
  reviewed : List Pending := []
  deriving Repr

def pending (t : Tree) (p : Path) := (check t).filterMap fun d =>
  if d.path != p then none else match d.finding with
  | .review k => some k
  | .error _ => none

def morphologyOf : Reading → Option MorphEvidence
  | .morphology m => some m
  | .analysis a => some ⟨a.lemma,Lexical.tag a.form,a.correction⟩
  | _ => none

def explains (w : Token) (k : Reading) :=
  match k with
  | .correction .extra => Misc.edit w == Misc.Edit.deleted
  | _ => (morphologyOf k).any (Orthography.evidence w)

def lexicalEvidence (x : Position) (ks : List Reading) := match x.tree with
  | .word _ w _ => ks.any (explains w)
  | _ => true

-- A direct lexical head with and in a coordinate is licensed by (5)
-- only given a successful numeral analysis of the group. Requiring this
-- separately prevents an ordinary adjective from passing as an ordinal.
def needsNumeral (x : Position) :=
  Coord.group x.tree && (Construction.daughters x.tree).any (fun e => Coord.lexicalSister e.2)

def hasNumeral (ks : List Reading) := ks.any fun k => match k with
  | .numeral .. => true
  | _ => false

def witnesses (ks : List Reading) := ks.filterMap fun k => match k with
  | .gapWitness w => some w
  | _ => none

def witnessed (t : Tree) (x : Position) (ks : List Reading) :=
  x.tree.cat != .one .gap || (witnesses ks).any (Dependency.verifies t x.path)

-- §§3.1.2, 3.3. Exposed post-head attachments require a comparison
-- with all lower phrases. An empty comparison suffices at a lexical head.
def Decision.readings : Decision → List Reading
  | .applies k ks => k::ks
  | _ => []

def comparisons (d : Decision) (f : Fn) : List Attachment.Comparison :=
  [] :: d.readings.filterMap fun k => match k with
    | .lowModifier cs => if f == .Mod then some cs else none
    | .lowIndirect cs => if f == .CompInd then some cs else none
    | _ => none

def placementEvidence (t : Tree) (d : Decision) :=
  [Fn.Mod,Fn.CompInd].all fun f =>
    !Attachment.postHead t f || (comparisons d f).any (Attachment.lowest t)

def assigned (t : Tree) (x : Position) (a : Assignment) :=
  x.path == a.path && a.reviewed == pending t x.path && placementEvidence x.tree a.decision && match a.decision with
    | .undecided => false
    | .ordinary => witnessed t x [] && !needsNumeral x && lexicalEvidence x []
    | .applies k ks => witnessed t x (k::ks) && lexicalEvidence x (k::ks) && (!needsNumeral x || hasNumeral (k::ks)) &&
      (k::ks).all (holds x)

def completeAt (t : Tree) (as : List Assignment) :=
  let ps := positions t
  ps.length == as.length && (ps.zip as).all (fun (p,a) => assigned t p a)

theorem every_site {t : Tree} {as : List Assignment} (h : completeAt t as)
    {p : Position} (mem : p ∈ positions t) : ∃ a ∈ as, assigned t p a := by
  simp only [completeAt,Bool.and_eq_true,beq_iff_eq,List.all_eq_true] at h
  obtain ⟨i,hi,rfl⟩ := List.mem_iff_getElem.mp mem
  have ha : i < as.length := h.1 ▸ hi
  refine ⟨as[i],List.getElem_mem _,h.2 ((positions t)[i],as[i]) ?_⟩
  apply List.mem_iff_getElem.mpr
  exact ⟨i,by rw [List.length_zip]; omega,by simp⟩

structure Submission where
  id : String
  assignments : List Assignment
  choices : Option (List Arc) := none
  deriving Repr

-- §4.7.1. Search the annotation sidecar without adding a visible GAP.
def comparatives (s : Submission) : List (Path × Fn) :=
  s.assignments.flatMap fun a => match a.decision with
  | .applies k ks => (k::ks).filterMap fun
    | .absence (.comparative f) | .comparative f => some (a.path,f)
    | _ => none
  | _ => []

def recordOK (r : Bank.Format.Record) (s : Submission) :=
  let t := r.tree
  noViolation t && (Branching.issues t).isEmpty && (Dependency.missingRelatives t).isEmpty && (Coord.issues t).isEmpty && (Projection.issues t).isEmpty && (links t).isEmpty && Misc.punctuation t == some true &&
  (positions t).all tokenOK && (s.choices.orElse fun _ => Sharing.infer t).any (Sharing.valid t) &&
  completeAt t s.assignments

def fileOK (rs : List Bank.Format.Record) (ss : List Submission) :=
  match Document.validate rs with
  | .error _ => false
  | .ok hs => hs.map Document.Header.id == ss.map Submission.id &&
    rs.length == ss.length && (rs.zip ss).all (fun (r,s) => recordOK r s)

theorem record_guarantees {r : Bank.Format.Record} {s : Submission} (ok : recordOK r s) :
    (∀ x ∈ positions r.tree, Branching.valid x.tree) ∧
    (∀ x ∈ positions r.tree, Dependency.satisfied (positions r.tree) x) ∧
    (∀ x ∈ positions r.tree, Coord.problems x = []) ∧
    (∀ x ∈ positions r.tree, Projection.acceptable (Projection.classify x)) ∧
    IndexLaw (occurrences [] r.tree) ∧
    (∃ xs, Sharing.valid r.tree xs ∧ ∀ p, ¬ Reach (arcs r.tree xs) p p) ∧
    (∀ x ∈ positions r.tree, ∃ a ∈ s.assignments, assigned r.tree x a) := by
  simp only [recordOK,Bool.and_eq_true,List.isEmpty_iff] at ok
  refine ⟨(Branching.clear_iff _).mp ok.1.1.1.1.1.1.1.1.2,
    (Dependency.relative_iff _).mp ok.1.1.1.1.1.1.1.2,
    (Coord.clear_iff _).mp ok.1.1.1.1.1.1.2,
    (Projection.clear_iff _).mp ok.1.1.1.1.1.2,(links_iff_law _).mp ok.1.1.1.1.2,?_,fun _ h => every_site ok.2 h⟩
  have found := ok.1.2
  cases e : s.choices.orElse (fun _ => Sharing.infer r.tree) with
  | none => rw [e] at found; contradiction
  | some xs =>
    rw [e] at found
    exact ⟨xs,found,resolved_acyclic (Sharing.resolved found)⟩

theorem every_gap {r : Bank.Format.Record} {s : Submission} (ok : recordOK r s)
    {x : Position} (mem : x ∈ positions r.tree) (gap : x.tree.cat = .one .gap) :
    ∃ w, Dependency.verifies r.tree x.path w := by
  obtain ⟨a,_,ha⟩ := (record_guarantees ok).2.2.2.2.2.2 x mem
  simp only [assigned,Bool.and_eq_true] at ha
  have chosen := ha.2
  generalize a.decision = d at chosen
  cases d with
  | undecided => contradiction
  | ordinary => simp [witnessed,witnesses,gap] at chosen
  | applies k ks =>
    simp only [Bool.and_eq_true] at chosen
    have wit := chosen.1.1.1
    simp [witnessed,gap] at wit
    obtain ⟨w,_,verified⟩ := wit
    exact ⟨w,verified⟩

theorem every_comparison {r : Bank.Format.Record} {s : Submission} (ok : recordOK r s)
    {x : Position} (mem : x ∈ positions r.tree) {f : Fn} (kind : f ∈ [Fn.Mod,Fn.CompInd])
    (post : Attachment.postHead x.tree f) :
    ∃ a ∈ s.assignments, a.path = x.path ∧ ∃ cs ∈ comparisons a.decision f,
      Attachment.lower x.tree = some (cs.map Prod.fst) ∧
      ∀ c ∈ cs, c.2 ≠ .eligible := by
  obtain ⟨a,ha,okA⟩ := (record_guarantees ok).2.2.2.2.2.2 x mem
  simp only [assigned,Bool.and_eq_true] at okA
  have evidence := List.all_eq_true.mp okA.1.2 f kind
  simp [post] at evidence
  obtain ⟨cs,hcs,lowest⟩ := evidence
  exact ⟨a,ha,(beq_iff_eq.mp okA.1.1.1).symm,cs,hcs,Attachment.all_compared _ _ lowest⟩

theorem every_word {r : Bank.Format.Record} {s : Submission} (ok : recordOK r s)
    {x : Position} (mem : x ∈ positions r.tree) {c w i} (word : x.tree = .word c w i) :
    ∃ a ∈ s.assignments, a.path = x.path ∧
      ∃ k ∈ a.decision.readings, explains w k ∧ holds x k := by
  obtain ⟨a,m,h⟩ := (record_guarantees ok).2.2.2.2.2.2 x mem
  simp only [assigned,Bool.and_eq_true] at h
  refine ⟨a,m,(beq_iff_eq.mp h.1.1.1).symm,?_⟩
  have chosen := h.2
  generalize a.decision = d at chosen ⊢
  cases d with
  | undecided => contradiction
  | ordinary => simp [lexicalEvidence,word] at chosen
  | applies k ks =>
    simp only [Bool.and_eq_true,lexicalEvidence,word,List.any_eq_true,List.all_eq_true] at chosen
    obtain ⟨q,memQ,ex⟩ := chosen.1.1.2
    exact ⟨q,memQ,ex,chosen.2 q memQ⟩

#print axioms every_word
#print axioms every_comparison
#print axioms every_gap
#print axioms record_guarantees
end Bank.Manual
