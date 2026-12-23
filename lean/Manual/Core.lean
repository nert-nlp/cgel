import Std

/-! CGELBank v1.2 (2305.17347v3), §§2.2, 2.5, 3.1, Appendix B.
Ordered primary representation. Functions occur only on edges. Sharing
and coindexation are distinct. Only the former uses compound labels. -/
namespace Bank

inductive Lex where
  | N | Npro | V | Vaux | Adj | Adv | P | D | Int | Sdr | Coordinator
  deriving Repr, DecidableEq

inductive Phrase where
  | Nom | NP | VP | Clause | ClauseRel | AdjP | AdvP | PP | PPstrand | DP | IntP
  deriving Repr, DecidableEq

inductive Atom where
  | lex (x : Lex) | phrase (p : Phrase) | coordination | gap
  deriving Repr, DecidableEq

inductive Cat where
  | one (a : Atom)
  | nonce (first second : Atom) (more : List Atom)
  deriving Repr, DecidableEq

-- Figure 2.2. Internal taxonomy headings are not labels.
inductive Fn where
  | Head | Mod | Supplement | Vocative | Coordinate | Flat | Compounding | Marker
  | Det | Comp | CompInd | Subj | Postnucleus | Prenucleus | Particle
  | Obj | ObjInd | ObjDir | ExtraposedObj | ExtraposedSubj | DisplacedSubj | PredComp
  | HeadPrenucleus | MarkerHead | ModHead | DetHead
  deriving Repr, DecidableEq

-- A list of alternatives per position represents slash notation in §2.5.4.
structure Slot where
  first : Fn
  alternatives : List Fn := []
  deriving Repr, DecidableEq

inductive Role where
  | simple (f : Fn)
  | nonce (first second : Slot) (more : List Slot)
  deriving Repr, DecidableEq

structure Info where
  idx : Option String := none
  note : Option String := none
  deriving Repr, DecidableEq

-- The local reference parser interleaves :subp with Appendix B's :subt.
inductive Segment where
  | token (s : String) | punct (s : String)
  deriving Repr, DecidableEq

structure Token where
  text : Option String
  correct : Option String := none
  lemma : Option String := none
  xpos : Option String := none
  subtokens : List Segment := []
  before : List String := []
  after : List String := []
  deriving Repr, DecidableEq

inductive Tree where
  | word (x : Lex) (token : Token) (info : Info)
  | gap (info : Info)
  | node (c : Cat) (edges : List (Role × Tree)) (info : Info)
  | triangle (c : Cat) (caption : String) (info : Info) -- omitted interiors, §3.1.1 n.1
  deriving Repr

def Tree.cat : Tree → Cat
  | .word x .. => .one (.lex x)
  | .gap .. => .one .gap
  | .node c .. | .triangle c .. => c

def Tree.info : Tree → Info
  | .word _ _ i | .gap i | .node _ _ i | .triangle _ _ i => i

def ph (p : Phrase) : Cat := .one (.phrase p)
abbrev Edge := Role × Tree
def edge (f : Fn) (t : Tree) : Edge := (.simple f,t)
def branch (p : Phrase) (es : List Edge) : Tree := .node (ph p) es {}
def leaf (x : Lex) (s : String) : Tree := .word x {text := some s} {}
def head (t : Tree) := edge .Head t

def projects : Lex → Option Phrase
  | .N | .Npro => some .Nom
  | .V | .Vaux => some .VP
  | .Adj => some .AdjP
  | .Adv => some .AdvP
  | .D => some .DP
  | .P => some .PP
  | .Int => some .IntP
  | .Sdr | .Coordinator => none

def isHead (r : Role) : Bool :=
  [.Head,.DetHead,.ModHead,.MarkerHead].any fun f => r == .simple f

def isSupplement (r : Role) : Bool := r == .simple .Supplement || r == .simple .Vocative
def core (es : List Edge) := es.filter fun e => !isSupplement e.1

theorem supplement_invariant (es : List Edge) (t : Tree) :
    core (es ++ [edge .Supplement t]) = core es := by
  unfold core
  rw [List.filter_append]
  change core es ++ [] = core es
  exact List.append_nil _

