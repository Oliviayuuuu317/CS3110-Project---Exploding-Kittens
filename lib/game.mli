(** Connecting card actions to the AI memory stored alongside the game. *)

val current_player : Setup.setup -> Player.player option
(** [current_player game] is the player whose turn is recorded in [game], or
    [None] if that ID is missing. *)

val perform_action :
  ?place_kitten:(int -> int) ->
  Random.State.t ->
  Setup.setup ->
  Card.action ->
  (Setup.setup * Deck.outcome, Deck.error) result
(** [perform_action ?place_kitten rng game action] applies [action] for the
    current player and updates every AI's memory after a successful action.
    [place_kitten] chooses the zero-based position of a defused kitten. A
    rejected action leaves [game] and [rng] unchanged. *)
