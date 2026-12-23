import Manual.Links

/-! CGELBank v1.2, §§3.2–3.5 (pp. 23–34).
Local templates for constructions selected by the annotator. Apply to the
specified constituent alongside Bank.audit on the whole sentence. A false
result means the visible tree does not establish this particular template.
A triangle can obscure an endpoint. No search for lexical licensing. -/
namespace Bank.Construction

def daughters : Tree → List Edge
  | .node _ es _ => core es
  | _ => []

def has (f : Fn) (t : Tree) := (daughters t).any (roleIs f)

def clause (t : Tree) : Bool := t.cat == ph .Clause || t.cat == ph .ClauseRel

def spelling (x : Lex) (s : String) : Tree → Bool
  | .word y w _ => x == y && (w.correct.orElse fun _ => w.text) == some s
  | _ => false

/- Search below the chosen sister, keeping the gap's own function
and parent. Chapter 4's sentence-wide uniqueness check is separate. -/
mutual
def gapBelow (x : String) (f : Fn) (parent : Option Cat) : Tree → Bool
  | .node c es _ => gapEdges x f parent c es
  | _ => false
def gapEdges (x : String) (f : Fn) (parent : Option Cat) (c : Cat) :
    List (Role × Tree) → Bool
  | [] => false
  | (r,t)::es =>
    (r == .simple f && t.cat == .one .gap && t.info.idx == some x &&
      (parent.isNone || parent == some c)) ||
    gapBelow x f parent t || gapEdges x f parent c es
end

def linked (a b : Tree) (f : Fn) (parent : Option Cat := none) : Bool :=
  match a.info.idx with
  | none => false
  | some x => a.cat != .one .gap && gapBelow x f parent b

/-- (23–26), on the Nom, PP, AdjP or AdvP immediately above Mod.
The caller supplies the basic-position function for the reading. -/
def fusedRelative (outer : Tree) (f : Fn) : Bool :=
  match daughters outer with
  | [e] => sharedRelative outer.cat e &&
    match daughters e.2 with
    | [(_,front),(_,body)] => linked front body f
    | _ => false
  | _ => false

/-- §3.3. Pass the selected host and the independently determined
eligibility of each lower XP, ordered along the candidate chain. -/
def indirect (host : Tree) (lowerEligible : List Bool) : Bool :=
  match daughters host with
  | [(.simple .Head,_),(.simple .CompInd,_)] =>
    (match host.cat with | .one (.phrase _) => true | _ => false) &&
    !lowerEligible.any id
  | _ => false

theorem lowest {host : Tree} {xs : List Bool} (ok : indirect host xs) :
    true ∉ xs := by
  unfold indirect at ok
  split at ok
  · simp at ok
    exact ok.2
  · contradiction

inductive Predication where
  | direct | withAs | catenative
  deriving DecidableEq, Repr

def predication (v : Tree) (kind : Predication) : Bool :=
  v.cat == ph .VP && match kind with
  | .direct => has .PredComp v
  | .withAs => (daughters v).any fun e =>
    roleIs .Comp e && e.2.cat == ph .PP && has .PredComp e.2 &&
      (daughters e.2).any fun a => roleIs .Head a && spelling .P "as" a.2
  | .catenative => (daughters v).any fun e =>
    roleIs .Comp e && e.2.cat == ph .Clause &&
      (daughters e.2).any fun a => roleIs .Head a && a.2.cat == ph .VP && has .PredComp a.2

/-- §§3.5.1–2. The basic function is a separate argument, never
inferred from the surface extranuclear edge. -/
inductive Side where
  | pre | post
  deriving DecidableEq, Repr

def moved (t : Tree) (side : Side) (basic : Fn) : Bool :=
  clause t && match side,daughters t with
  | .pre, [(.simple .Prenucleus,a),(.simple .Head,b)]
  | .post, [(.simple .Head,b),(.simple .Postnucleus,a)] =>
    clause b && linked a b basic
  | _, _ => false

def inversion (t : Tree) : Bool :=
  clause t && match daughters t with
  | [(.simple .Prenucleus,a),(.simple .Head,b)] =>
    a.cat == .one (.lex .Vaux) && clause b && linked a b .Head (some (ph .VP))
  | _ => false

def triggered (t : Tree) (basic : Fn) : Bool :=
  moved t .pre basic && (daughters t).any fun e => roleIs .Head e && inversion e.2

def existential (v : Tree) : Bool :=
  v.cat == ph .VP && has .DisplacedSubj v && compLevel (daughters v)

def extraposition (v : Tree) : Bool :=
  v.cat == ph .VP && match daughters v with
  | [(.simple .Head,h),(.simple .ExtraposedSubj,_)] => h.cat == ph .VP
  | _ => false

-- In the two illustrated clefts the focus is the PredComp of the
-- nucleus VP. A subject index elsewhere must not discharge this link.
def cleftFocus (nucleus : Tree) : Option Tree := do
  let (_,v) ← (daughters nucleus).find? (roleIs .Head)
  guard (v.cat == ph .VP)
  let (_,focus) ← (daughters v).find? (roleIs .PredComp)
  guard (focus.cat != .one .gap)
  return focus

/-- (34) and (35). Nonfiniteness is an input judgment for the
nonrelative case. Absence of a gap means no visible gap. -/
def cleft (t : Tree) (relative : Bool) : Bool :=
  clause t && match daughters t with
  | [(.simple .Head,nucleus),(.simple .Postnucleus,post)] =>
    clause nucleus && post.info.idx.isNone &&
    (cleftFocus nucleus).any fun focus =>
      if relative then
        post.cat == ph .ClauseRel && focus.info.idx.isSome &&
          (occurrences [] post).any fun b => b.gap && b.idx == focus.info.idx
      else post.cat == ph .Clause && !(occurrences [] post).any (·.gap)
  | _ => false

/-- Internalised complement at a specified core daughter index of the
lexical VP. Stranding, not the existence of a by-phrase, distinguishes
the two pictured passive types. -/
def passive (v : Tree) (slot : Nat) (stranded : Bool) : Bool :=
  let xs := daughters v
  v.cat == ph .VP && (xs[slot]?.any fun e => roleIs .Comp e && e.2.cat != ph .PPstrand) &&
    (xs.any fun e => roleIs .Comp e && e.2.cat == ph .PPstrand) == stranded

/-- Dislocation positions include supplements in the count. -/
def dislocation (t : Tree) (slot : Nat) : Bool :=
  match t with
  | .node _ es _ => clause t && es[slot]?.any (fun e => roleIs .Supplement e && e.2.cat != .one .gap)
  | _ => false

end Bank.Construction
