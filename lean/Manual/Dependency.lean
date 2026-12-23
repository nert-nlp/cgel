import Manual.CoordContext

/-! Chapter 4. A witness names the actual basic position, overt endpoint
and search domain. Paths count all daughters. This is annotation evidence,
not an extra feature of the .cgel serialization. -/
namespace Bank.Dependency
open Graph Construction Gaps

def site (t : Tree) (p : Path) := (positions t).find? (fun x => x.path == p)

def inside (outer inner : Path) :=
  outer.length < inner.length && inner.take outer.length == outer

def separate (a b : Path) :=
  a != b && !inside a b && !inside b a

def sameIndex (a b : Tree) :=
  a.cat != .one .gap && b.cat == .one .gap && a.info.idx.isSome && a.info.idx == b.info.idx

inductive Source where
  | preposed | postposed | auxiliary | whRelative | fusedRelative
  | antecedent | hollow | delayed | coordinate | otherAntecedent
  deriving Repr, DecidableEq

structure Witness where
  overt : Path
  domain : Path
  basic : Fn
  source : Source
  deriving Repr, DecidableEq

def sisters (a d : Position) :=
  a.ancestors.head?.any fun p => d.ancestors.head?.any (fun q => q.path == p.path)

def across (a d : Position) (r : Fn) :=
  sisters a d && a.incoming == some (.simple r) && atHead d.toFrame &&
    (if r == .Postnucleus then d.path < a.path else a.path < d.path)

def sourceOK (a d g : Position) (k : Source) : Bool :=
  match k with
  | .preposed => across a d .Prenucleus
  | .postposed => across a d .Postnucleus
  | .auxiliary => across a d .Prenucleus && clause d.tree &&
      (a.tree.cat == .one (.lex .Vaux) || coordinatedAux a.tree) &&
      g.incoming == some (.simple .Head) && g.ancestors.head?.any (·.tree.cat == ph .VP)
  | .whRelative | .fusedRelative =>
    across a d (if k == .whRelative then .Prenucleus else .HeadPrenucleus) &&
    clause d.tree && a.ancestors.head?.any (·.tree.cat == ph .ClauseRel)
  | .antecedent => separate a.path d.path && d.tree.cat == ph .ClauseRel
  | .hollow => separate a.path d.path && clause d.tree
  | .delayed => across a d .Postnucleus && Coord.group d.tree &&
    a.ancestors.head?.any (fun p => Gaps.delayed p.tree)
  | .coordinate => across a d .Postnucleus && g.incoming == some (.simple .Coordinate) &&
    g.ancestors.head?.any (fun p => Coord.group p.tree)
  | .otherAntecedent => separate a.path d.path

def relation (a d g : Position) (w : Witness) :=
  a.path == w.overt && d.path == w.domain && inside d.path g.path &&
  separate a.path g.path && g.incoming == some (.simple w.basic) &&
  sameIndex a.tree g.tree && sourceOK a d g w.source

def verifies (t : Tree) (gap : Path) (w : Witness) : Bool :=
  match site t w.overt,site t w.domain,site t gap with
  | some a,some d,some g => relation a d g w
  | _,_,_ => false

-- A gap assignment is checked in the original sentence, including
-- nested extranuclear material as in (40).
def root (x : Position) := (x.ancestors.getLast?.map (·.tree)).getD x.tree

def atGap (x : Position) (w : Witness) := verifies (root x) x.path w

theorem endpoints {t gap w} (h : verifies t gap w) :
    ∃ a d g i, site t w.overt = some a ∧ site t w.domain = some d ∧ site t gap = some g ∧
      inside d.path g.path ∧ g.incoming = some (.simple w.basic) ∧
      a.tree.cat ≠ .one .gap ∧ g.tree.cat = .one .gap ∧
      a.tree.info.idx = some i ∧ g.tree.info.idx = some i := by
  unfold verifies at h
  split at h
  · rename_i a d g ea ed eg
    simp [relation,sameIndex] at h
    obtain ⟨⟨⟨⟨⟨_,inner⟩,_⟩,role⟩,⟨⟨⟨overt,isGap⟩,idx⟩,eq⟩⟩,_⟩ := h
    cases e : a.tree.info.idx with
    | none => simp [e] at idx
    | some i => exact ⟨a,d,g,i,ea,ed,eg,inner,role,overt,isGap,e,eq.symm.trans e⟩
  · contradiction

#print axioms endpoints
end Bank.Dependency

namespace Bank.Dependency
open Graph Construction Gaps

