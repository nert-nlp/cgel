import Manual.Core

/-! CGELBank v1.2 §4.1, pp. 37–38. Run on whole sentences, never
independently on the daughters of a clause. The arity of Info.idx
enforces at most one variable per node. -/
namespace Bank

structure Occurrence where
  path : List Nat
  gap : Bool
  idx : Option String
  deriving Repr, DecidableEq

mutual
def occurrences (path : List Nat) : Tree → List Occurrence
  | .node c es i => ⟨path,c == .one .gap,i.idx⟩ :: childOccurrences path 0 es
  | t => [⟨path,t.cat == .one .gap,t.info.idx⟩]
def childOccurrences (path : List Nat) (i : Nat) : List (Role × Tree) → List Occurrence
  | [] => []
  | (_,t)::es => occurrences (path ++ [i]) t ++ childOccurrences path (i+1) es
end

inductive LinkIssue where
  | unindexedGap | unusedIndex | missingOvert | multipleOvert
  deriving Repr, DecidableEq

def linkIssues (os : List Occurrence) (o : Occurrence) : List LinkIssue :=
  match o.idx with
  | none => if o.gap then [.unindexedGap] else []
  | some x =>
    let group := os.filter fun q => q.idx == some x
    let overt := group.countP fun q => !q.gap
    (if group.any (·.gap) then [] else [.unusedIndex]) ++
    (if overt == 0 then [.missingOvert] else if overt > 1 then [.multipleOvert] else [])

def links (t : Tree) : List (List Nat × LinkIssue) :=
  let os := occurrences [] t
  os.flatMap fun o => (linkIssues os o).map fun e => (o.path,e)

-- A triangle could conceal a matching endpoint. Missing partners are
-- conclusive only when the input is fully expanded.
structure Report where
  localFindings : List Diagnostic
  indexFindings : List (List Nat × LinkIssue)
  incomplete : Bool
  deriving Repr

def audit (t : Tree) : Report :=
  let ds := check t
  ⟨ds, links t, ds.any fun d => d.finding == .review .interior⟩

def Report.violations (r : Report) : Bool :=
  r.localFindings.any (fun d => d.finding.hard) ||
    r.indexFindings.any fun (_,e) =>
      !r.incomplete || e == .unindexedGap || e == .multipleOvert

def SentenceOK (t : Tree) : Prop := WellFormedCore t ∧ links t = []

theorem single_unindexed (os : List Occurrence) (p : List Nat) :
    linkIssues os ⟨p,true,none⟩ = [.unindexedGap] := by rfl

theorem clean_indices (t : Tree) :
    links t = [] ↔ ∀ o ∈ occurrences [] t, linkIssues (occurrences [] t) o = [] := by
  simp [links]

end Bank

namespace Bank
/-- §4.1. The visible index requirements, independent of diagnostics. -/
def IndexLaw (os : List Occurrence) : Prop :=
  ∀ o ∈ os, match o.idx with
  | none => o.gap = false
  | some x =>
    let group := os.filter fun q => q.idx == some x
    group.any (·.gap) = true ∧ group.countP (fun q => !q.gap) = 1

theorem links_iff_law (t : Tree) : links t = [] ↔ IndexLaw (occurrences [] t) := by
  rw [clean_indices]
  unfold IndexLaw
  apply forall_congr'
  intro o
  apply forall_congr'
  intro _
  cases o with
  | mk p g i =>
    cases i with
    | none => cases g <;> simp [linkIssues]
    | some x =>
      dsimp [linkIssues]
      generalize (List.filter _ (occurrences [] t)) = group
      generalize group.countP (fun q => !q.gap) = n
      cases h : group.any (·.gap) <;>
        simp
      match n with
      | 0 | 1 => decide
      | k+2 => simp
#print axioms links_iff_law
end Bank
