import Manual.Graph
import Manual.Misc

/-! Chapter 5. Conditions which require the incoming role, siblings or
root position. Coordinates and supplements use the original child paths. -/
namespace Bank.Coord
open Graph Construction

def whetherRole := Role.nonce ⟨.Marker,[]⟩ ⟨.Prenucleus,[]⟩ []

-- §5.4.2 (85). A lexical coordinate needs both the partner and the
-- composite function of the enclosing coordination in a clause.
def whetherSite (x : Frame) (anc : List Frame) :=
  x.incoming == some whetherRole && whether (whetherRole,x.tree) &&
  anc.head?.any fun p => clause p.tree && match daughters p.tree with
    | [(r,_),(.simple .Head,h)] => r == whetherRole && clause h
    | _ => false

def whetherCoordinate (x : Position) : Bool :=
  match x.ancestors with
  | p::ps => whetherSite p ps && x.tree.cat == .one (.lex .Sdr)
  | _ => false

def lexicalCoordinate (x : Position) :=
  x.incoming == some (.simple .Coordinate) &&
    match x.tree.cat with | .one (.lex _) => true | _ => false

-- §5.4.3 (86). Match the actual final coordinate, not merely the
-- presence of some occurrence of etc. in a group.
def finalPath (p : Frame) : Option Path := do
  let .node _ es _ := p.tree | none
  let (_,i) ← (es.zipIdx.filter (fun d => roleIs .Coordinate d.1)).getLast?
  return p.path ++ [i]

def etcSite (x : Position) :=
  match x.ancestors with
  | n::np::c::_ =>
    n.tree.cat == ph .Nom && atHead n && np.tree.cat == ph .NP &&
    np.incoming == some (Role.simple .Coordinate) &&
    finalPath c == some np.path && etcFinal c.tree
  | _ => false

-- A Coordinator may have a lexical sister in a supplement (82).
-- In an ordinary marked coordinate the head is phrasal (61–63).
-- A marked numeral has a different explicit template in (5).
def lexicalSister (t : Tree) :=
  match daughters t with
  | [(.simple .Marker,m),(.simple .Head,h)] =>
    m.cat == coordinator && match h.cat with | .one (.lex _) => true | _ => false
  | _ => false

def additiveMarker (t : Tree) :=
  match daughters t with
  | [(.simple .Marker,m),(.simple .Head,h)] =>
    spelling .Coordinator "and" m &&
    ((t.cat == ph .DP && h.cat == Cat.one (.lex .D)) ||
     (t.cat == ph .AdjP && h.cat == Cat.one (.lex .Adj)) ||
     (t.cat == ph .Nom && h.cat == Cat.one (.lex .N)))
  | _ => false

inductive Fault where
  | nonceContext | outsideGroup | lexical | whetherContext | etcPosition | bareMarkedHead
  deriving Repr, DecidableEq

def compositeSite (x : Position) : Bool :=
  match x.incoming with
  | some (.nonce a b cs) =>
    let r := Role.nonce a b cs
    r == whetherRole || rightNonce (r,x.tree)
  | _ => true

def problems (x : Position) : List Fault :=
  let coord := x.incoming == some (.simple .Coordinate)
  let etc := x.incoming == some (.simple .MarkerHead) && x.tree.cat == coordinator
  (if !compositeSite x then [.nonceContext] else []) ++
  (if coord && !x.ancestors.head?.any (fun p => group p.tree) then [.outsideGroup] else []) ++
  (if lexicalCoordinate x && !whetherCoordinate x then [.lexical] else []) ++
  (if x.incoming == some whetherRole && !whetherSite x.toFrame x.ancestors then [.whetherContext] else []) ++
  (if etc && !etcSite x then [.etcPosition] else []) ++
  (if coord && lexicalSister x.tree && !additiveMarker x.tree then [.bareMarkedHead] else [])

