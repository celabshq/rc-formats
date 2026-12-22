/- The provided `SerializeBytes::tls_serialize_bytes_with_limit`: its default body meets its
contract for every impl whose `tls_serialize_bytes` does not panic (`of_pf`). Over the limit, the
body returns `InvalidVectorLength`; within it, it returns what `tls_serialize_bytes` returns, which
the post evaluates again (a `RustM` value is deterministic).

Obligations: none directly; the `tls_serialize_bytes_with_limit` field of every
`SerializeBytes.Lawful` uses `of_pf` (`bytes_with_limit_combine` in `ProofObligations.lean`, the
derive tactics).
Axioms reached: nothing ASSUMED. -/
import TlsCodec.Verification.Helpers.TraitPosts
open CoreModels Aeneas
open Aeneas.Std hiding namespace core alloc
open RustM ControlFlow Error
open Std.Do
set_option linter.dupNamespace false
set_option linter.hashCommand false
set_option mvcgen.warning false
set_option hax_mvcgen.warnings false

namespace tls_codec

/-! ### `SerializeBytes::tls_serialize_bytes_with_limit` -/

/-- The post of `tls_serialize_bytes_with_limit` on the default body's two outcomes. -/
theorem SerializeBytes.tls_serialize_bytes_with_limit.post_over {T : Type _} (SI : SerializeBytes T)
    (x : T) (m sz : Std.Usize) (hsz : SI.SizeInst.tls_serialized_len x = ok sz)
    (hgt : m.val < sz.val) :
    (SerializeBytes.tls_serialize_bytes_with_limit.post SI.SizeInst SI x m
      (.Err .InvalidVectorLength)).holds := by
  unfold SerializeBytes.tls_serialize_bytes_with_limit.post RustM.holds
  mvcgen [hsz]

theorem SerializeBytes.tls_serialize_bytes_with_limit.post_under {T : Type _} (SI : SerializeBytes T)
    (x : T) (m sz : Std.Usize) (hsz : SI.SizeInst.tls_serialized_len x = ok sz)
    (hle : sz.val ≤ m.val) (r : core.result.Result (alloc.vec.Vec Std.U8) Error)
    (hr : SI.tls_serialize_bytes x = ok r) :
    (SerializeBytes.tls_serialize_bytes_with_limit.post SI.SizeInst SI x m r).holds := by
  have hs : ∀ a b : Slice Std.U8, ⦃ ⌜ True ⌝ ⦄
      core.Slice.Insts.CoreCmpPartialEqSlice.eq core.U8.Insts.CoreCmpPartialEqU8 a b
      ⦃ ⇓ r => ⌜ r = decide (a.val = b.val) ⌝ ⦄ := fun a b =>
    core.Slice.Insts.CoreCmpPartialEqSlice.eq_spec _ a b
      core.U8.Insts.CoreCmpPartialEqU8.eq_decide_spec
  unfold SerializeBytes.tls_serialize_bytes_with_limit.post RustM.holds
  mvcgen [hsz, hr, hs, alloc.vec.Vec.as_slice, core.result.Result.is_err]
  -- the over-the-limit arm is unreachable here
  all_goals first
    | (subst_vars; simp; done)
    | (exfalso; scalar_tac)

/-- The `tls_serialize_bytes_with_limit` field of an impl that keeps the default body, from the
impl's `Size.Lawful` and the panic freedom of its `tls_serialize_bytes`. -/
theorem SerializeBytes.tls_serialize_bytes_with_limit.of_pf {T : Type _} {SI : SerializeBytes T}
    (hS : Size.Lawful T SI.SizeInst)
    (hpf : ∀ x, ⦃ ⌜ True ⌝ ⦄ SI.tls_serialize_bytes x ⦃ ⇓ _ => ⌜ True ⌝ ⦄)
    (hdef : ∀ (x : T) (m : Std.Usize),
      SI.tls_serialize_bytes_with_limit x m = SerializeBytes.tls_serialize_bytes_with_limit.default SI x m)
    (x : T) (m : Std.Usize)
    (_hpre : (SerializeBytes.tls_serialize_bytes_with_limit.pre SI.SizeInst SI x m).holds) :
    ⦃ ⌜ True ⌝ ⦄ SI.tls_serialize_bytes_with_limit x m
    ⦃ ⇓ r => ⌜ (SerializeBytes.tls_serialize_bytes_with_limit.post SI.SizeInst SI x m r).holds ⌝ ⦄ := by
  rw [hdef]
  obtain ⟨sz, hsz, -⟩ := Aeneas.Std.triple_iff_exists_ok.mp
    (hS.tls_serialized_len_spec x (pre_holds_of_ok_true rfl))
  unfold SerializeBytes.tls_serialize_bytes_with_limit.default
  simp only [hsz, Aeneas.Std.bind_ok, gt_iff_lt]
  split
  · rename_i hgt
    exact RustM.ok_spec (SerializeBytes.tls_serialize_bytes_with_limit.post_over SI x m sz hsz hgt)
  · rename_i hgt
    obtain ⟨r, hr, -⟩ := Aeneas.Std.triple_iff_exists_ok.mp (hpf x)
    rw [hr]
    exact RustM.ok_spec (SerializeBytes.tls_serialize_bytes_with_limit.post_under SI x m sz hsz
      (by have : ¬ m.val < sz.val := hgt; omega) r hr)

end tls_codec
