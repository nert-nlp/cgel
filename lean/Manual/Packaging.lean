import Manual.Dependency
import Manual.Lexical

/-! §§3.4–5. A reading identifies the constituents independently of
their labels. All paths start at the selected host, counting supplements.
Lexical licensing, voice and information structure remain judgments. -/
namespace Bank.Packaging
open Graph Construction Dependency

def direct (t : Tree) (p : Path) (f : Fn) :=
  p.length == 1 && (site t p).any (fun x => x.incoming == some (.simple f))

-- Follow Head only. A PredComp in a second, embedded complement
-- cannot supply the predicate of the selected catenative clause.
def headChain (fs : List Frame) :=
  fs.all fun a => atHead a && (a.tree.cat == ph .VP || clause a.tree)

def predicationAt (v : Tree) (kind : Predication) (p : Path) :=
  v.cat == ph .VP && (site v p).any fun x =>
    x.incoming == some (.simple .PredComp) && match kind,x.ancestors with
    | .direct, [_] => true
    | .withAs, [pp,_] =>
      pp.incoming == some (.simple .Comp) && pp.tree.cat == ph .PP &&
      match daughters pp.tree with
      | [(.simple .Head,h),(.simple .PredComp,_)] =>
        spelling .P "as" h || spelling .P "As" h
      | _ => false
    | .catenative, vp::rest =>
      vp.tree.cat == ph .VP && atHead vp && match rest.reverse with
      | _::c::fs => c.incoming == some (.simple .Comp) &&
          c.tree.cat == ph .Clause && headChain fs
      | _ => false
    | _,_ => false

theorem predicate_role {v k p} (ok : predicationAt v k p) :
    ∃ x, site v p = some x ∧ x.incoming = some (.simple .PredComp) := by
  cases e : site v p with
  | none => simp [predicationAt,e] at ok
  | some x =>
    simp only [predicationAt,e,Option.any_some,Bool.and_eq_true] at ok
    exact ⟨x,rfl,beq_iff_eq.mp ok.2.1⟩

-- (32) and (33). Compare against an independently identified
-- complement inventory. Only the immediate VP is counted.
def slots (t : Tree) (test : Role → Bool) :=
  (positions t).filterMap fun x =>
    if x.path.length == 1 && x.incoming.any test then some x.path else none

def existentialAt (v : Tree) (displaced : Path) (others : List Path) :=
  existential v && direct v displaced .DisplacedSubj &&
  slots v (· == .simple .DisplacedSubj) == [displaced] &&
  slots v (fun r => internal r && r != .simple .DisplacedSubj) == others

def extraposedAt (v : Tree) (p : Path) :=
  extraposition v && direct v p .ExtraposedSubj

theorem inventory {v d ps} (ok : existentialAt v d ps) :
    slots v (· == .simple .DisplacedSubj) = [d] ∧
    slots v (fun r => internal r && r != .simple .DisplacedSubj) = ps := by
  simp [existentialAt] at ok
  exact ⟨ok.1.2,ok.2⟩

-- An explicit nonfinite head in an expanded tree. The analyst
-- distinguishes infinitival VB from other uses of the plain form.
def nonfiniteHead (x : Position) :=
  atHead x.toFrame && headChain x.ancestors.dropLast && match x.tree with
  | .word c w _ => (c == .V || c == .Vaux) &&
    [some "VB",some "VBG",some "VBN"].contains w.xpos
  | _ => false

inductive Tail where
  | relative (gap : Path) (basic : Fn)
  | nonfinite (verb : Path)
  deriving Repr, DecidableEq

-- The analyst identifies the focus and tail by paths. In (35) the
-- inversion gap in the nucleus does not count against the tail.
def cleftAt (t : Tree) (focus post : Path) (k : Tail) :=
  clause t && direct t post .Postnucleus &&
  (match daughters t with
   | [(.simple .Head,n),(.simple .Postnucleus,_)] => clause n
   | _ => false) &&
  (site t focus).any fun a => (site t post).any fun b =>
    a.incoming == some (.simple .PredComp) && a.tree.cat != .one .gap &&
    a.ancestors.head?.any (·.tree.cat == ph .VP) &&
    headChain a.ancestors.dropLast && b.tree.info.idx.isNone &&
    match k with
    | .relative g f => verifies t g ⟨focus,post,f,.antecedent⟩
    | .nonfinite verb => b.tree.cat == ph .Clause &&
      !(positions b.tree).any (·.tree.cat == .one .gap) &&
      inside post verb && (site b.tree (verb.drop post.length)).any nonfiniteHead