inductive Fault where
  | flat | compound | nonceShape | nonceFunction | xpos | indirect | empty | terminal | projection | heads | npHead | clauseHead | arity
  | relative | markerHead | misplaced | modifier | unary | vpLayer | coordinates | nominalFusion | token
  deriving Repr, DecidableEq

inductive Pending where
  | layerReading | vpException | interior | gapLink | fusion | morphology | coordination | nonce | marker | ppFrame
  deriving Repr, DecidableEq

inductive Finding where
  | error (f : Fault) | review (p : Pending)
  deriving Repr, DecidableEq

def requireB (ok : Bool) (f : Fault) : List Finding := if ok then [] else [.error f]
def Finding.hard : Finding → Bool
  | .error _ => true
  | .review _ => false

-- §§2.3, 6.2.1–2. Missing XPOS is permitted in diagrams. Validate
-- supplied tag classes, leaving correspondence to the actual form open.
def tokenChecks (x : Lex) (w : Token) : List Finding :=
  let formOK := match w.text, w.correct with
    | none, none | none, some "" => false
    | _, _ => true
  let tagOK := match w.xpos with
    | none => true
    | some "MD" => x == .Vaux
    | some t => if x == .V || x == .Vaux then
        ["VBP","VBZ","VBD","VB","VBG","VBN"].contains t
      else t == "CD" || t == "LS"
  requireB formOK .token ++ requireB tagOK .xpos

def internal (r : Role) : Bool :=
  [.Obj,.ObjDir,.ObjInd,.Comp,.Particle,.PredComp,.DisplacedSubj].any fun f => r == .simple f

def compLevel (es : List Edge) : Bool :=
  let xs := core es
  xs.any (fun e => internal e.1) && xs.all (fun e => isHead e.1 || internal e.1)

def vpCompChild : Tree → Bool
  | .node (.one (.phrase .VP)) es _ => compLevel es
  | _ => false

def projected (x : Lex) (r : Role) (c : Cat) : Bool :=
  match projects x with
  | none => true
  | some p =>
    (x == .Vaux && r == .simple .Prenucleus && (c == ph .Clause || c == ph .ClauseRel)) ||
    (r == .simple .Head && (c == ph p || (x == .P && c == ph .PPstrand)))

def projection (c : Cat) (e : Edge) : List Finding :=
  match e.2.cat with
  | .one (.lex x) =>
    if e.1 == .simple .Flat || e.1 == .simple .Compounding then [.review .morphology]
    else if e.1 == .simple .MarkerHead then [.review .fusion]
    else requireB (projected x e.1 c) .projection
  | _ => []

def checkHead (c : Cat) (e : Edge) : List Finding :=
  let k := e.2.cat
  if k == .one .coordination then [.review .coordination]
  else if k == .one .gap then [.review .gapLink]
  else if c == ph .NP then requireB (k == ph .Nom || k == ph .NP) .npHead
  else if c == ph .Clause || c == ph .ClauseRel then
    requireB (k == ph .VP || k == ph .Clause || k == ph .ClauseRel) .clauseHead
  else []

def marked (e : Edge) : List Finding :=
  match e.1 with
  | .nonce .. => [.review .nonce]
  | .simple .HeadPrenucleus | .simple .MarkerHead | .simple .DetHead | .simple .ModHead => [.review .fusion]
  | .simple .Marker => [.review .marker]
  | _ => []

mutual
def modSpine : Tree → Bool
  | .node (.one (.phrase .Nom)) es _ => modPath es
  | _ => false
def modPath : List (Role × Tree) → Bool
  | [] => false
  | (r,t)::es => r == .simple .ModHead || (r == .simple .Head && modSpine t) || modPath es
end

-- §§3.2.3, B.2. Count the shared head once at its higher parent.
-- In (23) an NP supplies the head of Nom. In (24–26) categories match.
def sharedRelative (c : Cat) : Edge → Bool
  | (.simple .Mod, .node (.one (.phrase .ClauseRel)) es _) =>
    match core es with
    | [(.simple .HeadPrenucleus,h),(.simple .Head,body)] =>
      (body.cat == ph .ClauseRel || body.cat == ph .Clause) &&
      ((c == ph .Nom && h.cat == ph .NP) ||
        ([.PP,.AdjP,.AdvP].any fun p => c == ph p && h.cat == c))
    | _ => false
  | _ => false

