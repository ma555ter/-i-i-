namespace ThreeMonkeysGch

structure Cell where
  phase          : Nat
  mod_4          : Nat
  direction      : Nat
  entropy_arrow  : Nat
  next_unpack    : Nat
  next_archive   : Nat
  turns_to_close : Nat
  closed         : Bool
  deriving DecidableEq, Repr

def Cell.init : Cell := {
  phase          := 1
  mod_4          := 1
  direction      := 0
  entropy_arrow  := 0
  next_unpack    := 2
  next_archive   := 0
  turns_to_close := 3
  closed         := false
}

def Cell.initShifted : Cell := {
  phase          := 0
  mod_4          := 0
  direction      := 0
  entropy_arrow  := 0
  next_unpack    := 2
  next_archive   := 0
  turns_to_close := 3
  closed         := false
}

def calcMod4 (candidate_phase entropy_arrow : Nat) : Nat :=
  if entropy_arrow == 1 then
    (4 - (candidate_phase % 4)) % 4
  else
    candidate_phase % 4

def stepCell (c : Cell) : Cell :=
  if c.closed then
    c
  else
    let parity          := c.phase % 2
    let candidate_phase := if parity == 0 then c.next_unpack else c.next_archive
    let next_unpack'    := if parity == 0 then c.next_unpack + 1 else c.next_unpack
    let mod_4'          := calcMod4 candidate_phase c.entropy_arrow
    let entropy_arrow'  := c.entropy_arrow ^^^ parity
    let direction'      := parity ^^^ 1
    let turns'          := c.turns_to_close - 1
    let closed'         := turns' == 0
    { c with
      phase          := candidate_phase
      mod_4          := mod_4'
      direction      := direction'
      entropy_arrow  := entropy_arrow'
      next_unpack    := next_unpack'
      turns_to_close := turns'
      closed         := closed'
    }

def runSteps (k : Nat) (c : Cell) : Cell :=
  match k with
  | 0     => c
  | k + 1 => runSteps k (stepCell c)

theorem cell_bijective_trajectory :
    let s0 := Cell.init
    let s1 := stepCell s0
    let s2 := stepCell s1
    let s3 := stepCell s2
    s0.phase = 1 ∧ s1.phase = 0 ∧ s2.phase = 2 ∧ s3.phase = 3 := by
  decide

theorem turnaround_inverts_entropy :
    let s1 := stepCell Cell.init
    s1.phase = 0 ∧ s1.entropy_arrow = 1 ∧ s1.turns_to_close = 2 := by
  decide

theorem cell_closes_in_three_steps :
    let s3 := runSteps 3 Cell.init
    s3.closed = true ∧ s3.turns_to_close = 0 := by
  decide

theorem closed_is_fixed_point (c : Cell) (h : c.closed = true) :
    stepCell c = c := by
  simp [stepCell, h]

def exchangeAB_bv32 (a b : BitVec 32) : BitVec 32 × BitVec 32 :=
  let mask : BitVec 32 := 1#32
  let a' := a ^^^ (b &&& mask)
  let b' := b ^^^ (a' &&& mask)
  (a', b')

