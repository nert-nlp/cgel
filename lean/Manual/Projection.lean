import Manual.Lexical

/-! §§2.2.1, 2.4.3, 3.1.4(1), 4.3 and Appendix A. Inspect actual
ancestors, without rewriting the category or index of any constituent. -/
namespace Bank.Projection
open Graph Construction

inductive Case where
  | incompatibleHead | ordinary | nonProjecting | flat | source | quotedObject
  | missingInnerVP | badSource | inverted | coordinateVP | printedVP | missingProjection | unlinkedAux | hidden
  deriving Repr, DecidableEq

-- A zero-derived nominal is headed by the source expression only in
-- the morphological sense. Its immediate branches are Compounding.
def sourceHost (f : Frame) : Bool :=
  f.tree.cat == ph .Nom && Lexical.sourcesOK ((daughters f.tree).map (fun e => e.2.cat)) &&
    (daughters f.tree).all (roleIs .Compounding)

def sourceContext : List Frame → Bool
  | n::rest => sourceHost n && atHead n &&
      (nominalHosts rest).any (fun g => g.tree.cat == ph .NP)
  | _ => false

-- The pronoun object in (3) is a direct daughter of a VP source.
-- No general exemption for arbitrary descendants of a quotation.
def quoted (x : Position) : Bool :=
  x.tree.cat == .one (.lex .Npro) && x.incoming == some (.simple .Obj) &&
  match x.ancestors with
  | v::rest => v.tree.cat == ph .VP && v.incoming == some (.simple .Compounding) &&
    sourceContext rest
  | _ => false

def flatParent (c : Lex) (p : Frame) :=
  p.tree.cat == .one (.lex c) && (flatChecks c (daughters p.tree)).isEmpty

-- Identify the particular auxiliary token under an unmodified VP.
-- A coordinated VP can itself occur inside Marker + Head.
def unaryAux (f : Frame) := Gaps.auxiliaryVP f.tree

def coordinated : List Frame → Bool
  | v::parent::rest =>
    if !unaryAux v then false
    else if v.incoming == some (.simple .Coordinate) then
      parent.tree.cat == .one .coordination
    else atHead v && parent.tree.cat == ph .VP &&
      parent.incoming == some (.simple .Coordinate) &&
      rest.head?.any (·.tree.cat == .one .coordination) &&
      (match daughters parent.tree with
       | [(.simple .Marker,_),(.simple .Head,_)] => true
       | _ => false)
  | _ => false

-- §3.1.1 explicitly requires a unary VP even inside the marked
-- coordinate. Apply this only to a VP coordinate, not the direct
-- ordinal adjective under Marker + Head in (5).
def missingInnerVP (x : Position) : Bool :=
  x.incoming == some (.simple .Coordinate) && x.tree.cat == ph .VP &&
  match daughters x.tree with
  | [(.simple .Marker,_),(.simple .Head,h)] =>
    h.cat == .one (.lex .V) || h.cat == .one (.lex .Vaux)
  | _ => false

-- B.1 indexes the VP and B.2 shows the corresponding bare Vaux.
-- Require the inversion link before diagnosing this specific discrepancy.
def printed (x : Position) : Bool :=
  x.incoming == some (.simple .Prenucleus) && unaryAux x.toFrame &&
  x.ancestors.head?.any fun p =>
    clause p.tree && match daughters p.tree with
    | [(.simple .Prenucleus,_),(.simple .Head,b)] =>
      clause b && linked x.tree b .Head (some (ph .VP))
    | _ => false

def lexical (x : Position) (c : Lex) : Case :=
  match x.incoming,x.ancestors with
  | some (.simple .Flat),p::_ =>
    if flatParent c p then .flat else .missingProjection
  | some (.simple .Compounding),_ =>
    if sourceContext x.ancestors then .source else .missingProjection
  | some (.simple .Prenucleus),p::_ =>
    if c == .Vaux then
      if inversion p.tree then .inverted else .unlinkedAux
    else if (projects c).isNone then .nonProjecting else .missingProjection
  | some r,p::_ =>
    if (projects c).isNone then .nonProjecting
    else if quoted x then .quotedObject
    else if !projected c r p.tree.cat then .missingProjection
    else if c == .Vaux && coordinated x.ancestors then .coordinateVP
    else .ordinary
  | _,_ => if (projects c).isNone then .nonProjecting else .missingProjection

-- §2.2, including fn. 7. Look through intervening coordinations only
-- when they themselves carry the Head role (possibly via nesting).
def headHost : Option Role → List Frame → Option Phrase
  | some (.simple .Head),p::ps =>
    match p.tree.cat with
    | .one (.phrase k) => some k
    | .one .coordination => headHost p.incoming ps
    | _ => none
  | some (.simple .Coordinate),p::ps =>
    if p.tree.cat == .one .coordination then headHost p.incoming ps else none
  | _,_ => none

