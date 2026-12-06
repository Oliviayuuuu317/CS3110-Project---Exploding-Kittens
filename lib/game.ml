(** [current_player game] is the player whose turn is recorded in [game], or
    [None] if that ID is missing. *)
let current_player (game : Setup.setup) =
  List.find_opt
    (fun player -> player.Player.player_id = game.state.current_player_id)
    game.state.players

(** [perform_action ?place_kitten rng game action] applies [action] for the
    current player and updates every AI's memory after a successful action.
    [place_kitten] chooses the zero-based position of a defused kitten. A
    rejected action leaves [game] and [rng] unchanged. *)
let perform_action ?place_kitten rng (game : Setup.setup) action =
  let actor = game.state.current_player_id in
  match
    Deck.apply_action ?place_kitten rng game.state ~player_id:actor action
  with
  | Error error -> Error error
  | Ok (state, outcome) ->
      let ai_profiles = Strategy.remember_all game.ai_profiles ~actor outcome in
      Ok ({ Setup.state; ai_profiles }, outcome)
