# Exploding Kittens — Team 18

A local terminal game for 2–8 players. Each seat can be human-controlled or
use a Random, Cautious, or Aggressive AI. The last active player wins.

## Run

From the project root, with OCaml 5.3.0 and Dune 3.24 or later installed:

```sh
dune build
dune test
dune exec kittens
```

See [INSTALL.md](INSTALL.md) for a fresh OPAM setup and a short example.
No external assets or services are required.

## Play

Choose a player count, then enter `h`, `r`, `c`, or `a` for each seat.
Seats may be mixed in any order. AI turns run automatically. Choosing only
AI seats runs a complete game and prints its public actions and winner.

On a human turn, press Enter at the handoff prompt to reveal your hand.
Enter a card number to play that card, or `d` to draw. A draw ends your turn.
Type `q` or `quit` at any prompt to stop; end-of-input also exits cleanly.

This project uses six card types and the following rules:

| Card | Effect |
| --- | --- |
| Skip | End your turn without drawing. |
| Reverse | Reverse the direction, then end your turn without drawing. With two players, the other player goes next. |
| Shuffle | Shuffle the draw pile and continue your turn. |
| See the Future | Privately see up to three cards from the top, in order, then continue your turn. |
| Defuse | Automatically spend one when drawing an Exploding Kitten. Privately put the kitten in position 1, 2, 3, 4, or last, where available. |
| Exploding Kitten | Without a Defuse, you are eliminated and discard your hand. |

Every player starts with one Defuse and four other cards. The draw pile
contains one fewer kitten than players and two additional Defuses.

After a human turn, press Enter to hide the private display before passing
the computer. The next human must separately press Enter to reveal their
hand. Public messages never include drawn cards, future cards, or kitten
positions. Other players must look away during private turns. ANSI clearing
depends on the terminal; it cannot protect against screen recording, saved
terminal output, or someone pressing Enter as another player. Use a normal
ANSI-capable terminal, not an IDE output-only panel.

## Code and validation

- `Card`, `Player`, and `Game_state` describe the cards, players, and turn order.
- `Setup` creates and deals a game. `Deck` applies the card rules.
- `Ai` provides a private observation; `Strategy` chooses AI moves and tracks memory.
- `Game` applies an action and updates every AI's memory, including after human moves.
- `Terminal` handles setup prompts, turns, private handoffs, and winner messages.
- `bin/main.ml` starts the terminal interface.

`dune test` runs the original engine tests and the new terminal integration
tests. See [docs/TESTING.md](docs/TESTING.md) for scenarios, results, and
repeatable checks for the visible terminal behavior.

## Team

- Daniel Chen (yc2886)
- Olivia Yu (qy265)
- Eleene Yang (sy848)
- Lora Ding (yd464)
- Suzy Zeng (xz952)

See [AUTHORS.md](AUTHORS.md) for acknowledgments.
