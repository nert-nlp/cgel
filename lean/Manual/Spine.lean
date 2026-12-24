import Manual.FileAudit

/-! Infrastructure for reconstruction. Relate the preorder walker to actual
indexed edges, local head counts and the primary outgoing arcs. -/
namespace Bank.Spine
open Graph Sharing Construction

def edges : Tree → List Edge
  | .node _ es _ => es
  | _ => []

def lookup (root : Tree) (p : Path) : Option Tree :=
  p.foldl (fun t i => t.bind fun u => (edges u)[i]?.map Prod.snd) (some root)

def Clean (ds : List Diagnostic) := ds.any (fun d => d.finding.hard) = false

def main (e : Edge) := !isSupplement e.1 && isHead e.1

theorem nomCount {es : List Edge} {b : Bool} (h :
    (localChecks (ph .Nom) es b).any Finding.hard = false) :
    (es.filter main).length ≤ 1 := by
  have eq : es.filter main = (core es).filter fun e => isHead e.1 := by
    unfold main; simp [core,List.filter_filter,Bool.and_comm]
  rw [eq]
  by_cases short : (core es).length ≤ 1
  · exact Nat.le_trans (List.length_filter_le _ _) short
  have many : ((core es).length == 1) = false := by simp; omega
  simp only [localChecks,ph,phraseChecks,List.any_append,Bool.or_eq_false_iff] at h
  have aux := h.2
  split at aux
  all_goals simp only [List.any_append,Bool.or_eq_false_iff] at aux
  · rename_i c
    have z := aux.1
    simp [requireB,Finding.hard] at z
    have empty : ((core es).filter fun e => isHead e.1) = [] := by
      apply List.filter_eq_nil_iff.mpr
      rintro ⟨r,t⟩ he hr
      by_cases hh : r = .simple .Compounding
      · subst r; contradiction
      · exact Bool.noConfusion (z (.error .compound) r t he hh rfl)
    simp [empty]
  · have z := aux.2
    simp only [headed,List.any_append,Bool.or_eq_false_iff] at z
    have c := z.1.1.1.1.1.1.1.1.1.2
    simp [requireB,many,Finding.hard] at c
    omega

theorem single {es : List Edge} {i j : Nat} {a b : Edge}
    (n : (es.filter main).length ≤ 1) (x : es[i]? = some a)
    (y : es[j]? = some b) (ha : main a) (hb : main b) : i = j ∧ a = b := by
  induction es generalizing i j with
  | nil => simp at x
  | cons e es ih =>
    by_cases h : main e
    · simp [List.filter,h] at n
      have forbid : ∀ (k : Nat) (c : Edge), es[k]? = some c → main c → False := by
        intro k c hc hm
        obtain ⟨hk,rfl⟩ := List.getElem?_eq_some_iff.mp hc
        exact Bool.noConfusion (hm.symm.trans (n _ _ (List.getElem_mem hk)))
      cases i <;> cases j <;> simp at x y
      · exact ⟨rfl,x.symm.trans y⟩
      · exact (forbid _ _ y hb).elim
      · exact (forbid _ _ x ha).elim
      · exact (forbid _ _ x ha).elim
    · simp [List.filter,h] at n
      cases i <;> cases j <;> simp at x y
      · exact (h (x.symm ▸ ha)).elim
      · exact (h (x.symm ▸ ha)).elim
      · exact (h (y.symm ▸ hb)).elim
      · obtain ⟨rfl,rfl⟩ := ih n x y
        exact ⟨rfl,rfl⟩

def prims (ps : List Position) := ps.filterMap primary
theorem count (anc : List Frame) (f : Frame) (i : Nat) (es : List Edge) :
    (core es).length ≤ (outgoing (prims (walkEdges (f::anc) f.path i es)) f.path).length := by
  induction es generalizing i with
  | nil => simp [core]
  | cons e es ih =>
    obtain ⟨r,t⟩ := e
    have step := ih (i+1)
    have eq : isSupplement (splitRole r).1 = isSupplement r := by
      cases r with
      | nonce => rfl
      | simple u => cases u <;> rfl
    cases t <;> (
    rw [walkEdges,walk]
    simp [prims,primary,outgoing,core] at step ⊢
    cases h : isSupplement r <;> simp [h,List.filter,eq] <;> omega
    )
    all_goals simp

