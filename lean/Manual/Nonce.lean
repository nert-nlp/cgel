import Manual.Core

/-! §§2.2.3, 2.5.4, 5.3.1. Infer the composite label once the
right nonce reading has been identified. Gapping and the special
whether construction do not establish that reading. -/
namespace Bank.Nonce

-- Avoid redundant slashes for constant columns. Retain every entry
-- in a varying column, including repeated functions.
def compress (first : Fn) (rest : List Fn) : Slot :=
  if rest.all (· == first) then ⟨first,[]⟩ else ⟨first,rest⟩

def expand (height : Nat) (s : Slot) : List Fn :=
  if s.alternatives.isEmpty then List.replicate height s.first
  else s.first :: s.alternatives

theorem expand_compress (f : Fn) (fs : List Fn) :
    expand (fs.length + 1) (compress f fs) = f::fs := by
  unfold compress
  split
  · rename_i same
    simp [expand,List.replicate_succ]
    induction fs with
    | nil => rfl
    | cons a as ih =>
      simp at same
      simp [same.1,List.replicate_succ,ih (by simpa using same.2)]
  · rename_i diff
    cases fs with
    | nil => simp at diff
    | cons => rfl

theorem compress_matches (f : Fn) (fs : List Fn) :
    slotMatches (compress f fs) (f::fs) := by
  unfold compress
  split <;> simp_all [slotMatches]
  exact Or.inr (by assumption)

theorem exact_column (s : Slot) (fs : List Fn) (h : slotMatches s fs) :
    expand fs.length s = fs := by
  cases s with
  | mk f rest =>
    cases rest with
    | nil =>
      simp [slotMatches] at h
      rcases h with rfl | h
      · rfl
      · have same : fs.all (· == f) := by simpa using h
        simpa [compress,same,expand,List.replicate_succ] using expand_compress f fs
    | cons a as =>
      simp [slotMatches] at h
      subst fs
      rfl

-- Per column, the canonical notation is lossless given coordinate count.
theorem same_column {fs gs : List Fn} {s : Slot} (height : fs.length = gs.length)
    (h : slotMatches s fs) (k : slotMatches s gs) : fs = gs :=
  (exact_column s fs h).symm.trans (height.symm ▸ exact_column s gs k)

def composite (rows : List (List Fn)) : Option Role := do
  let first::second::more := rows | none
  let rest := second::more
  guard (rest.all (fun r => r.length == first.length))
  let slots ← (List.range first.length).mapM fun i => do
    let f ← first[i]?
    let fs ← rest.mapM (fun r => r[i]?)
    return compress f fs
  let a::b::ss := slots | none
  return .nonce a b ss

def infer : Tree → Option Role
  | .node (.one .coordination) es _ => do
    let xs := core es
    guard (xs.all (roleIs .Coordinate) && xs.all (fun e => noViolation e.2))
    let rows ← xs.mapM (fun e => row e.2)
    composite rows
  | _ => none

#print axioms same_column
def unheaded (t : Tree) : Bool :=
  match t with
  | .node (.nonce a b more) es _ =>
    category es == some (.nonce a b more) && !(core es).any (fun e => isHead e.1)
  | _ => false

-- §2.2.4. These are readings supplied by the analyst. The primary
-- label Clause alone cannot distinguish subordinate from main status.
inductive ConstructionKind where
  | subordinateForm
  | conditionalFragment
  | verblessDirective (p : Phrase)
  | parallel (left right : Phrase)
  | subordinateVerbless
  | preposition (stranded : Bool)
  deriving Repr, DecidableEq

def xp (p : Phrase) := p != .Clause && p != .ClauseRel

def classification (t : Tree) : ConstructionKind → Bool
  | .subordinateForm => t.cat == ph .Clause
  | .conditionalFragment => t.cat == ph .PP
  | .verblessDirective p => xp p && t.cat == ph p
  | .parallel l r => xp l && xp r && unheaded t &&
    t.cat == .nonce (.phrase l) (.phrase r) []
  | .subordinateVerbless => unheaded t
  | .preposition b => t.cat == ph (if b then .PPstrand else .PP)

theorem parallel_category {t : Tree} {l r : Phrase}
    (h : classification t (.parallel l r)) :
    t.cat = .nonce (.phrase l) (.phrase r) [] ∧ unheaded t := by
  simp [classification] at h
  exact ⟨h.2,h.1.2⟩

end Bank.Nonce