def containsShared : Edge → Bool
  | (_, .node _ es _) => es.any fun e => e.1 == .simple .HeadPrenucleus
  | _ => false

def roleIs (f : Fn) (e : Edge) := e.1 == .simple f

-- §3.2.4. Check lexical identity. Full coordination and stranding
-- contexts are still reviewed. Abbreviations may have detached punctuation.
def markerHeadOK : Tree → Bool
  | .word x w _ =>
    let s := w.correct.orElse fun _ => w.text
    (x == .Coordinator && [some "etc.",some "etc",some "Etc.",some "Etc"].contains s) ||
    (x == .Sdr && [some "to",some "To"].contains s)
  | _ => false

def placement (c : Cat) (xs : List Edge) : List Finding :=
  let vp := c == ph .VP
  let outside := xs.any (fun e => roleIs .DisplacedSubj e || roleIs .ExtraposedSubj e)
  let relative := xs.any (roleIs .HeadPrenucleus)
  let marker := xs.all fun e => !roleIs .MarkerHead e || markerHeadOK e.2
  requireB (!outside || vp) .misplaced ++
  requireB (!relative || c == ph .ClauseRel) .relative ++
  requireB marker .markerHead ++
  requireB (!xs.any (roleIs .ExtraposedSubj) ||
    (xs.length == 2 && xs.any (fun e => roleIs .Head e && e.2.cat == ph .VP))) .vpLayer

-- §3.1.4(2), literal condition. Even (13) matches, so surface this as
-- review and leave hard rejection to the narrower unary check (7).
def layered (c : Cat) (xs : List Edge) : Bool :=
  xs.any fun e => match e with
    | (.simple .Head, .node k ds _) =>
      k == c && (core ds).any fun d => match d.2.cat with
        | .one (.lex _) => true
        | _ => false
    | _ => false

def vpFrame (xs : List Edge) : List Finding :=
  if xs.length <= 1 || compLevel xs || xs.any (roleIs .Mod) ||
    xs.any (roleIs .ExtraposedSubj) || xs.any (roleIs .ExtraposedObj) then []
  else if xs.any (fun e => roleIs .Subj e || roleIs .Det e) then [.error .vpLayer]
  else [.review .vpException]

def headed (c : Cat) (xs : List Edge) : List Finding :=
  let hs := xs.filter fun e => isHead e.1
  let pp := c == ph .PP || c == ph .PPstrand
  let doublePP := pp && xs.length == 3 && xs.any (fun e => e.1 == .simple .Obj) &&
    xs.any (fun e => e.1 == .simple .Comp)
  let unary := match hs with
    | [h] => xs.length == 1 && h.2.cat == c
    | _ => false
  -- §3.1.4(7). In the stranded-to analysis the higher VP receives
  -- Marker from the shared Sdr. Graph.hosts checks the clause context.
  let stranded := c == ph .VP && hs.any fun e => match e.2 with
    | .node (.one (.phrase .VP)) ds _ => match core ds with
      | [(.simple .MarkerHead,w)] => w.cat == .one (.lex .Sdr) && markerHeadOK w
      | _ => false
    | _ => false
  let vacancy := stranded || (c == ph .Nom && hs.any (fun e => modSpine e.2))
  let fused := xs.any fun e => e.1 == .simple .DetHead || e.1 == .simple .ModHead
  let vp := c == ph .VP
  let shared := xs.length == 1 && xs.any (sharedRelative c)
  placement c xs ++ (if vp then vpFrame xs else []) ++
  requireB (!xs.any containsShared || shared) .relative ++
  requireB (hs.length == 1 || shared) .heads ++ hs.flatMap (checkHead c) ++
  requireB (!fused || c == ph .Nom) .nominalFusion ++
  requireB (!(xs.length == 1 && hs.any (fun e => e.2.cat == .one .coordination))) .coordinates ++
  requireB (!xs.any (fun e => e.1 == .simple .CompInd) || xs.length == 2) .indirect ++
  requireB (!unary || vacancy) .unary ++
  requireB (!xs.any (fun e => e.1 == .simple .Mod) || shared || xs.length == 2) .modifier ++
  requireB (xs.length <= 2 || doublePP || (vp && compLevel xs)) .arity ++
  requireB (!(vp && compLevel xs && hs.any (fun e => vpCompChild e.2))) .vpLayer ++
  (if doublePP then [.review .ppFrame] else [])

