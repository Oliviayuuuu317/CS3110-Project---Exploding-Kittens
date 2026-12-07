exception Quit
exception Game_error of string

(** [normalize input] ignores case and surrounding spaces. *)
let normalize input = String.lowercase_ascii (String.trim input)

(** [style code text] adds an ANSI color and resets it after [text]. A nonempty
    NO_COLOR environment variable disables colors. *)
let style code text =
  match Sys.getenv_opt "NO_COLOR" with
  | Some value when value <> "" -> text
  | _ -> "\027[" ^ code ^ "m" ^ text ^ "\027[0m"

(** [card_to_string card] is the displayed name of [card]. *)
let card_to_string = function
  | Card.Exploding_Kitten -> "Exploding Kitten"
  | Card.Defuse -> "Defuse"
  | Card.Skip -> "Skip"
  | Card.Reverse -> "Reverse"
  | Card.Shuffle -> "Shuffle"
  | Card.See_the_Future -> "See the Future"

(** [clear_screen output] requests an ANSI screen and scrollback clear. *)
let clear_screen output =
  output_string output "\027[2J\027[3J\027[H";
  flush output

(** [ask input output prompt parse] retries until [parse] accepts the input.
    Raises [Quit] for q/quit and [End_of_file] when input ends. *)
let rec ask input output prompt parse =
  output_string output prompt;
  flush output;
  let command = normalize (input_line input) in
  if command = "q" || command = "quit" then raise Quit;
  match parse command with
  | Ok answer -> answer
  | Error message ->
      Printf.fprintf output "%s\n" (style "31" message);
      ask input output prompt parse

(** [parse_action player input] reads d or a one-based playable card number.
    Invalid input returns an explanation. *)
let parse_action (player : Player.player) input =
  match normalize input with
  | "d" -> Ok Card.Draw_card
  | command -> (
      match int_of_string_opt command with
      | None -> Error "Enter d to draw or a card number to play."
      | Some number when number < 1 || number > List.length player.hand ->
          Error "That card number is out of range."
      | Some number -> (
          match List.nth player.hand (number - 1) with
          | Card.Defuse ->
              Error "Defuse is used automatically when you draw a kitten."
          | Card.Exploding_Kitten ->
              Error "You cannot play an Exploding Kitten."
          | card -> Ok (Card.Play_card card)))

(** [parse_position size input] reads positions 1--4 or last/l and returns a
    zero-based insertion index. Requires: [size >= 0]. *)
let parse_position size input =
  match normalize input with
  | "last" | "l" -> Ok size
  | command -> (
      match int_of_string_opt command with
      | Some n when n >= 1 && n <= 4 && n - 1 <= size -> Ok (n - 1)
      | _ -> Error "Choose an available numbered position or last.")

(** [show_cards output cards] prints [cards] with one-based numbers. *)
let show_cards output cards =
  List.iteri
    (fun index card ->
      let name = card_to_string card in
      let name =
        match card with
        | Card.Defuse -> style "32" name
        | Card.Exploding_Kitten -> style "31" name
        | _ -> name
      in
      Printf.fprintf output "%d. %s\n" (index + 1) name)
    cards

(** [public_result id outcome] describes an action without private details. *)
let public_result id = function
  | Deck.Drew_card _ -> Printf.sprintf "Player %d drew a card." id
  | Deck.Defused_kitten _ ->
      style "32" (Printf.sprintf "Player %d used Defuse." id)
  | Deck.Player_eliminated id ->
      style "31" (Printf.sprintf "Player %d exploded!" id)
  | Deck.Played_card card ->
      Printf.sprintf "Player %d played %s." id (card_to_string card)
  | Deck.Saw_the_future _ ->
      Printf.sprintf "Player %d played See the Future." id

(** [take_action input output rng game player] reads a human move or chooses an
    AI move, then applies it through [Game]. Requires: [player] is current. *)
let take_action input output rng (game : Setup.setup) (player : Player.player) =
  match player.kind with
  | Player.Human ->
      let direction =
        if game.state.direction = Game_state.Clockwise then "Clockwise"
        else "Counterclockwise"
      in
      Printf.fprintf output "\n%s\n"
        (style "36"
           (Printf.sprintf "Player %d's turn | %s" player.player_id direction));
      Printf.fprintf output
        "Players left: %d | Draw pile: %d cards | Exploding Kittens: %d\n"
        game.state.remaining_players
        (List.length game.state.draw_pile)
        (game.state.remaining_players - 1);
      Printf.fprintf output "\nPlayer %d's hand:\n" player.player_id;
      show_cards output player.hand;
      output_string output "Defuse is used automatically.\n";
      let action =
        ask input output "d = draw, card number = play, q = quit: "
          (parse_action player)
      in
      let place_kitten size =
        let prompt =
          Printf.sprintf
            "Defuse used. Privately choose position 1-%d or last (q = quit): "
            (min 4 (size + 1))
        in
        ask input output prompt (parse_position size)
      in
      Game.perform_action ~place_kitten rng game action
  | Player.AI -> (
      let id = player.player_id in
      let profile =
        List.find_opt (fun p -> p.Setup.ai_id = id) game.ai_profiles
      in
      match (profile, Ai.observe game.state id) with
      | None, _ ->
          raise (Game_error (Printf.sprintf "Player %d has no AI profile." id))
      | Some _, Error _ ->
          raise (Game_error "Cannot create an observation for the current AI.")
      | Some profile, Ok observation ->
          Game.perform_action
            ~place_kitten:(Strategy.choose_kitten_position rng profile)
            rng game
            (Strategy.choose_action rng profile observation))