-- §4.5.1. Each Clause_rel needs a dependency of its own. An entire
-- dependency nested inside a modifier cannot discharge it. An interior
-- Clause_rel may inherit its anchor from an enclosing relative layer.
def front (f : Position) :=
  f.incoming == some (.simple .Prenucleus) || f.incoming == some (.simple .HeadPrenucleus)

def ownFront (r a : Position) :=
  front a && a.ancestors.head?.any (·.path == r.path)

def relativeLink (r a g : Position) :=
  sameIndex a.tree g.tree && inside r.path g.path && separate a.path g.path &&
    (if (daughters r.tree).any (fun e => roleIs .Prenucleus e || roleIs .HeadPrenucleus e)
     then ownFront r a else separate r.path a.path)

def satisfied (ps : List Position) (r : Position) :=
  r.tree.cat != ph .ClauseRel ||
  ps.any fun g => g.tree.cat == .one .gap && inside r.path g.path &&
    ps.any (fun a => relativeLink r a g)

def missingRelatives (t : Tree) :=
  let ps := positions t
  (ps.filter (fun r => !satisfied ps r)).map (·.path)

theorem relative_iff (t : Tree) :
    missingRelatives t = [] ↔ ∀ r ∈ positions t, satisfied (positions t) r := by
  simp [missingRelatives]

theorem relative_has_gap {t : Tree} (h : missingRelatives t = []) {r : Position}
    (mem : r ∈ positions t) (rel : r.tree.cat = ph .ClauseRel) :
    ∃ g ∈ positions t, g.tree.cat = .one .gap ∧ inside r.path g.path ∧
      ∃ a ∈ positions t, relativeLink r a g := by
  have ok := (relative_iff t).mp h r mem
  simpa [satisfied,rel,and_assoc] using ok

-- §§4.2, 4.4. Tie both sides of movement to particular endpoints.
-- SDI has two nested clause layers and different front and rear indices.
def movement (t : Tree) (side : Side) (basic : Fn) (gap : Path) :=
  let ps := positions t
  let role := match side with | .pre => Fn.Prenucleus | .post => Fn.Postnucleus
  let source := match side with | .pre => Source.preposed | .post => Source.postposed
  moved t side basic && (ps.find? (·.path == gap)).any fun g =>
    ps.any fun a => a.path.length == 1 && a.incoming == some (.simple role) &&
      ps.any fun d => d.path.length == 1 && relation a d g ⟨a.path,d.path,basic,source⟩

def doubleInversion (t : Tree) (basic : Fn) (dependent subject : Path) :=
  sdi t basic && movement t .pre basic dependent &&
  (positions t).any fun a => a.path.length == 2 && a.incoming == some (.simple .Postnucleus) &&
    (positions t).any fun d => verifies t subject ⟨a.path,d.path,.Subj,.postposed⟩ &&
      subject.length == d.path.length + 1 && inside d.path dependent

-- §4.5.2. The caller identifies the interrogative phrase. In situ
-- requires an overt ordinary position without inversion at this level.
def question (t : Tree) (phrase : Path) (f : Fn) (gap : Option Path) :=
  clause t && (site t phrase).any fun a => match gap with
  | some p => openFront t f && a.path.length == 1 && front a && movement t .pre f p
  | none => !a.ancestors.any (fun p => sai p.tree) && a.incoming == some (.simple f) &&
    (match a.tree.cat with | .one (.phrase _) | .one .coordination => true | _ => false) &&
    a.tree.info.idx.isNone &&
    f != .Prenucleus && f != .Postnucleus && f != .HeadPrenucleus

-- §4.5.3. Select both the embedded domain and the actual gap.
def hollowAt (t : Tree) (antecedent embedded gap : Path) (f : Fn) :=
  verifies t gap ⟨antecedent,embedded,f,.hollow⟩

-- §§4.7–8. The analyst supplies the non-visible distinction. Nothing
-- here assigns a fictitious index to a controlled or raised subject.
inductive NoGap where
  | comparative (f : Fn)
  | infinitivalSubject | participialSubject
  | elliptical (fs : List Fn)
  deriving Repr, DecidableEq

def absence (t : Tree) : NoGap → Bool
  | .comparative f => noGapAt t f
  | .infinitivalSubject | .participialSubject => subjectless t
  | .elliptical fs => Misc.omitted t fs

-- A distinct dependency may still involve one of the two nodes.
def noCoreferenceIndex (t : Tree) (a b : Path) :=
  a != b && (site t a).any fun x => (site t b).any fun y =>
    x.tree.cat != .one .gap && y.tree.cat != .one .gap &&
    (x.tree.info.idx.isNone || x.tree.info.idx != y.tree.info.idx)

#print axioms relative_has_gap
end Bank.Dependency