def issues (t : Tree) : List (Path × Fault) :=
  (positions t).flatMap fun x => (problems x).map (x.path,·)

theorem clear_iff (t : Tree) :
    issues t = [] ↔ ∀ x ∈ positions t, problems x = [] := by simp [issues]

theorem lexical_exception {t : Tree} (ok : issues t = []) {x : Position}
    (mem : x ∈ positions t) (lex : lexicalCoordinate x) : whetherCoordinate x := by
  have h := (clear_iff t).mp ok x mem
  by_cases bad : whetherCoordinate x
  · exact bad
  simp [problems,lex,bad] at h

-- §§5.2.4, 5.4.5. The same marker wrapper can occur at different sites.
inductive Location where
  | initial | rootGroup | supplement | coordinate
  deriving Repr, DecidableEq

def located (x : Position) : Location → Bool
  | .initial => x.path.isEmpty && x.incoming.isNone && initialMarker x.tree
  | .rootGroup => x.path.isEmpty && x.incoming.isNone && group x.tree
  | .supplement => x.incoming == some (.simple .Supplement) &&
    (match daughters x.tree with
     | [(.simple .Marker,m),(.simple .Head,_)] => m.cat == coordinator
     | _ => false)
  | .coordinate => x.incoming == some (.simple .Coordinate) &&
    x.ancestors.head?.any (fun p => group p.tree) && markedBy x.tree coordinator

theorem initial_not_supplement (x : Position) (h : located x .initial) :
    located x .supplement = false := by
  simp [located] at h
  simp [located,h.1.2]

#print axioms lexical_exception
#print axioms initial_not_supplement
end Bank.Coord

namespace Bank.Coord
open Graph Construction

-- §5.2. One choice only when a tie has independently been established.
inductive NominalChoice where
  | equallyPlausible | sharedDeterminer | requireNP | requireNom
  deriving Repr, DecidableEq

def nominalChoice (t : Tree) : NominalChoice → Bool
  | .equallyPlausible | .requireNP => ofCategory t (ph .NP)
  | .requireNom => ofCategory t (ph .Nom)
  | .sharedDeterminer => t.cat == ph .NP && shared t (ph .Nom) .Det &&
    match daughters t with
    | [(.simple .Det,_),(.simple .Head,_)] => true
    | _ => false

-- §5.2.3 (64–65). Specify the role of the PP. A matching gap
-- elsewhere in the coordinate cannot license the delayed analysis.
inductive SharedDependent where
  | internalPP (fn : Fn) | delayedPP (fn : Fn) | externalRelative
  deriving Repr, DecidableEq

def sharedDependent (t : Tree) : SharedDependent → Bool
  | .internalPP f => internalPP t && has f t && (f == .Comp || f == .Mod)
  | .externalRelative => externalRelative t
  | .delayedPP f => (f == .Comp || f == .Mod) && delayedNP t &&
    match daughters t with
    | [(_,c),(_,pp)] => (daughters c).all fun e => linked pp e.2 f (some (ph .Nom))
    | _ => false

-- §5.3.3. Allow heterogeneous basic functions. The list is indexed
-- by coordinate order, not by gap order across the whole sentence.
def delayedRoles (t : Tree) (roles : List Fn) :=
  Gaps.delayed t && match daughters t with
  | [(_,c),(_,post)] => roles.length == (daughters c).length &&
    ((daughters c).zip roles).all (fun (e,f) => linked post e.2 f)
  | _ => false

theorem every_coordinate {t c post : Tree} {roles : List Fn}
    (ok : delayedRoles t roles)
    (shape : daughters t = [head c,edge .Postnucleus post]) :
    roles.length = (daughters c).length ∧
    ∀ p ∈ (daughters c).zip roles, linked post p.1.2 p.2 := by
  simp [delayedRoles,shape,head,edge] at ok
  exact ⟨ok.2.1, fun p h => ok.2.2 p.1.1 p.1.2 p.2 h⟩

