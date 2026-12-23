import Manual.Gaps
import Manual.Nonce

/-! CGELBank v1.2, chapter 5, pp. 51–67. Select a construction and
check its visible structure alongside Bank.audit. A failed template
does not exclude another reading. Interior triangles remain opaque. -/
namespace Bank.Coord
open Construction Gaps

-- §§5.1–2. A marked coordinate has an internal Head. The coordination
-- itself has Coordinate edges. Supplements never change their count.
def group (t : Tree) : Bool :=
  t.cat == .one .coordination && (daughters t).length >= 2 &&
    (daughters t).all coordinateOK

def pair (t : Tree) : Option (Tree × Tree) :=
  if group t then match daughters t with
    | [(_,a),(_,b)] => some (a,b)
    | _ => none
  else none

def wrapper (t : Tree) : Option (Tree × Tree) :=
  match daughters t with
  | [(.simple .Marker,m),(.simple .Head,h)] =>
    if h.cat == t.cat then some (m,h) else none
  | _ => none

def markedBy (t : Tree) (c : Cat) : Bool :=
  (wrapper t).any fun p => p.1.cat == c

def coordinator := Cat.one (.lex .Coordinator)

def basic (t : Tree) : Bool :=
  (pair t).any fun (a,b) =>
    (match a.cat,b.cat with
     | .one (.phrase _),.one (.phrase _) => true
     | _,_ => false) && !has .Marker a && markedBy b coordinator

-- §5.4.3. The marker of this NP coordinate is written one level lower.
def etcNP (t : Tree) :=
  t.cat == ph .NP && match daughters t with
    | [(.simple .Head,n)] => n.cat == ph .Nom && match daughters n with
      | [(.simple .MarkerHead,w)] => w.cat == coordinator && markerHeadOK w
      | _ => false
    | _ => false

def etcFinal (t : Tree) : Bool :=
  group t && (daughters t).getLast?.any (fun e => etcNP e.2)

def asyndetic (t : Tree) : Bool :=
  group t && (daughters t).all (fun e => !has .Marker e.2 && !has .MarkerHead e.2 && !etcNP e.2)

theorem two_or_more {t : Tree} (h : group t) : 2 ≤ (daughters t).length := by
  simp [group] at h
  exact h.1.2

theorem marked_has {t : Tree} {c : Cat} (h : markedBy t c) : has .Marker t := by
  unfold markedBy wrapper at h
  split at h
  · rename_i _ _ eq
    unfold has
    rw [eq]
    rfl
  · contradiction

theorem basic_marked {t : Tree} (h : basic t) : asyndetic t = false := by
  unfold basic pair at h
  split at h
  · split at h
    · rename_i _ _ _ _ eq
      simp only [Option.any_some, Bool.and_eq_true] at h
      unfold asyndetic
      rw [eq]
      simp [marked_has h.2]
    · contradiction
  · contradiction

def ofCategory (t : Tree) (c : Cat) : Bool :=
  group t && (daughters t).all fun e => e.2.cat == c

-- (59), (61–63). Identify the shared dependent separately from its
-- interpretation. In (65) the relative attaches at NP instead of Nom.
def shared (host : Tree) (category : Cat) (dep : Fn) : Bool :=
  match daughters host with
  | [(.simple .Head,h),(r,_)] | [(r,_),(.simple .Head,h)] =>
    r == .simple dep && dep != .Head && ofCategory h category
  | _ => false

def delayedNP (t : Tree) : Bool :=
  t.cat == ph .NP && delayed t && match daughters t with
  | [(_,c),(_,d)] => ofCategory c (ph .NP) && d.cat == ph .PP
  | _ => false

def externalRelative (t : Tree) : Bool :=
  t.cat == ph .NP && shared t (ph .NP) .Mod && match daughters t with
  | [_,(.simple .Mod,m)] => m.cat == ph .ClauseRel
  | _ => false

def internalPP (t : Tree) : Bool :=
  t.cat == ph .Nom && match daughters t with
  | [(.simple .Head,c),(r,d)] => ofCategory c (ph .Nom) && d.cat == ph .PP &&
    (r == .simple .Comp || r == .simple .Mod)
  | _ => false

def initialMarker (t : Tree) : Bool :=
  (match t.cat with | .one (.phrase _) => true | _ => false) && markedBy t coordinator

def layeredGroup (t : Tree) : Bool :=
  (pair t).any fun (a,b) =>
    a.cat == .one .coordination && b.cat == .one .coordination &&
    (wrapper b).any fun (m,h) => m.cat == coordinator && group h

