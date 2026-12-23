import Manual.Sharing
import Manual.Readings

namespace Bank.Manual
open Graph

-- Assigned sites are independent of the evidence provided for them.
-- A missing assignment is not an empty set of successful checks.
structure Assessment where
  site : Path
  readings : Option (List Reading) := none
  deriving Repr

inductive Result where
  | missing | unknownSite | contradicted (rs : List Reading) | supported
  deriving Repr

def assess (ps : List Position) (a : Assessment) : Result :=
  match ps.find? (fun p => p.path == a.site) with
  | none => .unknownSite
  | some x => match a.readings with
    | none | some [] => .missing
    | some (r::rs) => if (r::rs).all (holds x) then .supported
        else .contradicted ((r::rs).filter (!holds x ·))

def supports (ps : List Position) (a : Assessment) : Prop :=
  ∃ x rs, ps.find? (fun p => p.path == a.site) = some x ∧
    a.readings = some rs ∧ rs ≠ [] ∧ ∀ k ∈ rs, holds x k

theorem assess_iff (ps : List Position) (a : Assessment) :
    assess ps a = .supported ↔ supports ps a := by
  unfold assess supports
  cases e : ps.find? (fun p => p.path == a.site) with
  | none => simp
  | some x =>
    cases a.readings with
    | none => simp
    | some rs =>
      cases rs with
      | nil => simp
      | cons r rs =>
        by_cases ok : (r::rs).all (holds x)
        · simp [ok]
          simpa using ok
        · simp [ok]
          simpa using ok

-- A candidate may remain unchosen. The absence of a supported
-- reconstruction does not license guessing a parent.
structure Evidence where
  assessments : List Assessment := []
  attachments : Option (List Arc) := none
  deriving Repr

def chosen (t : Tree) (e : Evidence) := e.attachments.orElse fun _ => Sharing.infer t

def graphOK (t : Tree) (as : List Arc) := Sharing.valid t as && ranked (arcs t as)

def tokenOK (p : Position) := !Document.verbMissing p && match p.tree with
  | .word _ w _ => Misc.edit w != .invalid && w.lemma != some "" &&
    (w.before ++ w.after).all (fun s => !s.trimAscii.isEmpty)
  | _ => true

structure Findings where
  structural : Report
  coordination : List (Path × Coord.Fault)
  projection : List (Path × Projection.Case)
  branching : List Path
  missingRelativeLinks : List Path
  advice : List (Path × Gaps.Advice)
  punctuation : Option Bool
  terminalCue : Option Bool
  supplementCues : List (Path × (Bool × Bool))
  tokenFailures : List Path
  alternatives : List (Path × List Arc)
  expandedIssues : Option (List Path)
  graph : Option Bool
  assessments : List (Path × Result)
  deriving Repr

def inspect (t : Tree) (e : Evidence := {}) : Findings :=
  let ps := positions t
  let ss := Sharing.solutions t
  let selected := e.attachments.orElse fun _ => Sharing.only ss
  -- Keep a category-only singleton for diagnosing an occupied host.
  let diagnostic := selected.orElse fun _ => automatic t
  ⟨audit t,Coord.issues t,Projection.issues t,Branching.issues t,Dependency.missingRelatives t,Gaps.advice t,Misc.punctuation t,
   (Misc.tokens t).map Misc.terminalCue,Orthography.supplements t,
   (ps.filter (!tokenOK ·)).map (·.path),
   (targets t).map (fun p => (p.path,candidates p)),
   diagnostic.map (Sharing.issues t),
   if ss.isEmpty then some false else selected.map (graphOK t),
   e.assessments.map (fun a => (a.site,assess ps a))⟩

-- A conditional certificate concerns only the readings actually assigned.
-- Pending local reviews and advisory cues remain visible in inspect.
def passes (t : Tree) (e : Evidence) :=
  noViolation t && (Branching.issues t).isEmpty && (Dependency.missingRelatives t).isEmpty && (Coord.issues t).isEmpty && (Projection.issues t).isEmpty && (links t).isEmpty && Misc.punctuation t == some true &&
  (positions t).all tokenOK && (chosen t e).any (graphOK t) &&
  !e.assessments.isEmpty && e.assessments.all (fun a =>
    match assess (positions t) a with | .supported => true | _ => false)

def Meets (t : Tree) (e : Evidence) : Prop :=
  noViolation t ∧ (∀ x ∈ positions t, Branching.valid x.tree) ∧ (∀ x ∈ positions t, Dependency.satisfied (positions t) x) ∧
  (∀ x ∈ positions t, Coord.problems x = []) ∧
  (∀ x ∈ positions t, Projection.acceptable (Projection.classify x)) ∧
  IndexLaw (occurrences [] t) ∧ Misc.punctuation t = some true ∧
  (∀ p ∈ positions t, tokenOK p) ∧
  (∃ as, chosen t e = some as ∧ Sharing.valid t as ∧ ranked (arcs t as)) ∧
  e.assessments ≠ [] ∧ ∀ a ∈ e.assessments, supports (positions t) a

theorem passes_iff (t : Tree) (e : Evidence) : passes t e ↔ Meets t e := by
  have result (r : Result) : (match r with | .supported => true | _ => false) = true ↔
      r = .supported := by cases r <;> simp
  have pick : (chosen t e).any (graphOK t) ↔ ∃ as, chosen t e = some as ∧ Sharing.valid t as ∧ ranked (arcs t as) := by
    cases chosen t e <;> simp [graphOK]
  simp [passes, Meets, pick, Branching.clear_iff, Dependency.relative_iff, Coord.clear_iff, Projection.clear_iff, links_iff_law, and_assoc, result, assess_iff]

theorem certified_acyclic {t : Tree} {e : Evidence} (ok : passes t e) :
    ∃ as, chosen t e = some as ∧ ∀ p, ¬ Reach (arcs t as) p p := by
  obtain ⟨as,h,_,rank⟩ := ((passes_iff t e).mp ok).2.2.2.2.2.2.2.2.1
  exact ⟨as,h,acyclic rank⟩

#print axioms passes_iff
#print axioms certified_acyclic
end Bank.Manual