def compatible (p : Phrase) : Cat → Bool
  | .one (.phrase q) =>
    q == p || (p == .NP && q == .Nom) ||
    ((p == .Clause || p == .ClauseRel) && (q == .Clause || q == .ClauseRel || q == .VP)) ||
    ((p == .PP || p == .PPstrand) && (q == .PP || q == .PPstrand))
  | .one (.lex c) => (projects c).isSome && projected c (.simple .Head) (ph p)
  -- GAPs, nonce rows and groups have independent structural checks.
  | _ => true

def badHead (x : Position) :=
  (headHost x.incoming x.ancestors).any fun p => !compatible p x.tree.cat

def classify (x : Position) : Case :=
  match x.tree with
  | .triangle .. => .hidden
  | _ =>
    if badHead x then .incompatibleHead
    else if x.incoming == some (.simple .Compounding) && !sourceContext x.ancestors then .badSource
    else match x.tree with
    | .node (.one (.lex c)) es _ =>
      if (flatChecks c (core es)).isEmpty then lexical x c else .missingProjection
    | .word c .. => lexical x c
    | _ =>
      if missingInnerVP x then .missingInnerVP
      else if printed x then .printedVP
      else if x.incoming == some (.simple .Prenucleus) && unaryAux x.toFrame then .unlinkedAux
      else .ordinary

def acceptable : Case → Bool
  | .incompatibleHead | .missingInnerVP | .badSource | .missingProjection | .unlinkedAux | .hidden | .printedVP => false
  | _ => true

def issues (t : Tree) : List (Path × Case) :=
  (positions t).filterMap fun x =>
    let k := classify x
    if acceptable k then none else some (x.path,k)

theorem clear_iff (t : Tree) :
    issues t = [] ↔ ∀ x ∈ positions t, acceptable (classify x) := by
  simp [issues]

theorem bare_iff (p : Frame) (ps : List Frame) (path : Path) (w : Token) (i : Info) :
    acceptable (classify ⟨⟨path,some (.simple .Prenucleus),.word .Vaux w i⟩,p::ps⟩) ↔
    inversion p.tree := by
  simp [classify,lexical,badHead,headHost]
  cases inversion p.tree <;> decide

theorem printed_excluded {x : Position} (h : classify x = .printedVP) :
    acceptable (classify x) = false := by rw [h]; rfl

#print axioms clear_iff
#print axioms bare_iff
end Bank.Projection

namespace Bank.Projection
open Graph Construction

-- For projective lexemes, recover the positive structural reason for
-- acceptance. Inversion is listed separately from the ordinary Head.
def license (x : Position) (c : Lex) : Bool :=
  match x.incoming,x.ancestors with
  | some (.simple .Flat),p::_ => flatParent c p
  | some (.simple .Compounding),_ => sourceContext x.ancestors
  | some (.simple .Prenucleus),p::_ => c == .Vaux && inversion p.tree
  | some r,p::_ => quoted x || projected c r p.tree.cat
  | _,_ => false

theorem lexical_iff (x : Position) (c : Lex) (h : (projects c).isSome) :
    acceptable (lexical x c) ↔ license x c := by
  have hp : (projects c).isNone = false := by
    cases e : projects c <;> simp [e] at h ⊢
  unfold lexical license
  split <;> simp [hp] <;> grind [acceptable]

theorem word_license (t : Tree) (ok : issues t = []) (x : Position)
    (mem : x ∈ positions t) {c : Lex} {w : Token} {i : Info}
    (word : x.tree = .word c w i) (h : (projects c).isSome) : license x c := by
  have accepted := (clear_iff t).mp ok x mem
  apply (lexical_iff x c h).mp
  simp only [classify,word] at accepted
  split at accepted
  · contradiction
  · split at accepted
    · contradiction
    · exact accepted

theorem head_license (t : Tree) (ok : issues t = []) (x : Position)
    (mem : x ∈ positions t) {p : Phrase} (host : headHost x.incoming x.ancestors = some p) :
    compatible p x.tree.cat := by
  have accepted := (clear_iff t).mp ok x mem
  apply Classical.byContradiction
  intro h
  have bad : badHead x := by simp [badHead,host]; exact Bool.eq_false_iff.mpr h
  unfold classify at accepted
  split at accepted
  · contradiction
  · split at accepted <;> contradiction

#print axioms head_license
#print axioms word_license
end Bank.Projection