def coordinateOK (e : Edge) : Bool :=
  e.1 == .simple .Coordinate && match e.2 with
    | .word .Sdr w _ => [some "whether", some "Whether", some "WHETHER"].contains (w.correct.orElse fun _ => w.text)
    | .word .. | .node (.one (.lex _)) .. | .triangle (.one (.lex _)) .. => false
    | _ => true

-- §§2.2.3, 2.5.4. A marked coordinate can wrap a nonce with
-- Marker + Head as in (73). Compare columns in coordinate order.
-- §2.2.3. A simple nonce category lists its immediate constituents.
-- A marked wrapper repeats the category of its head (§5.3).
def Nonce.category (es : List Edge) : Option Cat := do
  match core es with
  | [(.simple .Marker,_),(.simple .Head,h)] =>
    match h.cat with
    | .nonce .. => some h.cat
    | _ => none
  | ds =>
    guard (!ds.any (fun e => isHead e.1))
    let atoms ← ds.mapM fun (_,t) => match t.cat with
      | .one a => some a
      | _ => none
    let a::b::more := atoms | none
    return .nonce a b more

def nonceShape (c : Cat) (xs : List Edge) : List Finding :=
  match c with
  | .nonce .. => requireB (Nonce.category xs == some c) .nonceShape
  | _ => []

theorem nonce_unique {xs : List Edge} {a b c d : Atom} {us vs : List Atom}
    (h : nonceShape (.nonce a b us) xs = []) (k : nonceShape (.nonce c d vs) xs = []) :
    Cat.nonce a b us = Cat.nonce c d vs := by
  simp [nonceShape,requireB] at h k
  exact Option.some.inj (h.symm.trans k)

-- Retain the inner row of a marked nonce even if there are peripheral
-- daughters before, between or after Marker and Head.
mutual
def row : Tree → Option (List Fn)
  | .node (.nonce ..) es _ =>
    match rowEdges es with
    | [(.simple .Marker,_),(.simple .Head,inner)] => inner
    | xs => xs.mapM fun e => match e.1 with
      | .simple f => some f
      | _ => none
  | _ => none

def rowEdges : List (Role × Tree) → List (Role × Option (List Fn))
  | [] => []
  | (r,t)::es => if isSupplement r then rowEdges es else (r,row t)::rowEdges es
end

def slotMatches (s : Slot) (fs : List Fn) : Bool :=
  let alternatives := s.first :: s.alternatives
  fs == alternatives || (s.alternatives.isEmpty && fs.all (· == s.first))

def nonceCheck (e : Edge) : List Finding :=
  match e with
  | (.nonce a b more, .node (.one .coordination) es _) =>
    match (core es).mapM (fun x => row x.2) with
    | none => [.review .nonce]
    | some rows =>
      let slots := a::b::more
      let arity := rows.all fun r => r.length == slots.length
      let columns := slots.mapIdx fun i s => slotMatches s (rows.filterMap fun r => r[i]?)
      requireB (arity && columns.all id) .nonceFunction
  | _ => []

-- §2.4.3. Flat is internal to a lexical node. A zero-derived
-- nominal can consist entirely of Compounding daughters, even just one.
def flatChecks (x : Lex) (xs : List Edge) : List Finding :=
  if xs.any (fun e => e.1 == .simple .Flat) then
    requireB ((x == .N || x == .D) && xs.length >= 2 && xs.all (fun e =>
      e.1 == .simple .Flat && e.2.cat == .one (.lex x))) .flat
  else [.review .morphology]

