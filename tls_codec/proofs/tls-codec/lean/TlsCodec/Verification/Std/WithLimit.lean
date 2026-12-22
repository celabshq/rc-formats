/- The provided `Serialize::tls_serialize_with_limit`: its default body meets its contract for
every impl whose `tls_serialize` meets its own (`of_ser`). Over the limit, the body returns
`InvalidVectorLength` and leaves the writer as it was; within it, the `requires` of
`tls_serialize_with_limit` (room for `max_len` bytes) gives the `requires` of `tls_serialize`, whose
post is then the post of `tls_serialize_with_limit`.

Obligations: none directly; the `tls_serialize_with_limit` field of every `Serialize.Lawful` uses
`of_ser` (`ser_with_limit_combine` in `ProofObligations.lean`, the derive tactics).
Axioms reached: nothing ASSUMED. -/
import TlsCodec.Verification.Std.Bridge
open CoreModels Aeneas
open Aeneas.Std hiding namespace core alloc
open RustM ControlFlow Error
open Std.Do
set_option linter.dupNamespace false
set_option linter.hashCommand false
set_option mvcgen.warning false
set_option hax_mvcgen.warnings false

namespace tls_codec

/-! ### `Serialize::tls_serialize_with_limit` -/

/-- The `requires` of `tls_serialize_with_limit`: room for `max_len` bytes in the writer. -/
theorem Serialize.tls_serialize_with_limit.pre_bound {T : Type _} {W : Type} (SI : Serialize T)
    (WI : core.io.write.Write W) (x : T) (w : W) (m : Std.Usize)
    (h : (Serialize.tls_serialize_with_limit.pre WI SI.SizeInst SI x w m).holds) :
    (core.io.write.Write.view WI w).length + m.val ≤ imax := by
  apply holds_imp' h
  unfold Serialize.tls_serialize_with_limit.pre
  mvcgen [spec.io.sink]
  rename_i i hi l hl d hd _
  intro hdec
  have hlv : l.val = (core.io.write.Write.view WI w).length := by rw [hl, Slice.len_val]; simp
  simp only [decide_eq_true_eq] at hdec
  have : m.val ≤ d.val := hdec
  unfold imax; rw [← hi]; omega

/-- The `Err` arm of the post: the size is over the limit, the writer is untouched. -/
theorem Serialize.tls_serialize_with_limit.post_over {T : Type _} {W : Type} (SI : Serialize T)
    (WI : core.io.write.Write W) (x : T) (w : W) (m sz : Std.Usize)
    (hsz : SI.SizeInst.tls_serialized_len x = ok sz) (hgt : m.val < sz.val) :
    (Serialize.tls_serialize_with_limit.post WI SI.SizeInst SI x w m
      (.Err .InvalidVectorLength, w)).holds := by
  unfold Serialize.tls_serialize_with_limit.post RustM.holds
  mvcgen [hsz, spec.io.sink, core.result.Result.Insts.CoreCmpPartialEqResult.eq,
    Error.Insts.CoreCmpPartialEqError.eq, alloc.vec.Vec.as_slice, slice_eq_U8_spec]
  all_goals (subst_vars; simp)

