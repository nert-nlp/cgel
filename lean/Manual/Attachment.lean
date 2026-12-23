import Manual.Graph
import Manual.Lexicon

/-! §§2.5.1, 3.1.2–3, 3.3. The caller supplies semantic and lexical
licensing. Paths in a comparison are relative to the selected host,
counting peripheral daughters. -/
namespace Bank.Attachment
open Graph Construction

inductive Kind where
  | time | place | manner | condition | reason | otherIntegrated
  | commentary | clarification | parenthetical | background | otherAddendum
  | vocative
  deriving Repr, DecidableEq

def reading : Kind → AdjunctReading
  | .time | .place | .manner | .condition | .reason | .otherIntegrated => .integrated
  | .vocative => .address
  | _ => .addendum

def anchored (x : Position) (k : Kind) (anchor : Path) :=
  x.ancestors.head?.any (·.path == anchor) &&
  (adjunctDefault (reading k)).any (fun f => x.incoming == some (.simple f))

-- A list of lower hosts, in tree order. Include every phrasal
-- descendant under Head, even one excluded by linear order or scope.
-- The evidence must explain its ineligibility. No triangle may hide a host.
inductive Eligibility where
  | eligible | order | category | scope | unlicensed
  deriving Repr, DecidableEq

abbrev Comparison := List (Path × Eligibility)

def lower (t : Tree) : Option (List Path) := do
  let .node _ es _ := t | none
  let [(h,i)] := es.zipIdx.filter (fun e => isHead e.1.1) | none
  let ps := positions h.2
  guard (!ps.any (fun p => match p.tree with | .triangle .. => true | _ => false))
  return ps.filterMap fun p => match p.tree.cat with
    | .one (.phrase _) => some (i::p.path)
    | _ => none

def lowest (t : Tree) (cs : Comparison) :=
  lower t == some (cs.map Prod.fst) && cs.all (fun c => c.2 != .eligible)

theorem all_compared (t : Tree) (cs : Comparison) (h : lowest t cs) :
    lower t = some (cs.map Prod.fst) ∧ ∀ c ∈ cs, c.2 ≠ .eligible := by
  simpa [lowest] using h

def postHead (t : Tree) (f : Fn) :=
  (match t.cat with | .one (.phrase _) => true | _ => false) &&
    match daughters t with
    | [(h,_),(.simple r,_)] => isHead h && r == f
    | _ => false

def postModifier (t : Tree) (cs : Comparison) :=
  postHead t .Mod && lowest t cs

def indirect (t : Tree) (cs : Comparison) :=
  postHead t .CompInd && lowest t cs

theorem indirect_lowest {t : Tree} {cs : Comparison} (h : indirect t cs) :
    ∀ c ∈ cs, c.2 ≠ .eligible := (all_compared _ _ (Bool.and_eq_true_iff.mp h).2).2

-- §3.1.2. Natural intervening modifier versus a postposed complement.
-- A true postposing requires a coindexed gap, not just a later phrase.
def intervening (t : Tree) (f : Fn) :=
  t.cat == ph .VP && internal (.simple f) && match daughters t with
  | [(.simple .Head,v),(.simple r,d)] =>
    v.cat == ph .VP && postHead v .Mod && r == f && d.cat != .one .gap
  | _ => false

def postposed (t : Tree) (f : Fn) :=
  internal (.simple f) && match daughters t with
  | [(.simple .Head,mid),(.simple .Postnucleus,d)] =>
    postHead mid .Mod && match daughters mid with
    | [(.simple .Head,low),_] =>
      match daughters low with
      | (.simple .Head,_)::(.simple r,.gap i)::_ =>
        r == f && d.info.idx.isSome && d.info.idx == i.idx && d.cat != .one .gap
      | _ => false
    | _ => false
  | _ => false

theorem distinct {t : Tree} {f : Fn} (h : intervening t f) : postposed t f = false := by
  unfold intervening at h
  unfold postposed
  split at h
  · rename_i v r d eq
    simp [eq] at h ⊢
    intro non
    rw [h.2.1.2]
    cases f <;> try rfl
    contradiction
  · simp at h

#print axioms all_compared
#print axioms distinct
end Bank.Attachment