-- §§5.2.5–7. Group boundaries may occur in either position,
-- recursively. A marked layer must still contain a coordination.
def nested (t : Tree) :=
  group t && (daughters t).any fun e =>
    group e.2 || ((wrapper e.2).any fun (m,h) => m.cat == coordinator && group h)

def gappedMarker (t : Tree) (antecedent : Tree) :=
  (pair t).any fun (a,b) =>
    ((wrapper a).any fun (m,_) => m.cat == .one .gap && m.info.idx.isSome &&
      antecedent.cat == ph .DP && m.info.idx == antecedent.info.idx) &&
    markedBy b coordinator

-- §5.4.4. The marker spelling and the reading are independent.
inductive Range where
  | hyphen | dash | slash | to | space | compound (token : String)
  | sourceGoalVP | sourceGoalPP
  deriving Repr, DecidableEq

def range (t : Tree) : Range → Bool
  | .space => (pair t).isSome && asyndetic t
  | .compound s => match t with
    | .word _ w _ => !s.isEmpty && Misc.corrected w == some s
    | _ => false
  | .sourceGoalVP => t.cat == ph .VP && sourceGoal t
  | .sourceGoalPP => t.cat == ph .PP && sourceGoal t
  | k =>
    let s := match k with
      | .hyphen => "-" | .dash => "–" | .slash => "/" | _ => "to"
    rangeMarker t && (pair t).any fun (_,b) =>
      (wrapper b).any fun (m,_) => spelling .Coordinator s m

#print axioms every_coordinate
end Bank.Coord

namespace Bank.Coord
open Graph Construction Gaps

-- §5.4.1. On full inputs verify the indicated modifier itself. A
-- different AdvP somewhere in the first coordinate cannot witness it.
def negativeAdvP (t : Tree) :=
  t.cat == ph .AdvP && (Misc.tokens t).any fun ws =>
    match (ws.filterMap Misc.corrected).map String.toLower with
    | "not"::_ => true
    | _ => false

def negativePair (t : Tree) (site : Path) (fronted : Bool) :=
  notOnly t site fronted && (pair t).any fun (a,_) =>
    if fronted then
      site.isEmpty && (daughters a).any (fun e => roleIs .Prenucleus e && negativeAdvP e.2)
    else (atPath a site).any fun u =>
      (daughters u).any (fun e => roleIs .Mod e && negativeAdvP e.2)

-- §5.2.7. A peripheral modifier can occur below the marker or a
-- supplement can attach directly to the marked constituent.
def expansion (t : Tree) (path : Path) (supplement : Bool) :=
  markedBy t coordinator && (positions t).any fun p =>
    p.path == path && p.tree.cat == ph .AdvP &&
    p.incoming == some (.simple (if supplement then .Supplement else .Mod)) &&
    p.ancestors.head?.any (fun a => a.tree.cat == t.cat) &&
    (supplement || p.ancestors.any (fun a => a.incoming == some (.simple .Head) &&
      a.path.length == 1 && a.tree.cat == t.cat))

-- §5.3.2. Explicitly allow an unmarked remnant where coordination is
-- asyndetic. A direct GAP never stands in for the omitted predication.
def remnantGroup (t : Tree) :=
  group t && noViolation t && match daughters t with
  | (_,a)::rest => (clause a || remnants a) && rest.all fun (_,b) =>
    match wrapper b with
    | some (m,h) => m.cat == coordinator && remnants h
    | none => remnants b
  | _ => false

-- A gap occupying the second coordinate is distinct from a shared
-- postnucleus with gaps internal to each coordinate.
def endAttachment (host : Tree) (site : Path) :=
  postposedCoordinate host && match daughters host with
  | [(_,h),(_,z)] => (atPath h site).any fun c =>
    group c && (daughters c).getLast?.any fun e =>
      e.2.cat == .one .gap && e.2.info.idx == z.info.idx
  | _ => false

end Bank.Coord