/-- The other arm: the post of `tls_serialize` gives the post of `tls_serialize_with_limit`. -/
theorem Serialize.tls_serialize_with_limit.post_of_ser {T : Type _} {W : Type} (SI : Serialize T)
    (WI : core.io.write.Write W) (x : T) (w : W) (m sz : Std.Usize)
    (hsz : SI.SizeInst.tls_serialized_len x = ok sz) (hle : sz.val ≤ m.val)
    (r : core.result.Result Std.Usize Error × W)
    (h : (Serialize.tls_serialize.post WI SI.SizeInst SI x w r).holds) :
    (Serialize.tls_serialize_with_limit.post WI SI.SizeInst SI x w m r).holds := by
  obtain ⟨e, he, hok, herr⟩ := Serialize.tls_serialize.post_elim SI WI x w r h
  obtain ⟨res, w'⟩ := r
  have hsk : ∀ w0, spec.io.sink WI w0 = ok (Slice.from (core.io.write.Write.view WI w0)
      (core.io.write.Write.view_le WI w0)) := fun _ => rfl
  unfold Serialize.tls_serialize_with_limit.post RustM.holds
  cases e with
  | Err err =>
    obtain ⟨err', hres⟩ := herr err rfl
    simp only at hres; subst hres
    mvcgen [hsz, he, core.result.Result.is_err]
    -- the over-the-limit arm is unreachable
    all_goals (exfalso; scalar_tac)
  | Ok b =>
    obtain ⟨hsz', hres, hv⟩ := hok b rfl
    rw [hsz] at hsz'; obtain rfl := RustM.ok_injective hsz'
    simp only at hres hv; subst hres
    mvcgen [hsz, he, hsk, core.result.Result.Insts.CoreCmpPartialEqResult.eq,
      core.Usize.Insts.CoreCmpPartialEqUsize, alloc.vec.Vec.Insts.CoreOpsDerefDerefSlice.deref,
      alloc.vec.Vec.as_slice, spec.io.is_concat]
    all_goals first
      | (exfalso; scalar_tac)
      | (simpa using hv)
      | (subst_vars; simp_all)

/-- The `tls_serialize_with_limit` field of an impl that keeps the default body, from the impl's
`Size.Lawful` and its `tls_serialize` field (one generic proof for every such impl). -/
theorem Serialize.tls_serialize_with_limit.of_ser {T : Type _} {SI : Serialize T}
    (hS : Size.Lawful T SI.SizeInst)
    (hser : ∀ {W : Type} (WI : core.io.write.Write W), core.io.write.Write.Lawful W WI →
      ∀ (x : T) (w : W), (Serialize.tls_serialize.pre WI SI.SizeInst SI x w).holds →
      ⦃ ⌜ True ⌝ ⦄ SI.tls_serialize WI x w
      ⦃ ⇓ r => ⌜ (Serialize.tls_serialize.post WI SI.SizeInst SI x w r).holds ⌝ ⦄)
    (hdef : ∀ {W : Type} (WI : core.io.write.Write W) (x : T) (w : W) (m : Std.Usize),
      SI.tls_serialize_with_limit WI x w m = Serialize.tls_serialize_with_limit.default SI WI x w m)
    {W : Type} (WI : core.io.write.Write W) (hWI : core.io.write.Write.Lawful W WI) (x : T) (w : W)
    (m : Std.Usize)
    (hpre : (Serialize.tls_serialize_with_limit.pre WI SI.SizeInst SI x w m).holds) :
    ⦃ ⌜ True ⌝ ⦄ SI.tls_serialize_with_limit WI x w m
    ⦃ ⇓ r => ⌜ (Serialize.tls_serialize_with_limit.post WI SI.SizeInst SI x w m r).holds ⌝ ⦄ := by
  rw [hdef]
  obtain ⟨sz, hsz⟩ := Size.lawful_ok _ hS x
  have hb := Serialize.tls_serialize_with_limit.pre_bound SI WI x w m hpre
  unfold Serialize.tls_serialize_with_limit.default
  simp only [hsz, Aeneas.Std.bind_ok, gt_iff_lt]
  split
  · rename_i hgt
    exact ok_triple_of (Serialize.tls_serialize_with_limit.post_over SI WI x w m sz hsz hgt)
  · rename_i hgt
    have hgt' : ¬ m.val < sz.val := hgt
    have hp := Serialize.tls_serialize.pre_of_bound SI WI x w sz hsz (by omega)
    obtain ⟨r, hr, hpost⟩ := Aeneas.Std.triple_iff_exists_ok.mp (hser WI hWI x w hp)
    rw [hr]
    exact ok_triple_of (Serialize.tls_serialize_with_limit.post_of_ser SI WI x w m sz hsz
      (by omega) r hpost)

end tls_codec