theorem exchangeAB_feistel_invertible (a b : BitVec 32) :
    let (a1, b1) := exchangeAB_bv32 a b
    let mask : BitVec 32 := 1#32
    let b0 := b1 ^^^ (a1 &&& mask)
    let a0 := a1 ^^^ (b0 &&& mask)
    (a0, b0) = (a, b) := by
  dsimp [exchangeAB_bv32]
  have hb : (b ^^^ (a ^^^ (b &&& 1#32)) &&& 1#32) ^^^ ((a ^^^ (b &&& 1#32)) &&& 1#32) = b := by
    rw [BitVec.xor_assoc, BitVec.xor_self, BitVec.xor_zero]
  rw [hb]
  have ha : (a ^^^ (b &&& 1#32)) ^^^ (b &&& 1#32) = a := by
    rw [BitVec.xor_assoc, BitVec.xor_self, BitVec.xor_zero]
  rw [ha]

theorem branchless_neg_correct (x : BitVec 32) (backward : Bool) :
    let mask : BitVec 32 := if backward then 0xFFFFFFFF#32 else 0x00000000#32
    ((x ^^^ mask) - mask) &&& 3#32 = (if backward then -x else x) &&& 3#32 := by
  cases backward
  · simp
  · simp only [↓reduceIte]
    have h_not : x ^^^ 0xFFFFFFFF#32 = ~~~x := rfl
    rw [h_not]
    have h_neg : ~~~x - 0xFFFFFFFF#32 = -x := by
      have h1 : (0xFFFFFFFF#32 : BitVec 32) = -1#32 := rfl
      rw [h1, BitVec.sub_neg_eq_add]
      exact (BitVec.neg_eq_not_add x).symm
    rw [h_neg]

abbrev Block8 := Fin 8 → Cell

def initAsymmetricBlock : Block8 :=
  fun i => if i.val < 4 then Cell.init else Cell.initShifted

theorem xor4_lt8 (i : Fin 8) : i.val ^^^ 4 < 8 := by
  rcases i with ⟨_ | _ | _ | _ | _ | _ | _ | _ | n, hi⟩ <;> simp at hi ⊢

def stepBlock8 (blk : Block8) : Block8 :=
  fun i =>
    let peerIdx : Fin 8 := ⟨i.val ^^^ 4, xor4_lt8 i⟩
    let self := blk i
    let peer := blk peerIdx
    let peerBit := if !self.closed && !peer.closed then peer.phase % 2 else 0
    stepCell { self with phase := self.phase ^^^ peerBit }

def entanglementEntropy (blk : Block8) : Nat :=
  [0, 1, 2, 3].countP fun k =>
    if hk : k + 4 < 8 then
      let idxA : Fin 8 := ⟨k, by omega⟩
      let idxB : Fin 8 := ⟨k + 4, hk⟩
      (blk idxA).phase != (blk idxB).phase
    else
      false

theorem asymmetric_page_curve_recoherence :
    let b0 := initAsymmetricBlock
    let b1 := stepBlock8 b0
    let b2 := stepBlock8 b1
    let b3 := stepBlock8 b2
    entanglementEntropy b0 = 4 ∧
    entanglementEntropy b1 = 0 ∧
    entanglementEntropy b2 = 4 ∧
    entanglementEntropy b3 = 0 := by
  decide

theorem asymmetric_block_closes_in_pure_state :
    let b3 := stepBlock8 (stepBlock8 (stepBlock8 initAsymmetricBlock))
    ∀ i : Fin 8, (b3 i).closed = true ∧ (b3 i).phase = 3 := by
  intro i
  rcases i with ⟨_ | _ | _ | _ | _ | _ | _ | _ | n, hi⟩
  all_goals first | omega | decide

abbrev ArenaBlocks := Fin 21 → Block8

theorem stepCell_turns_decrement (c : Cell) (h_open : c.closed = false) :
    (stepCell c).turns_to_close = c.turns_to_close - 1 ∧
    (stepCell c).closed = (c.turns_to_close - 1 == 0) := by
  simp [stepCell, h_open]

theorem stepBlock8_turns_decrement (blk : Block8) (j : Fin 8)
    (h_open : (blk j).closed = false) :
    (stepBlock8 blk j).turns_to_close = (blk j).turns_to_close - 1 ∧
    (stepBlock8 blk j).closed = ((blk j).turns_to_close - 1 == 0) := by
  dsimp [stepBlock8]
  exact stepCell_turns_decrement _ h_open

def injectCarry (blk : Block8) (carry : Nat) : Block8 :=
  fun j =>
    if j.val == 0 && !(blk j).closed then
      { (blk j) with phase := (blk j).phase ^^^ (carry % 2) }
    else
      blk j

theorem injectCarry_preserves_turns (blk : Block8) (carry : Nat) (j : Fin 8) :
    (injectCarry blk carry j).turns_to_close = (blk j).turns_to_close ∧
    (injectCarry blk carry j).closed = (blk j).closed := by
  dsimp [injectCarry]
  split <;> exact ⟨rfl, rfl⟩

def stepArenaRingLoop (idx : Nat) (h : idx ≤ 21) (curArena : ArenaBlocks) (carry : Nat) :
    ArenaBlocks × Nat :=
  if hlt : idx < 21 then
    let bIdx : Fin 21 := ⟨idx, hlt⟩
    let blk := curArena bIdx
    let blkInjected := injectCarry blk carry
    let blkNext := stepBlock8 blkInjected
    let lane7 : Fin 8 := ⟨7, by decide⟩
    let nextCarry := (blkNext lane7).phase % 2
    let nextArena : ArenaBlocks := fun k => if k == bIdx then blkNext else curArena k
    stepArenaRingLoop (idx + 1) (by omega) nextArena nextCarry
  else
    (curArena, carry)
termination_by 21 - idx

def stepArenaRing (arena : ArenaBlocks) (carryIn : Nat) : ArenaBlocks × Nat :=
  stepArenaRingLoop 0 (by omega) arena carryIn

theorem stepArenaRingLoop_spec (idx : Nat) (h : idx ≤ 21) (curArena : ArenaBlocks) (carry : Nat) :
    let res := (stepArenaRingLoop idx h curArena carry).1
    (∀ b : Fin 21, b.val < idx → res b = curArena b) ∧
    (∀ (b : Fin 21) (j : Fin 8), idx ≤ b.val → (curArena b j).closed = false →
      (res b j).turns_to_close = (curArena b j).turns_to_close - 1 ∧
      (res b j).closed = ((curArena b j).turns_to_close - 1 == 0)) := by
  induction idx generalizing curArena carry with
  | zero =>
    unfold stepArenaRingLoop
    simp only [Nat.zero_lt_succ, ↓reduceDIte]
    let bIdx : Fin 21 := ⟨0, by decide⟩
    let blkInjected := injectCarry (curArena bIdx) carry
    let blkNext := stepBlock8 blkInjected
    let nextArena : ArenaBlocks := fun k => if k == bIdx then blkNext else curArena k
    have ih := stepArenaRingLoop_spec 1 (by omega) nextArena ((blkNext ⟨7, by decide⟩).phase % 2)
    refine ⟨?_, ?_⟩
    · intro b hb; omega
    · intro b j _ h_open
      by_cases hb0 : b.val = 0
      · have hb_eq : b = bIdx := Fin.ext hb0
        rw [ih.1 b (by omega)]
        simp only [nextArena, hb_eq, beq_self_eq_true, ↓reduceIte]
        have ⟨ht_inj, hc_inj⟩ := injectCarry_preserves_turns (curArena bIdx) carry j
        rw [← hb_eq] at hc_inj ht_inj
        have h_step := stepBlock8_turns_decrement blkInjected j (hc_inj.trans h_open)
        rw [ht_inj] at h_step
        exact h_step
      · have h_gt : 1 ≤ b.val := by omega
        have h_ne : (b == bIdx) = false := beq_eq_false_iff_ne.mpr (fun heq => hb0 (congrArg Fin.val heq))
        have h_next_open : (nextArena b j).closed = false := by
          simp [nextArena, h_ne, h_open]
        have h_ih2 := ih.2 b j h_gt h_next_open
        simp only [nextArena, h_ne, Bool.false_eq_true, ↓reduceIte] at h_ih2
        exact h_ih2
  | succ k _ =>
    unfold stepArenaRingLoop
    split
    · next hlt =>
      let bIdx : Fin 21 := ⟨k + 1, hlt⟩
      let blkInjected := injectCarry (curArena bIdx) carry
      let blkNext := stepBlock8 blkInjected
      let nextArena : ArenaBlocks := fun k' => if k' == bIdx then blkNext else curArena k'
      have ih := stepArenaRingLoop_spec (k + 2) (by omega) nextArena ((blkNext ⟨7, by decide⟩).phase % 2)
      refine ⟨?_, ?_⟩
      · intro b hb
        rw [ih.1 b hb]
        have h_ne : (b == bIdx) = false := beq_eq_false_iff_ne.mpr (fun heq => by have := congrArg Fin.val heq; omega)
        simp [nextArena, h_ne]
      · intro b j hle h_open
        by_cases hbk : b.val = k + 1
        · have hb_eq : b = bIdx := Fin.ext hbk
          rw [ih.1 b (by omega)]
          simp only [nextArena, hb_eq, beq_self_eq_true, ↓reduceIte]
          have ⟨ht_inj, hc_inj⟩ := injectCarry_preserves_turns (curArena bIdx) carry j
          rw [← hb_eq] at hc_inj ht_inj
          have h_step := stepBlock8_turns_decrement blkInjected j (hc_inj.trans h_open)
          rw [ht_inj] at h_step
          exact h_step
        · have h_gt : k + 2 ≤ b.val := by omega
          have h_ne : (b == bIdx) = false := beq_eq_false_iff_ne.mpr (fun heq => hbk (congrArg Fin.val heq))
          have h_next_open : (nextArena b j).closed = false := by
            simp [nextArena, h_ne, h_open]
          have h_ih2 := ih.2 b j h_gt h_next_open
          simp only [nextArena, h_ne, Bool.false_eq_true, ↓reduceIte] at h_ih2
          exact h_ih2
    · refine ⟨?_, ?_⟩
      · intro b _; rfl
      · intro b _ hle _; omega
termination_by 21 - idx

theorem stepArenaRing_all_decrement (arena : ArenaBlocks) (carryIn : Nat)
    (h_open : ∀ (b : Fin 21) (j : Fin 8), (arena b j).closed = false) :
    let res := (stepArenaRing arena carryIn).1
    ∀ (b : Fin 21) (j : Fin 8),
      (res b j).turns_to_close = (arena b j).turns_to_close - 1 ∧
      (res b j).closed = ((arena b j).turns_to_close - 1 == 0) := by
  intro b j
  exact (stepArenaRingLoop_spec 0 (by omega) arena carryIn).2 b j (by omega) (h_open b j)

def runMacrocycleM504 (arena0 : ArenaBlocks) : ArenaBlocks :=
  let b20 : Fin 21 := ⟨20, by decide⟩
  let lane7 : Fin 8 := ⟨7, by decide⟩
  let c0 := (arena0 b20 lane7).phase % 2
  let (arena1, c1) := stepArenaRing arena0 c0
  let (arena2, c2) := stepArenaRing arena1 c1
  let (arena3, _)  := stepArenaRing arena2 c2
  arena3

theorem macrocycle_ring_closure_invariant (arena0 : ArenaBlocks)
    (h_init : ∀ (b : Fin 21) (j : Fin 8), (arena0 b j).turns_to_close = 3 ∧ (arena0 b j).closed = false) :
    let arena3 := runMacrocycleM504 arena0
    ∀ (b : Fin 21) (j : Fin 8), (arena3 b j).closed = true ∧ (arena3 b j).turns_to_close = 0 := by
  intro b j
  dsimp [runMacrocycleM504]
  set b20 : Fin 21 := ⟨20, by decide⟩
  set lane7 : Fin 8 := ⟨7, by decide⟩
  set c0 := (arena0 b20 lane7).phase % 2

  have h_open0 : ∀ (b : Fin 21) (j : Fin 8), (arena0 b j).closed = false := fun b j => (h_init b j).2
  have h_step1 := stepArenaRing_all_decrement arena0 c0 h_open0
  set arena1 := (stepArenaRing arena0 c0).1
  set c1 := (stepArenaRing arena0 c0).2
  have h_state1 : ∀ (b : Fin 21) (j : Fin 8),
      (arena1 b j).turns_to_close = 2 ∧ (arena1 b j).closed = false := by
    intro b' j'
    have ⟨ht, hc⟩ := h_step1 b' j'
    rw [(h_init b' j').1] at ht hc
    exact ⟨ht, by simp at hc; exact hc⟩

  have h_open1 : ∀ (b : Fin 21) (j : Fin 8), (arena1 b j).closed = false := fun b' j' => (h_state1 b' j').2
  have h_step2 := stepArenaRing_all_decrement arena1 c1 h_open1
  set arena2 := (stepArenaRing arena1 c1).1
  set c2 := (stepArenaRing arena1 c1).2
  have h_state2 : ∀ (b : Fin 21) (j : Fin 8),
      (arena2 b j).turns_to_close = 1 ∧ (arena2 b j).closed = false := by
    intro b' j'
    have ⟨ht, hc⟩ := h_step2 b' j'
    rw [(h_state1 b' j').1] at ht hc
    exact ⟨ht, by simp at hc; exact hc⟩

  have h_open2 : ∀ (b : Fin 21) (j : Fin 8), (arena2 b j).closed = false := fun b' j' => (h_state2 b' j').2
  have h_step3 := stepArenaRing_all_decrement arena2 c2 h_open2
  have ⟨ht3, hc3⟩ := h_step3 b j
  rw [(h_state2 b j).1] at ht3 hc3
  exact ⟨by simp at hc3; exact hc3, ht3⟩

theorem m504_decomposition_identity :
    4 * (5 ^ 3 + 1) = 504 ∧
    3 * 168 = 504 ∧
    4 * (5 ^ 3 + 1) = 3 * 168 := by
  decide

abbrev Axis5 := Fin 5

structure Coord5x5x5 where
  c : Axis5
  h : Axis5
  G : Axis5
  deriving DecidableEq, Repr

def Coord5x5x5.center : Coord5x5x5 :=
  ⟨⟨2, by decide⟩, ⟨2, by decide⟩, ⟨2, by decide⟩⟩

def Coord5x5x5.toFlat (p : Coord5x5x5) : Fin 125 :=
  ⟨p.c.val * 25 + p.h.val * 5 + p.G.val, by
    have hc := p.c.isLt
    have hh := p.h.isLt
    have hG := p.G.isLt
    omega⟩

def Coord5x5x5.ofFlat (idx : Fin 125) : Coord5x5x5 :=
  ⟨⟨idx.val / 25, by omega⟩,
   ⟨(idx.val % 25) / 5, by omega⟩,
   ⟨idx.val % 5, by omega⟩⟩

def Coord5x5x5.reflect (p : Coord5x5x5) : Coord5x5x5 :=
  ⟨⟨4 - p.c.val, by omega⟩,
   ⟨4 - p.h.val, by omega⟩,
   ⟨4 - p.G.val, by omega⟩⟩

theorem coord_flat_bijection (p : Coord5x5x5) :
    Coord5x5x5.ofFlat (Coord5x5x5.toFlat p) = p := by
  rcases p with ⟨⟨c, hc⟩, ⟨h, hh⟩, ⟨G, hG⟩⟩
  simp [Coord5x5x5.toFlat, Coord5x5x5.ofFlat]
  omega

theorem center_node_invariant :
    Coord5x5x5.center.toFlat.val = 62 ∧
    (∀ p : Coord5x5x5, p.reflect = p ↔ p = Coord5x5x5.center) := by
  refine ⟨by decide, ?_⟩
  intro p
  rcases p with ⟨⟨c, hc⟩, ⟨h, hh⟩, ⟨G, hG⟩⟩
  simp [Coord5x5x5.reflect, Coord5x5x5.center]
  omega

end ThreeMonkeysGch
