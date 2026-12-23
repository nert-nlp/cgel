import Manual.Constructions

/-! CGELBank v1.2, chapter 4, pp. 36–49. The sentence-wide law is
Bank.links_iff_law. These local predicates check supplied readings on
visible trees. They do not select readings from words. -/
namespace Bank.Gaps
open Construction

-- §4.1: advisory only. In (41) two gaps share a VP.
inductive Advice where
  | noOvertSister | lexicalAnchor
  deriving Repr, DecidableEq

-- A matching gap inside a nonclausal modifier alone is insufficient.
-- A clause with the same index is a candidate hollow clause. Its
-- intended interpretation still requires the reading in §4.5.3.
mutual
def clauseWithGap (x : String) : Tree → Bool
  | .node c es i =>
    if c == ph .Clause || c == ph .ClauseRel then
      (occurrences [] (.node c es i)).any fun o => o.gap && o.idx == some x
    else clauseInEdges x es
  | _ => false
def clauseInEdges (x : String) : List (Role × Tree) → Bool
  | [] => false
  | (_,t)::es => clauseWithGap x t || clauseInEdges x es
end

def nominalException (xs : List Edge) (x : String) : Bool :=
  xs.any fun e => roleIs .Mod e && clauseWithGap x e.2 &&
    !(e.2.cat == ph .ClauseRel && (has .Prenucleus e.2 || has .HeadPrenucleus e.2))

def adviceFor (xs : List Edge) (e : Edge) : List Advice :=
  if e.2.cat == .one .gap then
    if xs.any (fun s => !isSupplement s.1 && s.2.cat != .one .gap)
      then [] else [.noOvertSister]
  else match e.2.cat, e.2.info.idx with
    | .one (.lex x), some i =>
      if (x == .Vaux && roleIs .Prenucleus e) ||
        (x == .N && roleIs .Head e && nominalException xs i)
      then [] else [.lexicalAnchor]
    | _, _ => []

mutual
def adviceAt (p : List Nat) : Tree → List (List Nat × Advice)
  | .node _ es _ => visit p es 0 es
  | _ => []
def visit (p : List Nat) (all : List Edge) (i : Nat) : List (Role × Tree) → List (List Nat × Advice)
  | [] => []
  | (r,t)::es =>
    let path := p ++ [i]
    (adviceFor all (r,t)).map (fun a => (path,a)) ++ adviceAt path t ++ visit p all (i+1) es
end

def advice := adviceAt []

-- §§4.2–4.4. In (46) the coordination is a triangle. The caller
-- identifies it as auxiliary coordination. A plain VP is not a substitute.
def auxiliaryVP (v : Tree) : Bool :=
  v.cat == ph .VP && match daughters v with
  | [(.simple .Head,h)] => h.cat == .one (.lex .Vaux)
  | _ => false

def auxiliaryCoordinate (e : Edge) : Bool :=
  roleIs .Coordinate e && e.2.cat == ph .VP && (auxiliaryVP e.2 ||
    match daughters e.2 with
    | [(.simple .Marker,_),(.simple .Head,h)] => auxiliaryVP h
    | _ => false)

def coordinatedAux : Tree → Bool
  | .triangle (.one .coordination) .. => true  -- compatibility only, as in (46)
  | .node (.one .coordination) es _ =>
    (core es).length >= 2 && (core es).all auxiliaryCoordinate
  | _ => false

def sai (t : Tree) : Bool :=
  inversion t || (clause t && match daughters t with
    | [(.simple .Prenucleus,a),(.simple .Head,b)] =>
      coordinatedAux a && clause b && linked a b .Head (some (ph .VP))
    | _ => false)

def triggersSAI (t : Tree) (f : Fn) : Bool :=
  moved t .pre f && (daughters t).any fun e => roleIs .Head e && sai e.2

def initialAdjunct (t : Tree) (trigger : Bool) : Bool :=
  if trigger then triggersSAI t .Mod
  else clause t && match daughters t with
    | [(.simple .Mod,a),(.simple .Head,b)] => a.info.idx.isNone && clause b
    | _ => false