(** [with_stop_handler output action] runs [action] and clears private output on
    quit, EOF, or an invalid game. *)
let with_stop_handler output action =
  (try action () with
  | Quit | End_of_file ->
      clear_screen output;
      output_string output "Game stopped.\n"
  | Game_error message ->
      clear_screen output;
      Printf.fprintf output "%s\n" (style "31" ("Game stopped: " ^ message)));
  flush output

(** [play input output rng game] runs a game to a winner or a clean exit. Each
    human confirms the handoff before seeing private cards. *)
let play input output rng game =
  let pause prompt =
    ask input output (style "36" prompt) (fun command ->
        if command = "" then Ok ()
        else Error "Press Enter without typing anything, or q to quit.")
  in
  let show_events events =
    List.iter
      (fun message -> Printf.fprintf output "%s\n" message)
      (List.rev events)
  in
  let rec loop (game : Setup.setup) new_turn events =
    match game.state.status with
    | Game_state.Not_started -> raise (Game_error "The game has not started.")
    | Game_state.Finished winner ->
        show_events events;
        Printf.fprintf output "\n%s\n"
          (style "32" (Printf.sprintf "Player %d wins!" winner))
    | Game_state.In_progress -> (
        let player =
          match Game.current_player game with
          | Some player -> player
          | None -> raise (Game_error "The current player is missing.")
        in
        let human = player.kind = Player.Human in
        let events =
          if human && new_turn then (
            clear_screen output;
            show_events events;
            pause
              (Printf.sprintf
                 "\n\
                  Pass the computer to Player %d. Others look away.\n\
                  Press Enter when ready (q = quit): "
                 player.player_id);
            clear_screen output;
            [])
          else events
        in
        match take_action input output rng game player with
        | Error Deck.Empty_draw_pile ->
            raise (Game_error "The draw pile is empty.")
        | Error _ -> raise (Game_error "The action could not be applied.")
        | Ok (next_game, outcome) ->
            let message = public_result player.player_id outcome in
            if human then (
              Printf.fprintf output "%s\n" message;
              match outcome with
              | Deck.Drew_card card ->
                  Printf.fprintf output "You drew %s.\n" (card_to_string card)
              | Deck.Saw_the_future cards ->
                  output_string output "Upcoming cards (top first):\n";
                  show_cards output cards
              | _ -> ());
            let turn_ended =
              next_game.state.status <> Game_state.In_progress
              || next_game.state.current_player_id <> player.player_id
            in
            if human && turn_ended then (
              pause "Press Enter to hide your cards and finish your turn: ";
              clear_screen output);
            loop next_game turn_ended (message :: events))
  in
  with_stop_handler output (fun () ->
      match Game_state.validate game.Setup.state with
      | Error _ -> raise (Game_error "The game state is inconsistent.")
      | Ok () -> loop game true [])

(** [run input output rng] reads the seats, initializes a game, and plays it. *)
let run input output rng =
  with_stop_handler output (fun () ->
      Printf.fprintf output "%s\nType q at any prompt to quit.\n"
        (style "36" "Exploding Kittens");
      let count =
        ask input output "Number of players (2-8, q = quit): " (fun command ->
            match int_of_string_opt command with
            | Some n when n >= Setup.min_players && n <= Setup.max_players ->
                Ok n
            | _ -> Error "Choose a number from 2 to 8.")
      in
      let configs =
        List.init count (fun index ->
            let prompt =
              Printf.sprintf
                "Player %d: h = human, r = random AI, c = cautious AI, a = \
                 aggressive AI: "
                (index + 1)
            in
            ask input output prompt (function
              | "h" -> Ok Setup.Human_player
              | "r" -> Ok (Setup.Ai_player Setup.Random_play)
              | "c" -> Ok (Setup.Ai_player Setup.Cautious)
              | "a" -> Ok (Setup.Ai_player Setup.Aggressive)
              | _ -> Error "Choose h, r, c, or a (q = quit)."))
      in
      match Setup.init ~rng configs with
      | Error _ -> raise (Game_error "The player count is not supported.")
      | Ok game ->
          Printf.fprintf output "\nGame started: %d players.\n" count;
          play input output rng game)
