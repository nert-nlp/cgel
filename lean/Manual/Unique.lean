import Manual.Spine

namespace Bank.Spine
open Graph Sharing Construction
variable {root : Tree} {xs ys : List Arc} {a b : Arc}

theorem origin_of_mem (ok : noViolation root) (v : valid root xs)
    (ha : a ∈ xs) : Origin root a := by
  have h := resolved v
  simp only [resolves,Bool.and_eq_true,beq_iff_eq,List.all_eq_true] at h
  obtain ⟨i,hi,rfl⟩ := List.mem_iff_getElem.mp ha
  have hp : i < (targets root).length := h.1.2 ▸ hi
  have z := h.2 ((targets root)[i],xs[i]) (List.mem_iff_getElem.mpr
    ⟨i,by rw [List.length_zip]; omega,by simp⟩)
  exact (classify (history ok (List.mem_filter.mp (List.getElem_mem hp)).1)
    (List.contains_iff_mem.mp z)).1

theorem unary {f g : Frame} (good : Good root f) (nom : isNom f)
    (st : Step f g) (hd : atHead g) (ng : isNom g)
    (v : valid root xs) (ha : a ∈ xs) (par : f.path = a.parent) (fn : a.fn = .simple .Mod) :
    sameLevel f.tree ∧ core (edges f.tree) = [(.simple .Head,g.tree)] := by
  obtain ⟨anc,mem⟩ := good.mem
  have recv : receives xs f.path :=
    List.any_eq_true.mpr ⟨a,ha,by simp [par]⟩
  have two := (expanded v mem recv).1
  change (outgoing (prims (positions root) ++ xs) f.path).length = 2 at two
  have add : a ∈ outgoing xs f.path := List.mem_filter.mpr ⟨ha,by simp [par,fn]; rfl⟩
  have pos := List.length_pos_of_mem add
  have deg := good.degree
  unfold outgoing at deg two pos
  rw [List.filter_append,List.length_append] at two
  have n : (core (edges f.tree)).length ≤ 1 := by omega
  have incl := member st (beq_iff_eq.mp hd) rfl
  have eq : core (edges f.tree) = [(.simple .Head,g.tree)] := by
    obtain ⟨e,h⟩ := List.length_eq_one_iff.mp (show (core (edges f.tree)).length = 1 by
      have := List.length_pos_of_mem incl; omega)
    rw [h] at incl
    simp at incl
    rw [h,incl]
  refine ⟨?_,eq⟩
  have d : daughters f.tree = core (edges f.tree) := by cases f.tree <;> rfl
  simp [sameLevel,d,eq,beq_iff_eq.mp nom,beq_iff_eq.mp ng,ph]

theorem forced (ok : noViolation root) (v : valid root xs) (w : valid root ys)
    (ha : a ∈ xs) (src : FromNom root a) : a ∈ ys := by
  obtain ⟨⟨f,gf,p,o⟩,fn,u,gu,q,nu⟩ := src
  have eq := gf.found
  rw [p,← q,gu.found] at eq
  have nf : isNom f := by unfold isNom; rw [← Option.some.inj eq]; exact nu
  rcases o nf with ⟨_,path,g,st,hd,ng⟩|⟨bad,_⟩
  · obtain ⟨one,d⟩ := unary gf nf st hd ng v ha p fn
    obtain ⟨anc,mem⟩ := gf.mem
    obtain ⟨b,hb,par⟩ := List.any_eq_true.mp (filled w mem one)
    change (b.parent == f.path) = true at par
    obtain ⟨j,gj,pj,oj⟩ := origin_of_mem ok w hb
    have jf := pj.trans (beq_iff_eq.mp par)
    have look := gj.found
    rw [jf,gf.found] at look
    have nj : isNom j := by unfold isNom; rw [← Option.some.inj look]; exact nf
    rcases oj nj with ⟨role,other,_⟩|⟨_,k,step,mod⟩
    · have child := path.unique other jf.symm
      have same : a = b := by
        have parent := p.symm.trans (beq_iff_eq.mp par).symm
        have funcs := fn.trans role.symm
        cases a; cases b; simp only [Arc.mk.injEq]; exact ⟨parent,funcs,child⟩
      exact same.symm ▸ hb
    · have bad := member step mod rfl
      rw [← Option.some.inj look,d] at bad
      simp at bad
  · rw [fn] at bad; contradiction