def phraseChecks (c : Cat) (xs es : List Edge) (derived : Bool) : List Finding :=
  if xs.any (fun e => e.1 == .simple .Compounding) then
    requireB (c == ph .Nom && xs.all (fun e => e.1 == .simple .Compounding)) .compound ++
      [.review .morphology]
  else
    let ps := es.flatMap fun e =>
      if derived && c == ph .VP && e.1 == .simple .Obj && e.2.cat == .one (.lex .Npro)
      then [Finding.review .morphology] -- diagram (3), p.12
      else projection c e
    requireB (!xs.any (fun e => e.1 == .simple .Flat)) .flat ++ ps ++ headed c xs

def localChecks (c : Cat) (es : List Edge) (derived := false) : List Finding :=
  let xs := core es
  let common := requireB (!xs.isEmpty) .empty ++ es.flatMap (fun e => marked e ++ nonceCheck e)
  common ++ match c with
  | .one .gap => [.error .terminal]
  | .one (.lex x) => flatChecks x xs
  | .nonce .. => nonceShape c xs ++ [.review .nonce]
  | .one .coordination =>
    -- §5.2.5 also has a marked Coordination wrapping another one.
    let wrap := xs.length == 2 && xs.any (fun e => e.1 == .simple .Marker) &&
      xs.any (fun e => e.1 == .simple .Head && e.2.cat == .one .coordination)
    requireB (wrap || (xs.length >= 2 && xs.all coordinateOK)) .coordinates ++ [.review .coordination]
  | .one (.phrase _) => phraseChecks c xs es derived

structure Diagnostic where
  path : List Nat
  finding : Finding
  deriving Repr, DecidableEq

mutual
def inspectAt (incoming : Option Role) (path : List Nat) (t : Tree) : List Diagnostic :=
  let here := fun (fs : List Finding) => fs.map fun f => Diagnostic.mk path f
  match t with
  | .word x w _ => here (tokenChecks x w)
  | .gap _ => here [.review .gapLink]
  | .triangle .. => here [.review .interior]
  | .node c es _ =>
    here (localChecks c es (incoming == some (.simple .Compounding))) ++
      (if incoming != some (.simple .Coordinate) && layered c es then
        here [.review .layerReading] else []) ++
      inspectEdges path 0 es
def inspectEdges (path : List Nat) (i : Nat) : List (Role × Tree) → List Diagnostic
  | [] => []
  | (r,t)::es => inspectAt (some r) (path ++ [i]) t ++ inspectEdges path (i+1) es
end

-- §2.2.1 applies to a lexical root too.
def check (t : Tree) : List Diagnostic :=
  let root := match t.cat with
    | .one (.lex x) => if (projects x).isSome then [Diagnostic.mk [] (.error .projection)] else []
    | _ => []
  root ++ inspectAt none [] t
def WellFormedCore (t : Tree) : Prop := check t = []
def noViolation (t : Tree) := !(check t).any fun d => d.finding.hard

theorem clear_noViolation {t : Tree} (h : WellFormedCore t) : noViolation t := by
  unfold WellFormedCore at h
  simp [noViolation, h]
end Bank

namespace Bank
/-- §§2.4.4, 2.5.3. Apply to a constituent independently identified
as a factor followed by a magnitude. The lexical choice among D, N and Adj
is an input. No automatic numeral recognition. -/
def factorMagnitude (t : Tree) : Bool :=
  match t with
  | .node c es _ =>
    match core es with
    | [(.simple .Mod, factor), (.simple .Head, magnitude)] =>
      (factor.cat == ph .DP || factor.cat == .one .coordination) &&
        ((c == ph .DP && magnitude.cat == .one (.lex .D)) ||
         (c == ph .Nom && magnitude.cat == .one (.lex .N)) ||
         (c == ph .AdjP && magnitude.cat == .one (.lex .Adj)))
    | _ => false
  | _ => false

/-- A lexical head of a phrase with no intervening daughter must
project, even if a later diagnostic is also pending. -/
theorem projection_required (x : Lex) (p : Phrase) (h : projects x = some p)
    (c : Cat) (w : Token) (i : Info)
    (ok : projection c (head (.word x w i)) = []) :
    c = ph p ∨ (x = .P ∧ c = ph .PPstrand) := by
  simp [projection, head, edge, Tree.cat, projected, h, requireB] at ok
  by_cases eq : c = ph p
  · exact .inl eq
  · exact .inr (ok eq)
end Bank
