import Manual.Branching

/-! §§3.1.4, 3.2 and B.2. Check the graph obtained by restoring
the omitted branches. Graph.candidates remains a category-based search.
Here the binary rule applies to the expanded structure, and the unary
exception applies to an intermediate level filled by a restored edge. -/
namespace Bank.Sharing
open Graph Construction

def incoming (as : List Arc) (p : Path) := as.filter (·.child == p)

def outgoing (as : List Arc) (p : Path) :=
  as.filter (fun a => a.parent == p && !isSupplement a.fn)

-- Primary edges precede restored edges in Graph.arcs.
def pair (as : List Arc) (x : Position) :=
  match x.incoming, incoming as x.path with
  | some r, [a,b] =>
    a.parent != b.parent && a.fn != b.fn &&
    (a.fn == Role.simple .Head || b.fn == Role.simple .Head) &&
    splitRole r == (a.fn, match b.fn with | .simple f => some f | _ => none) &&
    (candidates x).contains b
  | _,_ => false

def paired (t : Tree) (xs : List Arc) :=
  let as := arcs t xs
  (targets t).all (pair as)

theorem two_parents {as : List Arc} {x : Position} (ok : pair as x) :
    ∃ a b, incoming as x.path = [a,b] ∧ a.parent ≠ b.parent ∧
      a.fn ≠ b.fn ∧ (a.fn = .simple .Head ∨ b.fn = .simple .Head) := by
  unfold pair at ok
  split at ok
  · rename_i r a b _ e
    simp at ok
    exact ⟨a,b,e,ok.1.1.1.1,ok.1.1.1.2,ok.1.1.2⟩
  · contradiction

def receives (xs : List Arc) (p : Path) := xs.any (·.parent == p)

def sameLevel (t : Tree) :=
  match daughters t with
  | [(.simple .Head,h)] => t.cat == h.cat && match t.cat with
    | .one (.phrase _) => true
    | _ => false
  | _ => false

-- The receiving parent has one primary branch and one restored one.
-- In a fused relative, the primary one is Mod and the added one Head.
def binaryHead (as : List Arc) (p : Path) :=
  let ds := outgoing as p
  ds.length == 2 && (ds.filter (·.fn == .simple .Head)).length == 1

def level (as xs : List Arc) (x : Position) :=
  let added := receives xs x.path
  (!sameLevel x.tree || added) && (!added || binaryHead as x.path)

def issues (t : Tree) (xs : List Arc) :=
  let as := arcs t xs
  (positions t).filterMap fun x => if level as xs x then none else some x.path

def valid (t : Tree) (xs : List Arc) :=
  resolves t xs && paired t xs && (issues t xs).isEmpty

theorem levels {t xs} (ok : valid t xs) {x : Position} (mem : x ∈ positions t) :
    level (arcs t xs) xs x := by
  have clear := (Bool.and_eq_true_iff.mp ok).2
  simp [issues] at clear
  exact clear x mem

theorem filled {t xs} (ok : valid t xs) {x : Position} (mem : x ∈ positions t)
    (unary : sameLevel x.tree) : receives xs x.path := by
  have h := (Bool.and_eq_true_iff.mp (levels ok mem)).1
  simpa [unary] using h

theorem expanded {t xs} (ok : valid t xs) {x : Position} (mem : x ∈ positions t)
    (added : receives xs x.path) :
    (outgoing (arcs t xs) x.path).length = 2 ∧
    ((outgoing (arcs t xs) x.path).filter (·.fn == .simple .Head)).length = 1 := by
  have h := (Bool.and_eq_true_iff.mp (levels ok mem)).2
  simpa [added,binaryHead] using h

theorem fused {t xs} (ok : valid t xs) {x : Position} (mem : x ∈ targets t) :
    ∃ a b, incoming (arcs t xs) x.path = [a,b] ∧ a.parent ≠ b.parent ∧
      a.fn ≠ b.fn ∧ (a.fn = .simple .Head ∨ b.fn = .simple .Head) := by
  exact two_parents (List.all_eq_true.mp
    (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp ok).1).2 x mem)

theorem resolved {t xs} (ok : valid t xs) : resolves t xs :=
  (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp ok).1).1

-- B.2. Enumerate the finite category-based relation, including every
-- joint choice. This specification assumes no preference for a nearer
-- ancestor. The empty choice for a tree without fusion is significant.
def plans : List Position → List (List Arc)
  | [] => [[]]
  | x::ps =>
    let tail := plans ps
    (candidates x).flatMap (fun a => tail.map (a :: ·))

theorem covered {ps : List Position} {xs : List Arc} (len : xs.length = ps.length)
    (ok : (ps.zip xs).all (fun (x,a) => (candidates x).contains a)) :
    xs ∈ plans ps := by
  induction ps generalizing xs with
  | nil => simp [plans,List.eq_nil_of_length_eq_zero len]
  | cons p ps ih =>
    cases xs with
    | nil => simp at len
    | cons a xs =>
      simp at len ok
      exact List.mem_flatMap.mpr ⟨a,ok.1,List.mem_map.mpr ⟨xs,ih len (by simpa using ok.2),rfl⟩⟩

def solutions (t : Tree) := (plans (targets t)).filter (valid t)

theorem exact_search (t : Tree) (xs : List Arc) :
    xs ∈ solutions t ↔ valid t xs := by
  simp only [solutions,List.mem_filter]
  refine ⟨And.right,fun h => ⟨?_,h⟩⟩
  have r := resolved h
  simp only [resolves,Bool.and_eq_true,beq_iff_eq] at r
  exact covered r.1.2 r.2

theorem impossible (t : Tree) : solutions t = [] ↔ ∀ xs, ¬ valid t xs := by
  simp only [← exact_search]
  cases solutions t with
  | nil => simp
  | cons a rest => simp; exact ⟨a,by simp⟩

def only : List (List Arc) → Option (List Arc)
  | [] => none
  | a::rest => if rest.all (· == a) then some a else none

theorem only_iff (ss : List (List Arc)) (xs : List Arc) : only ss = some xs ↔
    xs ∈ ss ∧ ∀ ys ∈ ss, ys = xs := by
  cases ss with
  | nil => simp [only]
  | cons a rest =>
    constructor
    · intro h
      simp [only] at h
      rcases h with ⟨same,rfl⟩
      simp
      exact same
    · rintro ⟨_,all⟩
      have eq := all a (by simp)
      subst xs
      have same : ∀ b ∈ rest, b = a := fun b m => all b (by simp [m])
      simp [only]
      exact same

def infer (t : Tree) := only (solutions t)

theorem infer_iff (t : Tree) (xs : List Arc) : infer t = some xs ↔
    valid t xs ∧ ∀ ys, valid t ys → ys = xs := by
  simp only [infer,only_iff,exact_search]

theorem infer_sound {t xs} (ok : infer t = some xs) : valid t xs :=
  ((infer_iff t xs).mp ok).1

#print axioms impossible
#print axioms exact_search
#print axioms infer_iff
#print axioms fused
#print axioms expanded
#print axioms filled
#print axioms infer_sound
end Bank.Sharing
