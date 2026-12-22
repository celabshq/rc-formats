/- `append_checked`: the checked `Vec::append` the derived enum `SerializeBytes` impls build their
output with. `append_checked_flat` is its flat fact (`AppOk`), used by `PanicFreedom.lean` for the
function's own obligation and by the derive tactics (`Derive/Bytes.lean`): an `Ok` bounds the
lengths of what was appended, which keeps the derived `Size` sums below saturation.

Obligations: none directly; `append_checked.spec`'s halves in `PanicFreedom.lean` /
`FunctionalCorrectness.lean` use it.
Axioms reached: none (CoreModels' `Vec::append` is a definition). -/
import TlsCodec.Verification.Helpers.RoundTripBase
open CoreModels Aeneas
open Aeneas.Std hiding namespace core alloc
open RustM ControlFlow Error
open Std.Do
set_option linter.dupNamespace false
set_option linter.hashCommand false
set_option mvcgen.warning false
set_option hax_mvcgen.warnings false

namespace tls_codec

/-- `Vec::append`: the concatenation, when it fits in a `usize`. -/
theorem alloc.vec.Vec.append_fit_spec {T : Type _} (a b : alloc.vec.Vec T) :
    ⦃ ⌜ (a : Slice T).val.length + (b : Slice T).val.length ≤ Std.Usize.max ⌝ ⦄
    alloc.vec.Vec.append a b
    ⦃ ⇓ r => ⌜ (r.1 : Slice T).val = (a : Slice T).val ++ (b : Slice T).val ⌝ ⦄ := by
  apply triple_pre_prop; intro h
  mvcgen [alloc.vec.Vec.append, rust_primitives.sequence.seq_concat]
  · simp +zetaDelta [Slice.from_val]
  · rename_i hc
    simp +zetaDelta only [List.length_append] at hc
    omega

/-- "An `Ok` of `append_checked a b` is `a ++ b`, which then fits in a `usize`" (`Err` says
nothing). -/
def AppOk (a b : alloc.vec.Vec Std.U8)
    (p : core.result.Result Unit tls_codec.Error × alloc.vec.Vec Std.U8) : Prop :=
  p.1 = .Ok () → (p.2 : Slice Std.U8).val = (a : Slice Std.U8).val ++ (b : Slice Std.U8).val ∧
    (a : Slice Std.U8).val.length + (b : Slice Std.U8).val.length ≤ Std.Usize.max

@[simp] theorem AppOk_ok (a b o : alloc.vec.Vec Std.U8) :
    AppOk a b (.Ok (), o) ↔ (o : Slice Std.U8).val = (a : Slice Std.U8).val ++ (b : Slice Std.U8).val ∧
      (a : Slice Std.U8).val.length + (b : Slice Std.U8).val.length ≤ Std.Usize.max := by
  simp [AppOk]

@[simp] theorem AppOk_err (a b o : alloc.vec.Vec Std.U8) (e : tls_codec.Error) :
    AppOk a b (.Err e, o) ↔ True := by
  simp [AppOk]

/-- `append_checked`: total, with the `AppOk` fact. -/
theorem append_checked_flat (a b : alloc.vec.Vec Std.U8) :
    ⦃ ⌜ True ⌝ ⦄ append_checked a b ⦃ ⇓ p => ⌜ AppOk a b p ⌝ ⦄ := by
  have hm := Usize.hcast_Isize_MAX_val
  mvcgen [append_checked, checked_capacity, alloc.vec.Vec.append_fit_spec, checked_len_add_triple]
  all_goals try_vcs
  all_goals (try simp only [continue_eq_tryCF] at *)
  all_goals (try subst_vars)
  -- the `Err`s: `AppOk` says nothing
  all_goals (try (intro _; mvcgen; simp [AppOk]; done))
  -- `Vec::append`'s fit condition and the `Ok` post: the checked sum fits
  all_goals (try simp only [AppOk_ok])
  all_goals (unfold checkedLenAddRes at *; split at * <;> simp_all [Slice.len_val, Slice.length])

end tls_codec