theorem coordinates {x : Position} (h : a ∈ candidates x) :
    a.child = x.path ∧ extra x = some .Mod → a.fn = .simple .Mod := by
  unfold candidates at h
  split at h
  · contradiction
  rename_i u e
  obtain ⟨_,_,rfl⟩ := List.mem_map.mp h
  intro k
  cases e.symm.trans k.2
  rfl

theorem same_site {x : Position} (h : a ∈ candidates x) :
    a.child = x.path ∧ extra x = some (match a.fn with | .simple u => u | _ => .Head) := by
  unfold candidates at h
  split at h
  · contradiction
  obtain ⟨_,_,rfl⟩ := List.mem_map.mp h
  exact ⟨rfl,by assumption⟩

theorem agree (ok : noViolation root) (v : valid root xs) (w : valid root ys)
    {x : Position} (target : x ∈ targets root)
    (ax : a ∈ xs) (by' : b ∈ ys) (ca : a ∈ candidates x) (cb : b ∈ candidates x) : a = b := by
  rcases (classify (history ok (List.mem_filter.mp target).1) ca).2 with n|src
  · exact uniqueSmall n ca cb
  have ay := forced ok v w ax src
  have sa := same_site ca
  have sb := same_site cb
  have af := src.2.1
  have bf := coordinates cb ⟨sb.1,by rw [sa.2,af]⟩
  obtain ⟨c,d,eq,_,distinct,_⟩ := fused w target
  have incl : ∀ e ∈ ys, e.child = x.path → e = c ∨ e = d := by
    intro e he child
    have mem : e ∈ incoming (arcs root ys) x.path :=
      List.mem_filter.mpr ⟨List.mem_append_right _ he,beq_iff_eq.mpr child⟩
    simpa [eq] using mem
  rcases incl a ay sa.1 with rfl|rfl <;> rcases incl b by' sb.1 with rfl|rfl <;> simp_all

theorem unique (ok : noViolation root) (v : valid root xs) (w : valid root ys) : xs = ys := by
  have l := resolved v
  have r := resolved w
  simp only [resolves,Bool.and_eq_true,beq_iff_eq,List.all_eq_true] at l r
  apply List.ext_getElem (l.1.2.trans r.1.2.symm)
  intro i hi hj
  have ht : i < (targets root).length := l.1.2 ▸ hi
  apply agree ok v w (List.getElem_mem ht) (List.getElem_mem hi) (List.getElem_mem hj)
  · exact List.contains_iff_mem.mp (l.2 ((targets root)[i],xs[i]) (List.mem_iff_getElem.mpr
      ⟨i,by rw [List.length_zip]; omega,by simp⟩))
  · exact List.contains_iff_mem.mp (r.2 ((targets root)[i],ys[i]) (List.mem_iff_getElem.mpr
      ⟨i,by rw [List.length_zip]; omega,by simp⟩))

theorem reconstruct {r : Bank.Format.Record} {s : Manual.Submission}
    (ok : Manual.recordOK r s) :
    ∃ as, infer r.tree = some as ∧ valid r.tree as ∧
      ∀ bs, valid r.tree bs → arcs r.tree bs = arcs r.tree as := by
  obtain ⟨_,_,_,_,_,⟨as,v,_⟩,_⟩ := Manual.record_guarantees ok
  simp only [Manual.recordOK,Bool.and_eq_true] at ok
  have clean : noViolation r.tree := ok.1.1.1.1.1.1.1.1.1
  exact ⟨as,(infer_iff ..).mpr ⟨v,fun _ w => unique clean w v⟩,v,
    fun _ w => congrArg (arcs r.tree) (unique clean w v)⟩

#print axioms unique
#print axioms reconstruct
end Bank.Spine