structure Good (root : Tree) (f : Frame) : Prop where
  found : lookup root f.path = some f.tree
  mem : ∃ anc, (⟨f,anc⟩ : Position) ∈ positions root
  heads : isNom f → ((edges f.tree).filter main).length ≤ 1
  degree : (core (edges f.tree)).length ≤ (outgoing (prims (positions root)) f.path).length

def Step (f g : Frame) := ∃ i r, g.incoming = some r ∧
    g.path = f.path ++ [i] ∧ (edges f.tree)[i]? = some (r,g.tree)

def History (root : Tree) (g : Frame) : List Frame → Prop
  | [] => True
  | p::ps => Good root p ∧ Step p g ∧ History root p ps


variable {root : Tree} {x : Position}
mutual
theorem visit (t : Tree) (anc : List Frame) (p : Path) (b : Option Role)
    (look : lookup root p = some t) (clean : Clean (inspectAt b p t))
    (sub : (walk anc p b t).Sublist (positions root)) (past : History root ⟨p,b,t⟩ anc)
    (hx : x ∈ walk anc p b t) : History root x.toFrame x.ancestors := by
  cases t with
  | node c es a =>
    let f : Frame := ⟨p,b,.node c es a⟩
    rw [walk] at hx sub
    rcases List.mem_cons.mp hx with rfl|hx
    · exact past
    have tail := (List.sublist_cons_self _ _).trans sub
    simp only [Clean,inspectAt,List.any_append,Bool.or_eq_false_iff,List.any_map] at clean
    have good : Good root f := by
      refine ⟨look,⟨anc,sub.subset (by simp [f])⟩,?_,?_⟩
      · intro hn
        have eq : c = ph .Nom := by simpa [isNom,f,Tree.cat] using hn
        subst c
        exact nomCount clean.1.1
      · exact Nat.le_trans (count anc f 0 es)
          (List.Sublist.length_le (List.Sublist.filter _ (List.Sublist.filterMap primary tail)))
    exact descend es f anc 0 good past rfl clean.2 tail hx
  | _ => simp [walk] at hx; subst x; exact past

theorem descend (es : List (Role × Tree)) (f : Frame) (anc : List Frame) (i : Nat)
    (good : Good root f) (past : History root f anc)
    (drop : (edges f.tree).drop i = es) (clean : Clean (inspectEdges f.path i es))
    (sub : (walkEdges (f::anc) f.path i es).Sublist (positions root))
    (hx : x ∈ walkEdges (f::anc) f.path i es) : History root x.toFrame x.ancestors := by
  cases es with
  | nil => simp [walkEdges] at hx
  | cons e es =>
    obtain ⟨r,t⟩ := e
    rw [walkEdges] at sub hx
    simp only [Clean,inspectEdges,List.any_append,Bool.or_eq_false_iff] at clean
    rcases List.mem_append.mp hx with h|h
    · have get : (edges f.tree)[i]? = some (r,t) := by
        have h0 : ((edges f.tree).drop i)[0]? = some (r,t) := by rw [drop]; rfl
        rw [List.getElem?_drop,Nat.add_zero] at h0; exact h0
      have look := good.found
      unfold lookup at look
      exact visit t (f::anc) (f.path ++ [i]) (some r)
        (by simp [lookup,List.foldl_append,look,get]) clean.1
        ((List.sublist_append_left _ _).trans sub)
        ⟨good,⟨i,r,rfl,rfl,get⟩,past⟩ h
    · exact descend es f anc (i+1) good past
        (by rw [← List.drop_drop,drop]; rfl) clean.2 ((List.sublist_append_right _ _).trans sub) h
end

