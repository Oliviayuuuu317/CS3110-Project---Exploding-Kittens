# Installing Exploding Kittens

These instructions target macOS and Linux with OCaml 5.3.0. The current code
was built and tested on macOS 27.3 (Apple Silicon), OCaml 5.3.0, Dune 3.24.2,
and OPAM 2.6.1. Linux and the fresh-switch teammate check below have not yet
been verified. No runtime dependencies beyond OCaml's standard library are
used. Tests also use only the standard library.

## 1. Install the tools

If the course's OPAM setup is already installed, skip to step 2.

On macOS, install Apple's command-line compiler tools if needed:

```sh
xcode-select --install
```

With Homebrew already installed, install OPAM:

```sh
brew install opam
```

On Debian/Ubuntu Linux:

```sh
sudo apt-get update
sudo apt-get install opam build-essential m4 pkg-config unzip
```

Initialize OPAM once, if this machine has not used it before:

```sh
opam init
```

## 2. Open the submitted source

Download `source.zip`. In the directory containing it, run:

```sh
mkdir kittens-ms3
unzip source.zip -d kittens-ms3
cd kittens-ms3
```

The current directory should contain `dune-project`, `bin`, `lib`, and
`test`. **Run all remaining commands from this project root.** The ZIP
contains all required source; no additional data or assets are needed.

## 3. Create a fresh local switch and install dependencies

```sh
opam switch create . 5.3.0
eval $(opam env)
opam install . --deps-only --with-test
```

This selects a local switch and installs the Dune version required by
`kittens.opam` (at least 3.24). Run `eval $(opam env)` again when returning to
this project in a new shell. The `_opam` directory is local environment
data and should not be included in a submission.

## 4. Build, test, and play

```sh
dune build
dune test
dune exec kittens
```

Successful tests normally produce no output. For a short example, enter
`2`, then `h`, then `c`. This starts one human against a Cautious AI. Press
Enter when Player 1 is ready. You should see five cards including a Defuse.
Enter `d` to draw. If prompted to place a defused kitten, enter `last`.
Press Enter to hide the hand at the end of the turn. The AI acts
automatically, and its public actions appear at the next human handoff.
Enter `q` to stop.

For a complete automatic game, restart and choose `3`, `r`, `c`, `a`.
It should finish with exactly one winner, without asking to reveal an AI
hand or to choose an AI's kitten position.

See `README.md` for the rules and `docs/TESTING.md` for manual checks. Use
an ANSI-capable terminal. In pass-and-play games, players must look away
until their own readiness prompt; screen clearing is not a security boundary.

## Required teammate installation check — pending

Before submission, a teammate other than the instructions' author must
follow these steps from a fresh clone or extracted ZIP in a fresh OPAM
switch. Complete this record with their actual results:

- Tester name: pending.
- Operating system and version: pending.
- OCaml and Dune versions: pending.
- Date and source version tested: pending.
- Build, tests, and example-game results: pending.
- Any corrections made to these instructions: pending.

The existing-switch checks performed during development do not replace this
required independent installation check.
