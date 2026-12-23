import Manual.Gaps

/-! §§3.2, B.2. Paths identify nodes, so a shared daughter never
duplicates lexical content. The raw tree is retained separately. -/
namespace Bank.Graph

abbrev Path := List Nat
structure Frame where
  path : Path
  incoming : Option Role
  tree : Tree
  deriving Repr

structure Position extends Frame where
  ancestors : List Frame -- immediate parent first
  deriving Repr

mutual
def walk (anc : List Frame) (p : Path) (r : Option Role) (t : Tree) : List Position :=
  let here : Frame := ⟨p,r,t⟩
  ⟨here,anc⟩ :: match t with
    | .node _ es _ => walkEdges (here::anc) p 0 es
    | _ => []
def walkEdges (anc : List Frame) (p : Path) (i : Nat) : List (Role × Tree) → List Position
  | [] => []
  | (r,t)::es => walk anc (p ++ [i]) (some r) t ++ walkEdges anc p (i+1) es
end

def positions := walk [] [] none

-- First component is the primary function, second the extra function.
def splitRole : Role → Role × Option Fn
  | .simple .DetHead => (.simple .Head,some .Det)
  | .simple .ModHead => (.simple .Head,some .Mod)
  | .simple .MarkerHead => (.simple .Head,some .Marker)
  | .simple .HeadPrenucleus => (.simple .Prenucleus,some .Head)
  | r => (r,none)

structure Arc where
  parent : Path
  fn : Role
  child : Path
  deriving Repr, DecidableEq

def primary (x : Position) : Option Arc := do
  return ⟨(← x.ancestors.head?).path,(splitRole (← x.incoming)).1,x.path⟩

def extra (x : Position) := x.incoming.bind (fun r => (splitRole r).2)

def atHead (f : Frame) := f.incoming == some (.simple .Head)
def isNom (f : Frame) := f.tree.cat == ph .Nom

-- Follow only the head spine. Stop at the first non-Nom.
def nominalHosts : List Frame → List Frame
  | [] => []
  | f::fs =>
    if f.tree.cat == ph .NP then [f]
    else if isNom f then f :: (if atHead f then nominalHosts fs else [])
    else []

def hosts (x : Position) : List Frame :=
  match x.ancestors, extra x with
  | p::g::gs, some .Det =>
    if isNom p && atHead p then (nominalHosts (g::gs)).filter (·.tree.cat == ph .NP) else []
  | p::g::gs, some .Mod =>
    if isNom p && atHead p then (nominalHosts (g::gs)).filter isNom else []
  | p::g::_, some .Head =>
    if p.incoming == some (.simple .Mod) && sharedRelative g.tree.cat (edge .Mod p.tree)
    then [g] else []
  | p::g::gs, some .Marker =>
    if !markerHeadOK x.tree || !atHead p || (Construction.daughters p.tree).length != 1 then []
    else if x.tree.cat == .one (.lex .Coordinator) then
      if isNom p && g.tree.cat == ph .NP && g.incoming == some (.simple .Coordinate) &&
         gs.head?.any (·.tree.cat == .one .coordination) then [g] else []
    else if p.tree.cat == ph .VP && g.tree.cat == ph .VP && atHead g &&
        gs.head?.any (fun a => Construction.clause a.tree) then [g] else []
  | _,_ => []

def candidates (x : Position) : List Arc :=
  match extra x with
  | none => []
  | some f => (hosts x).map (fun a => ⟨a.path,.simple f,x.path⟩)

def targets (t : Tree) := (positions t).filter (fun p => (extra p).isSome)

def upward (a : Arc) : Bool :=
  a.parent.length < a.child.length && a.child.take a.parent.length == a.parent

/-- All extra attachments must skip at least one level. An analyst may
supply a choice only where a candidate is available. -/
def resolves (t : Tree) (xs : List Arc) : Bool :=
  xs.all (fun a => upward a && a.parent.length + 1 < a.child.length) &&
  xs.length == (targets t).length &&
  ((targets t).zip xs).all (fun (x,a) => (candidates x).contains a)

