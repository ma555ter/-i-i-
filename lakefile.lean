import Lake
open Lake DSL

package «three-monkeys-gch» where
  leanOptions := #[
    ⟨`autoImplicit, false⟩
  ]

@[default_target]
lean_lib «VerifyM504» where
  srcDir := "proofs"