theorem history (ok : noViolation root) (hx : x ∈ positions root) :
    History root x.toFrame x.ancestors := by
  simp only [noViolation,check,Bool.not_eq_true',List.any_append,Bool.or_eq_false_iff] at ok
  exact visit root [] [] none rfl ok.2 (.refl _) trivial hx

theorem member {f g : Frame} {r : Role} (s : Step f g) (h : g.incoming = some r)
    (k : isSupplement r = false) : (r,g.tree) ∈ core (edges f.tree) := by
  obtain ⟨i,_,e,_,get⟩ := s
  cases e.symm.trans h
  obtain ⟨hi,eq⟩ := List.getElem?_eq_some_iff.mp get
  exact List.mem_filter.mpr ⟨eq ▸ List.getElem_mem hi,by simp [k]⟩

theorem next_unique {f g a b : Frame} {r s : Role} (gf : Good root f) (gg : Good root g)
    (hf : isNom f) (eq : f.path = g.path)
    (sa : Step f a) (sb : Step g b) (ea : a.incoming = some r) (eb : b.incoming = some s)
    (hr : main (r,a.tree)) (hs : main (s,b.tree)) : a.path = b.path ∧ r = s := by
  have same := gf.found
  rw [eq,gg.found] at same
  obtain ⟨i,_,e,p,get⟩ := sa
  obtain ⟨j,_,e',p',get'⟩ := sb
  cases e.symm.trans ea
  cases e'.symm.trans eb
  rw [Option.some.inj same] at get'
  obtain ⟨ij,rs⟩ := single (gf.heads hf) get get' hr hs
  exact ⟨by rw [p,p',ij,eq],(Prod.mk.inj rs).1⟩

inductive Via (root : Tree) : Frame → Path → Prop
  | stop {f g} : Good root f → isNom f → Step f g →
      g.incoming = some (.simple .ModHead) → Via root f g.path
  | more {f g p} : Good root f → isNom f → Step f g → atHead g →
      Via root g p → Via root f p

theorem Via.unique {f g : Frame} {p q : Path} (v : Via root f p) (w : Via root g q)
    (h : f.path = g.path) : p = q := by
  induction v generalizing g with
  | stop a b c d =>
    cases w with
    | stop e _ i j => exact (next_unique a e b h c i d j rfl rfl).1
    | more e _ i j _ =>
      have bad := (next_unique a e b h c i d (beq_iff_eq.mp j) rfl rfl).2
      contradiction
  | more a b c d _ ih =>
    cases w with
    | stop e _ i j =>
      have bad := (next_unique a e b h c i (beq_iff_eq.mp d) j rfl rfl).2
      contradiction
    | more e _ i j k =>
      exact ih k (next_unique a e b h c i (beq_iff_eq.mp d) (beq_iff_eq.mp j) rfl rfl).1

def Origin (root : Tree) (a : Arc) :=
  ∃ f : Frame, Good root f ∧ f.path = a.parent ∧
    (isNom f → (a.fn = .simple .Mod ∧ Via root f a.child ∧
      ∃ g, Step f g ∧ atHead g ∧ isNom g) ∨
      a.fn = .simple .Head ∧ ∃ g, Step f g ∧ g.incoming = some (.simple .Mod))

theorem climb {g f : Frame} {ps : List Frame} {p : Path}
    (past : History root g ps) (hd : atHead g) (ng : isNom g)
    (v : Via root g p) (mem : f ∈ nominalHosts ps) :
    Origin root ⟨f.path,.simple .Mod,p⟩ := by
  induction ps generalizing g with
  | nil => simp [nominalHosts] at mem
  | cons u us ih =>
    obtain ⟨good,st,hist⟩ := past
    rw [nominalHosts] at mem
    split at mem
    · rename_i np
      simp at mem
      subst f
      exact ⟨u,good,rfl,by simp [isNom,beq_iff_eq.mp np,ph]⟩
    split at mem
    · rename_i nu
      have cont := Via.more good nu st hd v
      rcases List.mem_cons.mp mem with rfl|h
      · exact ⟨_,good,rfl,fun _ => Or.inl ⟨rfl,cont,g,st,hd,ng⟩⟩
      split at h
      · exact ih hist (by assumption) nu cont h
      · contradiction
    contradiction

theorem detOnly (ps : List Frame) :
    ((nominalHosts ps).filter (·.tree.cat == ph .NP)).length ≤ 1 := by
  induction ps with
  | nil => simp [nominalHosts]
  | cons p ps ih =>
    rw [nominalHosts]
    split
    · simp [List.filter, *]
    · rename_i no
      split
      · rw [List.filter_cons_of_neg (p := fun x : Frame => x.tree.cat == ph .NP) no]
        split
        · exact ih
        · simp
      · simp

def FromNom (root : Tree) (a : Arc) :=
  Origin root a ∧ a.fn = .simple .Mod ∧
    ∃ f, Good root f ∧ f.path = a.parent ∧ isNom f

theorem uniqueSmall {α : Type} {as : List α} {a b : α}
    (n : as.length ≤ 1) (m : a ∈ as) (k : b ∈ as) : a = b := by
  cases as with
  | nil => contradiction
  | cons x xs =>
    simp at n
    subst xs
    simp at m k
    exact m.trans k.symm

theorem nominalMem {p : Frame} {ps : List Frame} {f : Frame}
    (h : History root p ps) (m : f ∈ nominalHosts ps) : Good root f := by
  induction ps generalizing p with
  | nil => contradiction
  | cons u us ih =>
    obtain ⟨good,_,past⟩ := h
    rw [nominalHosts] at m
    split at m
    · simp at m; exact m.symm ▸ good
    split at m
    · rcases List.mem_cons.mp m with rfl|m
      · exact good
      split at m
      · exact ih past m
      · contradiction
    contradiction

theorem modIncoming (h : extra x = some .Mod) :
    x.incoming = some (.simple .ModHead) := by
  unfold extra at h
  cases e : x.incoming with
  | none => simp [e] at h
  | some r =>
    cases r with
    | nonce => simp [e,splitRole] at h
    | simple f => cases f <;> first | rfl | simp [e,splitRole] at h

theorem classify {a : Arc} (past : History root x.toFrame x.ancestors)
    (ha : a ∈ candidates x) :
    Origin root a ∧ ((candidates x).length ≤ 1 ∨ FromNom root a) := by
  unfold candidates at ha ⊢
  cases ex : extra x with
  | none => simp [ex] at ha
  | some u =>
    rw [ex] at ha
    obtain ⟨f,m,rfl⟩ := List.mem_map.mp ha
    rw [List.length_map]
    unfold hosts at m ⊢
    rw [ex] at m ⊢
    cases anc : x.ancestors with
    | nil => simp [anc] at m
    | cons p ps =>
      cases ps with
      | nil => simp [anc] at m
      | cons g gs =>
        rw [anc] at past m
        obtain ⟨gp,sx,gg,sp,hist⟩ := past
        cases u <;> dsimp only at m ⊢ <;> try contradiction
        case Det =>
          split at m
          · rename_i yes
            obtain ⟨mf,eq⟩ := List.mem_filter.mp m
            have gf := nominalMem (p := p) (ps := g::gs) (root := root) ⟨gg,sp,hist⟩ mf
            exact ⟨⟨f,gf,rfl,by simp [isNom,beq_iff_eq.mp eq,ph]⟩,
              Or.inl (by simpa [yes] using detOnly (g::gs))⟩
          · contradiction
        case Mod =>
          split at m
          · rename_i yes
            obtain ⟨np,hp⟩ := Bool.and_eq_true_iff.mp yes
            obtain ⟨mf,nf⟩ := List.mem_filter.mp m
            have tail : History root p (g::gs) := ⟨gg,sp,hist⟩
            have o := climb tail hp np (Via.stop gp np sx (modIncoming ex)) mf
            exact ⟨o,Or.inr ⟨o,rfl,f,nominalMem tail mf,rfl,nf⟩⟩
          · contradiction
        case Head =>
          split at m
          · rename_i yes
            simp at m; subst f
            exact ⟨⟨g,gg,rfl,fun _ => Or.inr ⟨rfl,p,sp,beq_iff_eq.mp
              (Bool.and_eq_true_iff.mp yes).1⟩⟩,Or.inl (by simp [yes])⟩
          contradiction
        case Marker =>
          constructor
          · split at m
            · contradiction
            split at m
            · split at m
              · rename_i yes
                simp at m; subst f
                have cat := beq_iff_eq.mp (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp yes).1).1).2
                exact ⟨g,gg,rfl,by simp [isNom,cat,ph]⟩
              contradiction
            split at m
            · rename_i yes
              simp at m; subst f
              have cat := beq_iff_eq.mp (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp yes).1).1).2
              exact ⟨g,gg,rfl,by simp [isNom,cat,ph]⟩
            contradiction
          · left; split <;> first | simp | skip
            split <;> split <;> simp

end Bank.Spine