def automatic (t : Tree) : Option (List Arc) := do
  let xs ← (targets t).mapM fun x => match candidates x with
    | [a] => some a
    | _ => none
  guard (resolves t xs)
  return xs

def arcs (t : Tree) (xs : List Arc) := (positions t).filterMap primary ++ xs

-- Strictly increasing depth supplies a ranking function on the DAG.
def ranked (as : List Arc) := as.all upward

theorem depth_increases {as : List Arc} (h : ranked as) {a : Arc} (ha : a ∈ as) :
    a.parent.length < a.child.length := by
  have ok := List.all_eq_true.mp h a ha
  simp [upward] at ok
  exact ok.1

inductive Reach (as : List Arc) : Path → Path → Prop
  | step (a : Arc) (mem : a ∈ as) : Reach as a.parent a.child
  | chain {p q r} : Reach as p q → Reach as q r → Reach as p r

theorem forward {as : List Arc} (h : ranked as) {p q} (r : Reach as p q) :
    p.length < q.length := by
  induction r with
  | step _ mem => exact depth_increases h mem
  | chain _ _ ih ij => exact Nat.lt_trans ih ij

theorem acyclic {as : List Arc} (h : ranked as) (p : Path) : ¬ Reach as p p :=
  fun r => Nat.lt_irrefl _ (forward h r)

theorem auto_sound {t : Tree} {xs} (h : automatic t = some xs) : resolves t xs := by
  simp [automatic,Option.bind_eq_some_iff,guard] at h
  exact h.2

#print axioms acyclic
end Bank.Graph

namespace Bank.Graph
-- The traversal itself builds strict primary arcs. The rank check is
-- redundant for a reconstruction certified by resolves.
def soundParent (p : Path) : List Frame → Prop
  | [] => True
  | f::_ => f.path.length < p.length ∧ p.take f.path.length = f.path

mutual
theorem walk_rank (anc : List Frame) (p : Path) (r : Option Role) (t : Tree)
    (h : soundParent p anc) : ranked ((walk anc p r t).filterMap primary) := by
  have tip : ranked (([Position.mk ⟨p,r,t⟩ anc]).filterMap primary) := by
    cases anc with
    | nil => simp [ranked,primary]
    | cons a as =>
      cases r <;> simp [ranked,primary,upward,soundParent] at h ⊢
      exact h
  cases t with
  | node c es i =>
    have below := edge_rank ⟨p,r,.node c es i⟩ anc 0 es
    unfold ranked at *
    rw [walk]
    change ((([Position.mk ⟨p,r,.node c es i⟩ anc] ++ _).filterMap primary).all upward) = true
    rw [List.filterMap_append,List.all_append,tip,below]
    rfl
  | _ => exact tip

theorem edge_rank (a : Frame) (anc : List Frame) (i : Nat) (es : List Edge) :
    ranked ((walkEdges (a::anc) a.path i es).filterMap primary) := by
  match es with
  | [] => rfl
  | (r,t)::rest =>
    have left := walk_rank (a::anc) (a.path ++ [i]) (some r) t (by simp [soundParent])
    have right := edge_rank a anc (i+1) rest
    unfold ranked at *
    rw [walkEdges,List.filterMap_append,List.all_append,left,right]
    rfl
end

theorem resolved_rank {t : Tree} {xs : List Arc} (ok : resolves t xs) :
    ranked (arcs t xs) := by
  have base := walk_rank [] [] none t trivial
  simp only [resolves,Bool.and_eq_true,List.all_eq_true] at ok
  have more : xs.all upward := List.all_eq_true.mpr fun a mem => (ok.1.1 a mem).1
  unfold ranked at *
  rw [arcs,positions,List.all_append,base,more]
  rfl

theorem resolved_acyclic {t : Tree} {xs : List Arc} (ok : resolves t xs) (p : Path) :
    ¬ Reach (arcs t xs) p p := acyclic (resolved_rank ok) p

#print axioms resolved_acyclic
end Bank.Graph