/-- (44,47): preposed dependent, postposed subject. Both gaps are
inside the same nucleus. A swapped assignment preserves counts. -/
def sdi (t : Tree) (basic : Fn) : Bool :=
  clause t && basic != .Subj && match daughters t with
  | [(.simple .Prenucleus,a),(.simple .Head,b)] =>
    clause b && match daughters b with
    | [(.simple .Head,n),(.simple .Postnucleus,z)] =>
      clause n && a.info.idx != z.info.idx && linked a n basic &&
      (daughters n).any (fun e => roleIs .Subj e && e.2.cat == .one .gap &&
        z.cat != .one .gap && z.info.idx.isSome && e.2.info.idx == z.info.idx)
    | _ => false
  | _ => false

-- §4.5.1. Input is the containing Nom. Fused relatives use
-- Construction.fusedRelative. Other indices on the antecedent can
-- serve independent constructions and are not globally banned.
inductive Relative where
  | wh | bare | that
  deriving Repr, DecidableEq

def relative (nom : Tree) (kind : Relative) (basic : Fn) : Bool :=
  nom.cat == ph .Nom && match daughters nom with
  | [(.simple .Head,h),(.simple .Mod,r)] =>
    r.cat == ph .ClauseRel && match kind,daughters r with
    | .wh, [(.simple .Prenucleus,a),(.simple .Head,b)] =>
      clause b && a.info.idx != h.info.idx && linked a b basic
    | .that, [(.simple .Marker,m),(.simple .Head,b)] =>
      spelling .Sdr "that" m && clause b && linked h b basic
    | .bare, _ => !has .Prenucleus r && !has .HeadPrenucleus r &&
      !has .Marker r && linked h r basic
    | _, _ => false
  | _ => false

def openFront (t : Tree) (basic : Fn) : Bool :=
  triggersSAI t basic && match daughters t with
  | [(_,a),(_,b)] => (daughters b).any fun e =>
    roleIs .Prenucleus e && e.2.info.idx != a.info.idx
  | _ => false

-- Inspect a designated overt position. Independent gaps in another
-- clause do not imply that the interrogative phrase itself moved.
def inSitu (host : Tree) (basic : Fn) (i : Nat) : Bool :=
  (daughters host)[i]?.any fun e => roleIs basic e && e.2.info.idx.isNone &&
    e.2.cat != .one .gap && basic != .Prenucleus && basic != .Postnucleus

/-- Select both endpoints in a single input by original daughter paths,
including supplements, consistently with Bank.occurrences. -/
def atPath (t : Tree) : List Nat → Option Tree
  | [] => some t
  | i::rest => match t with
    | .node _ es _ => es[i]?.bind fun e => atPath e.2 rest
    | _ => none

def hollow (t : Tree) (antecedent embedded : List Nat) (basic : Fn) : Bool :=
  match atPath t antecedent, atPath t embedded with
  | some a, some b => clause b && antecedent != embedded && linked a b basic
  | _,_ => false

-- §4.6 refers to §5.3. For delayed right constituents (78–79),
-- the postnucleus supplies the same index to every coordinate.
def delayed (host : Tree) : Bool :=
  match daughters host with
  | [(.simple .Head,c),(.simple .Postnucleus,z)] =>
    c.cat == .one .coordination && z.info.idx.isSome && z.cat != .one .gap &&
    (daughters c).length >= 2 && (daughters c).all fun e =>
      roleIs .Coordinate e && (occurrences [] e.2).any fun o => o.gap && o.idx == z.info.idx
  | _ => false

-- §§4.7–8: a caller identifies the omitted position by parent and
-- function. Do not ban all other gaps in the same sentence.
def noGapAt (parent : Tree) (f : Fn) : Bool :=
  match parent with
  | .node _ es _ => !es.any fun e => roleIs f e && e.2.cat == .one .gap
  | _ => false

def subjectless (t : Tree) : Bool :=
  clause t && !has .Subj t && (daughters t).any fun e =>
    roleIs .Head e && e.2.cat == ph .VP

theorem subjectless_no_subject (t : Tree) (h : subjectless t) : has .Subj t = false := by
  simp [subjectless] at h
  exact h.1.2

#print axioms subjectless_no_subject
end Bank.Gaps
