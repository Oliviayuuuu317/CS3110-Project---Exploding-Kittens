# MS3 validation evidence

Checks performed on December 6, 2026, in Daniel's local macOS environment
with ChatGPT assistance. Base code: GitHub `main` at
`0d90f13c2664b24ab0544a67fbfec0d21676edae`; the MS3 additions are the Game
and Terminal modules and their integration tests.

## Automated checks

From the project root:

```sh
dune build
dune test
```

Both commands passed after the terminal integration. There are 56 named
test functions across four executables, using OCaml assertions. After
simplifying the input handling and turn loop, the same tests passed without
changes to their assertions. The
existing 42 functions cover setup, state invariants, card effects, and
strategies. The existing strategy suite includes 140 complete AI games.

The 14 new functions in `test/test_terminal.ml` check:

- Input parsing and retries for invalid counts, controllers, card numbers,
  automatic-only cards, and unavailable kitten positions.
- State integration: actions update AI memory; human future cards stay
  private; another player's Defuse clears remembered positions; rejected
  actions do not consume RNG state.
- Handoffs: no hand before readiness; ending one turn does not reveal the
  next human's hand; public messages omit private draw results.
- Card flow: See the Future displays three cards and retains the turn;
  Shuffle retains the turn; Reverse selects the correct next human.
- Defuse: bottom reinsertion permits a known safe draw, whereas top
  reinsertion eliminates the next player in the paired fixture.
- AI integration: automatic turns with no private output; a mixed game
  reaches its expected winner; 28 complete terminal games cover 2–8 seats
  with each strategy alone and all three together.
- Exit paths: quit and EOF at every kind of prompt clear private output;
  inconsistent game data stops with an explanation.

Expected outcomes for small scenarios come from explicit hands and ordered
piles. In the paired Defuse tests, the pile starts with
`[Exploding_Kitten; Skip; Reverse; Shuffle; See_the_Future]`. Top reinsertion
makes the next unprotected player lose; bottom reinsertion makes that
player draw Skip. The tests assert those different outcomes. Whole-game
tests also check that the winner message appears exactly once.

## Terminal checks

An interactive terminal run checked setup, a human/Cautious AI game, the
readiness gate, rejection of manually playing Defuse, See the Future
output, the pause after drawing, automatic AI actions, and quitting at
the next handoff.

Before recording the product video, repeat these checks in the actual
terminal used for the demonstration:

1. Run `dune exec kittens`, choose `2`, `h`, `h`. Before the first Enter,
   no hand should be visible. After drawing, confirm to hide the hand.
   The next hand should remain hidden until a second Enter.
2. Enter `abc`, `0`, and the number of a Defuse. Each should explain the
   problem without changing the turn or hand.
3. Play See the Future when held. At most three cards should appear, top
   first, followed by another action prompt for the same player.
4. When Defuse is triggered, choose `last`. Its position prompt must be
   absent from the next public handoff screen. Check that the terminal
   cleared the private screen and scrollback.
5. Restart and choose `3`, `r`, `c`, `a`. It should run automatically and
   announce one winner without showing private AI information.
6. Enter `q`, or send EOF (Ctrl-D on an empty input line), at a human prompt.
   The game should clear private information and print `Game stopped.`

## Limits and remaining release work

No failing automated checks are known on this version. Transcript tests
verify prompts and ANSI clear requests; they cannot prove how every
terminal renders or stores scrollback. Local privacy depends on cooperating
players and support for the clear sequences. Do not record or save private
terminal output for a shared game.

The fresh-switch teammate installation check in `INSTALL.md` is pending.
The final report must describe the work and review each member actually
performed. A product video and validated `gallery.yaml` are also required
for MS3 and are not supplied by this code change.