theorem nonfinite_tail {t focus post verb}
    (ok : cleftAt t focus post (.nonfinite verb)) :
    ∃ b, site t post = some b ∧ b.tree.info.idx = none ∧
      ∀ x ∈ positions b.tree, x.tree.cat ≠ .one .gap := by
  cases h : site t post with
  | none => simp [cleftAt,h] at ok
  | some b =>
    cases a : site t focus with
    | none => simp [cleftAt,h,a] at ok
    | some x =>
      simp [cleftAt,h,a] at ok
      exact ⟨b,rfl,ok.2.1.2,ok.2.2.1.1.2⟩

theorem relative_tail {t focus post gap f}
    (ok : cleftAt t focus post (.relative gap f)) :
    verifies t gap ⟨focus,post,f,.antecedent⟩ := by
  cases h : site t post with
  | none => simp [cleftAt,h] at ok
  | some b =>
    cases a : site t focus with
    | none => simp [cleftAt,h,a] at ok
    | some x =>
      simp only [cleftAt,h,a,Option.any_some,Bool.and_eq_true] at ok
      exact ok.2.2

#print axioms nonfinite_tail
#print axioms relative_tail

-- §§2.2.4, 3.5.6. A stranded preposition and an internalised
-- complement are independent. Either list can be empty.
def strands (v : Tree) := (positions v).filterMap fun x =>
  if x.path.length == 1 && x.tree.cat == ph .PPstrand then some x.path else none

def internalised (v : Tree) (p : Path) :=
  direct v p .Comp && (site v p).any (·.tree.cat != ph .PPstrand)

-- Diagrams may omit XPOS. A complete submission independently requires
-- the tag. Select the participial VP, not a higher passive auxiliary.
def participle (v : Tree) := (positions v).any fun x =>
  atHead x.toFrame && headChain x.ancestors.dropLast && match x.tree with
  | .word .V w _ => w.xpos.isNone || w.xpos == Lexical.tag (.verb .pastParticiple)
  | _ => false

def passiveAt (v : Tree) (comps stranded : List Path) :=
  v.cat == ph .VP && participle v && comps.eraseDups == comps && comps.all (fun p => internalised v p && !stranded.contains p) &&
  strands v == stranded && stranded.all (fun p => direct v p .Comp)

theorem passive_roles {v comps stranded} (ok : passiveAt v comps stranded) :
    (∀ p ∈ comps, direct v p .Comp ∧ p ∉ stranded) ∧
    strands v = stranded ∧ ∀ p ∈ stranded, direct v p .Comp := by
  simp only [passiveAt,Bool.and_eq_true,List.all_eq_true,beq_iff_eq] at ok
  refine ⟨?_,ok.1.2,ok.2⟩
  intro p hp
  have h := ok.1.1.2 p hp
  simp [internalised] at h
  exact ⟨h.1.1,h.2⟩

#print axioms predicate_role
#print axioms inventory
#print axioms passive_roles

def dislocationAt (t : Tree) (p : Path) :=
  clause t && direct t p .Supplement && (site t p).any (·.tree.cat != .one .gap)

-- Keep the earlier single-slot interface. Its slot counts core
-- daughters. Convert it to a raw position before checking the reading.
def passiveSlot (v : Tree) (i : Nat) (strand : Bool) :=
  (slots v (fun r => !isSupplement r))[i]?.any fun p =>
    let ps := strands v
    (!ps.isEmpty) == strand && passiveAt v [p] ps

def cleftReading (t : Tree) (relative : Bool) :=
  (positions t).any fun a => a.incoming == some (.simple .PredComp) &&
    (slots t (· == .simple .Postnucleus)).any fun post =>
      (positions t).any fun x => inside post x.path &&
        if relative then match x.incoming with
          | some (.simple f) => x.tree.cat == .one .gap && cleftAt t a.path post (.relative x.path f)
          | _ => false
        else atHead x.toFrame && cleftAt t a.path post (.nonfinite x.path)

end Bank.Packaging