def correlative (t : Tree) : Bool :=
  (pair t).any fun (a,b) => markedBy a (ph .DP) && markedBy b coordinator

def stacked (t : Tree) : Bool :=
  correlative t && (daughters t).all fun e =>
    (wrapper e.2).any fun (_,h) => markedBy h (.one (.lex .Sdr))

def expanded (t : Tree) : Bool :=
  (wrapper t).any fun (m,h) => m.cat == coordinator && has .Mod h && has .Head h

-- §5.3.1. A nonce function combines columns of nonce rows.
def rightNonce (e : Edge) : Bool :=
  group e.2 && Nonce.infer e.2 == some e.1 && (nonceCheck e).isEmpty && noViolation e.2

theorem right_unique {t : Tree} {a b : Role} (ha : rightNonce (a,t)) (hb : rightNonce (b,t)) :
    a = b := by
  simp [rightNonce] at ha hb
  exact Option.some.inj (ha.1.1.2.symm.trans hb.1.1.2)

#print axioms right_unique

-- §5.3.2. Gapping leaves remnants. Do not insert a GAP to stand
-- for the omitted sequence. Independent dependencies may occur inside.
def remnants (t : Tree) : Bool :=
  (row t).any fun fs => fs.head? == some .Subj && fs.length >= 2 &&
    !(daughters t).any (fun e => e.2.cat == .one .gap)

def gapped (t : Tree) : Bool :=
  (pair t).any fun (a,b) =>
    (clause a || remnants a) && (wrapper b).any fun (m,h) =>
      m.cat == coordinator && remnants h && noViolation t

-- §§5.3.3–4. Delayed constituents are checked by Gaps.delayed.
-- In (80) the gap itself has function Coordinate.
def postposedCoordinate (t : Tree) : Bool :=
  match daughters t with
  | [(.simple .Head,h),(.simple .Postnucleus,z)] =>
    h.cat == t.cat && linked z h .Coordinate (some (.one .coordination))
  | _ => false

-- (81–82), (88). A supplement may have a lexical sister to Marker.
-- No such relaxation is made by wrapper for marked coordinates.
def supplementAt (t : Tree) (i : Nat) : Bool :=
  match t with
  | .node _ es _ => es[i]?.any fun e => roleIs .Supplement e &&
    match daughters e.2 with
    | [(.simple .Marker,m),(.simple .Head,_)] => m.cat == coordinator
    | _ => false
  | _ => false

-- §5.4.1. Caller selects the not-only reading and the modifier's
-- parent in the first coordinate. Inversion is handled independently.
def notOnly (t : Tree) (path : List Nat) (inverted : Bool) : Bool :=
  (pair t).any fun (a,b) =>
    clause a && clause b &&
    ((wrapper b).any (fun (m,_) => spelling .Coordinator "but" m) || asyndetic t) &&
    if inverted then triggersSAI a .Mod
    else (atPath a path).any fun u => (daughters u).any fun e =>
      roleIs .Mod e && e.2.cat == ph .AdvP

def whether (e : Edge) : Bool :=
  e.1 == .nonce ⟨.Marker,[]⟩ ⟨.Prenucleus,[]⟩ [] &&
  (pair e.2).any fun (a,b) =>
    (spelling .Sdr "whether" a || spelling .Sdr "Whether" a || spelling .Sdr "WHETHER" a) &&
    (match b.cat with | .one (.phrase _) => true | _ => false) && markedBy b coordinator

-- (87). Test the two PP alternatives separately. The caller supplies
-- the reading and chooses the enclosing VP or PP.
def headedByP (s : String) (t : Tree) : Bool :=
  t.cat == ph .PP && (daughters t).any fun e => roleIs .Head e && spelling .P s e.2

def goalPair (a b : Tree) : Bool :=
  (headedByP "from" a && headedByP "to" b) ||
  (headedByP "to" a && headedByP "from" b)

def sourceGoal (t : Tree) : Bool :=
  if t.cat == ph .VP then
    match (daughters t).filter (roleIs .Comp) with
    | [(_,a),(_,b)] => goalPair a b
    | _ => false
  else t.cat == ph .PP && (daughters t).any fun e => roleIs .Comp e && goalPair t e.2

def rangeMarker (t : Tree) : Bool :=
  (pair t).any fun (a,b) => !has .Marker a && (wrapper b).any fun (m,_) =>
    ["-","–","/","to"].any fun s => spelling .Coordinator s m

end Bank.Coord
