import Manual.Attachment
import Manual.Dependency

/-! §§3.1.2–4. Additional constraints on expanded nodes, applied after
the ordinary headedness checks. Keep the exception in (15) explicit.
Construction.daughters excludes peripheral edges. -/
namespace Bank.Branching
open Construction Graph

def doublePP (t : Tree) :=
  t.cat == ph .PP && match daughters t with
  | [(.simple .Head,p),(.simple .Obj,n),(.simple .Comp,q)] =>
    p.cat == .one (.lex .P) && n.cat == ph .NP && q.cat == ph .PP
  | _ => false

-- §§3.1.2 and 4.2.2. Allow more than one intervening post-head
-- modifier. At the bottom the gap immediately follows Head, even with
-- further complements. The input measure counts only the spine.
def afterMods (cat : Cat) (i : String) (f : Fn) : Nat → Tree → Bool
  | 0,_ => false
  | n+1,t => t.cat == cat && match daughters t with
    | [(.simple .Head,h),(.simple .Mod,_)] => afterMods cat i f n h
    | (.simple .Head,_)::(.simple r,.gap info)::_ => r == f && info.idx == some i
    | _ => false

def postposed (t : Tree) (f : Fn) :=
  internal (.simple f) && match daughters t with
  | [(.simple .Head,mid),(.simple .Postnucleus,d)] =>
    mid.cat == t.cat && d.cat != .one .gap && d.info.idx.any fun i =>
      match daughters mid with
      | [(.simple .Head,h),(.simple .Mod,_)] => afterMods t.cat i f (positions h).length h
      | _ => false
  | _ => false

def later (t : Tree) := [.Obj,.ObjDir,.ObjInd,.Comp,.PredComp,.Particle,.DisplacedSubj].any
  (fun f => postposed t f)

-- §3.1.4(3) concerns the complement and modification layers. Other
-- chapters license marker wrappers, right nonce dependents and delayed
-- material. These must have their own shapes, never an arbitrary label.
def vpLevel (t : Tree) :=
  let es := daughters t
  if es.length ≤ 1 then true
  else if compLevel es then !es.any (fun e => roleIs .Head e && vpCompChild e.2)
  else if es.length != 2 then false
  else if has .Mod t then has .Head t
  else match es with
  | [(.simple .Head,h),(.simple .ExtraposedSubj,_)]
  | [(.simple .Head,h),(.simple .ExtraposedObj,_)] => h.cat == ph .VP
  | [(.simple .Marker,_),(.simple .Head,_)] => true
  | [(.simple .Head,_),(.simple .CompInd,_)] => true
  | [(.simple .Head,_),(.simple .Postnucleus,_)] =>
    later t || Gaps.delayed t || Coord.postposedCoordinate t
  | [(.simple .Head,_),(.nonce a b rest,group)] => Coord.rightNonce (.nonce a b rest,group)
  | _ => false

-- Flat and Compounding are word-internal. A Nom built entirely
-- from Compounding daughters is non-headed (§2.4.3).
def binaryDomain (t : Tree) := match t.cat with
  | .one (.phrase p) => p != Phrase.VP && !(daughters t).all (roleIs .Compounding)
  | _ => false

def valid (t : Tree) :=
  (!binaryDomain t || (daughters t).length ≤ 2 || doublePP t) &&
  (t.cat != ph .VP || vpLevel t) &&
  (!has .ExtraposedObj t || t.cat == ph .VP)

def issues (t : Tree) := (positions t).filterMap fun x =>
  if valid x.tree then none else some x.path

theorem clear_iff (t : Tree) : issues t = [] ↔ ∀ x ∈ positions t, valid x.tree := by
  simp [issues]

theorem binary_or_pp {t : Tree} (ok : valid t) (dom : binaryDomain t) :
    (daughters t).length ≤ 2 ∨ doublePP t := by
  simp [valid,dom] at ok
  exact ok.1.1

theorem no_stacked {t : Tree} (ok : valid t) (vp : t.cat = ph .VP)
    (multi : 1 < (daughters t).length) (cs : compLevel (daughters t)) :
    ∀ e ∈ daughters t, roleIs .Head e → vpCompChild e.2 = false := by
  simp [valid,vp,vpLevel,Nat.not_le.mpr multi,cs] at ok
  exact fun (r,b) => ok.2 r b

#print axioms binary_or_pp
#print axioms no_stacked
end Bank.Branching
