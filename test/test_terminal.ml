open Kittens

(** [player id kind hand] is an active test player with the supplied cards. *)
let player id kind hand =
  { Player.player_id = id; kind; hand; status = Player.Active }

(** [profile id strategy known] is the test AI's strategy and remembered cards.
*)
let profile id strategy known =
  { Setup.ai_id = id; strategy; known_top_cards = known }

(** [game players draw_pile profiles] starts a small scenario at player 1.
    Requires: at least two active players, with IDs starting at 1. *)
let game players draw_pile profiles =
  {
    Setup.state =
      {
        Game_state.players;
        draw_pile;
        discard_pile = [];
        current_player_id = 1;
        direction = Game_state.Clockwise;
        remaining_players = List.length players;
        status = Game_state.In_progress;
      };
    ai_profiles = profiles;
  }

(** [rng ()] provides reproducible randomness for a test. *)
let rng () = Random.State.make [| 42 |]

(** [find_from text part start] finds the next occurrence of [part] in [text] at
    or after [start], or [None]. Requires: [start >= 0]. *)
let rec find_from text part start =
  if start + String.length part > String.length text then None
  else if String.sub text start (String.length part) = part then Some start
  else find_from text part (start + 1)

(** [contains text part] is whether [text] contains [part]. *)
let contains text part = Option.is_some (find_from text part 0)

(** [occurrences text part] counts nonoverlapping occurrences of [part].
    Requires: [part] is nonempty. *)
let occurrences text part =
  let rec count start total =
    match find_from text part start with
    | None -> total
    | Some index -> count (index + String.length part) (total + 1)
  in
  count 0 0

(** [after text marker] is the suffix following the first [marker]. Raises
    [Failure] if the marker is missing. *)
let after text marker =
  match find_from text marker 0 with
  | None -> failwith ("Missing output: " ^ marker)
  | Some index ->
      let start = index + String.length marker in
      String.sub text start (String.length text - start)

(** [last_screen text] is what was printed after the last ANSI clear. *)
let last_screen text =
  let rec drop text =
    if contains text "\027[H" then drop (after text "\027[H") else text
  in
  drop text

(** [without_colors text] removes the UI's color codes. Clear-screen codes stay
    in the text so the privacy checks can still inspect them. *)
let without_colors text =
  let codes = [ "\027[0m"; "\027[31m"; "\027[32m"; "\027[36m" ] in
  let result = Buffer.create (String.length text) in
  let rec copy index =
    if index < String.length text then
      match
        List.find_opt
          (fun code ->
            index + String.length code <= String.length text
            && String.sub text index (String.length code) = code)
          codes
      with
      | Some code -> copy (index + String.length code)
      | None ->
          Buffer.add_char result text.[index];
          copy (index + 1)
  in
  copy 0;
  Buffer.contents result

(** [capture commands run] supplies a script to [run] and returns its output.
    Temporary files and channels are cleaned up even if the test fails. *)
let capture commands run =
  let input_path = Filename.temp_file "kittens-input-" ".txt" in
  let output_path = Filename.temp_file "kittens-output-" ".txt" in
  Fun.protect
    ~finally:(fun () ->
      Sys.remove input_path;
      Sys.remove output_path)
    (fun () ->
      let script = open_out input_path in
      output_string script commands;
      close_out script;
      let input = open_in input_path in
      let output = open_out output_path in
      Fun.protect
        ~finally:(fun () ->
          close_in_noerr input;
          close_out_noerr output)
        (fun () ->
          run input output;
          flush output);
      let result = open_in output_path in
      Fun.protect
        ~finally:(fun () -> close_in_noerr result)
        (fun () ->
          without_colors (really_input_string result (in_channel_length result))))

(** [transcript game commands] runs a scripted game through the real UI. *)
let transcript game commands =
  capture commands (fun input output ->
      Terminal.play input output (rng ()) game)

(** Drawing accepts spaces/case; card numbers select the current hand. Invalid
    numbers and automatic-only cards are rejected. *)
let test_action_input () =
  let player = player 1 Player.Human Card.[ Defuse; Skip; Exploding_Kitten ] in
  assert (Terminal.parse_action player " D " = Ok Card.Draw_card);
  assert (Terminal.parse_action player "2" = Ok (Card.Play_card Card.Skip));
  List.iter
    (fun input -> assert (Result.is_error (Terminal.parse_action player input)))
    [ ""; "abc"; "0"; "-1"; "4"; "999999999999999999999999"; "1"; "3" ];
  let empty = { player with hand = [] } in
  assert (Terminal.parse_action empty "d" = Ok Card.Draw_card);
  assert (Result.is_error (Terminal.parse_action empty "1"))

(** Insertion choices use one-based input, including small-pile boundaries;
    fifth position is disallowed even when a larger pile has room for it. *)
let test_position_input () =
  List.iter
    (fun (size, command, expected) ->
      assert (Terminal.parse_position size command = Ok expected))
    [
      (0, "1", 0);
      (0, "last", 0);
      (1, "2", 1);
      (2, "3", 2);
      (3, "4", 3);
      (6, "4", 3);
      (6, " LAST ", 6);
      (6, "l", 6);
    ];
  List.iter
    (fun (size, command) ->
      assert (Result.is_error (Terminal.parse_position size command)))
    [
      (0, "2");
      (1, "3");
      (2, "4");
      (6, "5");
      (6, "0");
      (6, "-1");
      (6, "");
      (6, "abc");
    ]

(** Human actions must update AI memory without sharing a human's future cards.
    Rejected actions must preserve the game and RNG. *)
let test_game_memory () =
  let pile = Card.[ Skip; Exploding_Kitten; Reverse ] in
  let before =
    game
      [
        player 1 Player.Human Card.[ See_the_Future; Defuse ];
        player 2 Player.AI Card.[ Defuse ];
      ]
      pile
      [ profile 2 Setup.Cautious pile ]
  in
  let random = rng () in
  let seen, outcome =
    Result.get_ok
      (Game.perform_action random before (Card.Play_card Card.See_the_Future))
  in
  assert (outcome = Deck.Saw_the_future pile);
  assert (seen.ai_profiles = before.ai_profiles);
  assert (seen.state.current_player_id = 1);
  let drawn, _ =
    Result.get_ok (Game.perform_action random seen Card.Draw_card)
  in
  assert (
    (List.hd drawn.ai_profiles).known_top_cards
    = Card.[ Exploding_Kitten; Reverse ]);
  let defused, _ =
    Result.get_ok
      (Game.perform_action
         ~place_kitten:(fun _ -> 0)
         random drawn Card.Draw_card)
  in
  assert (defused.state.current_player_id = 1);
  assert (
    (List.hd defused.ai_profiles).known_top_cards
    = Card.[ Exploding_Kitten; Reverse ]);
  let hidden, _ =
    Result.get_ok
      (Game.perform_action
         ~place_kitten:(fun _ -> 1)
         random defused Card.Draw_card)
  in
  assert ((List.hd hidden.ai_profiles).known_top_cards = []);
  assert (hidden.state.draw_pile = Card.[ Reverse; Exploding_Kitten ]);
  assert (Game_state.validate hidden.state = Ok ());
  let random_copy = Random.State.copy random in
  assert (
    Game.perform_action random hidden (Card.Play_card Card.Shuffle)
    = Error (Deck.Card_not_in_hand Card.Shuffle));
  assert (Random.State.bits random = Random.State.bits random_copy)

(** No hand appears before its owner's readiness confirmation. The previous
    player cannot reveal the next hand just by ending their own turn. *)
let test_handoff () =
  let game =
    game
      [
        player 1 Player.Human Card.[ Defuse ];
        player 2 Player.Human Card.[ Reverse ];
      ]
      Card.[ Skip; Exploding_Kitten ]
      []
  in
  let waiting = transcript game "" in
  assert (contains waiting "Pass the computer to Player 1.");
  assert (not (contains waiting "'s hand:"));
  let waiting = transcript game "d\n" in
  assert (contains waiting "Press Enter without typing anything");
  assert (not (contains waiting "'s hand:"));
  let ended = transcript game "\nd\n\n" in
  assert (contains ended "You drew Skip.");
  assert (contains ended "Pass the computer to Player 2.");
  assert (not (contains ended "Player 2's hand:"));
  assert (last_screen ended = "Game stopped.\n");
  let next = transcript game "\nd\n\n\nq\n" in
  assert (contains next "Player 2's hand:\n1. Reverse");
  let public = after next "Pass the computer to Player 2." in
  assert (not (contains public "You drew Skip."));
  assert (not (contains public "Player 1's hand:"));
  assert (last_screen next = "Game stopped.\n")

(** Invalid actions retry without consuming the hand or ending the turn. *)
let test_invalid_action_retry () =
  let game =
    game
      [ player 1 Player.Human Card.[ Defuse; Skip ]; player 2 Player.Human [] ]
      Card.[ Exploding_Kitten ]
      []
  in
  let text = transcript game "\nbad\n0\n1\n2\n\n" in
  assert (contains text "That card number is out of range.");
  assert (contains text "Defuse is used automatically when you draw a kitten.");
  assert (occurrences text "Pass the computer to Player 1." = 1);
  assert (contains text "Player 1 played Skip.");
  assert (contains text "Pass the computer to Player 2.");
  assert (not (contains text "You drew"))

(** See the Future displays exactly the engine's top three cards, and both it
    and Shuffle let the same human continue without another handoff. *)
let test_continuing_cards () =
  let game =
    game
      [
        player 1 Player.Human Card.[ See_the_Future; Shuffle ];
        player 2 Player.Human [];
      ]
      Card.[ Skip; Exploding_Kitten; Defuse; Reverse ]
      []
  in
  let text = transcript game "\n1\n1\nq\n" in
  assert (
    contains text
      "Upcoming cards (top first):\n1. Skip\n2. Exploding Kitten\n3. Defuse\n");
  assert (not (contains text "4. Reverse"));
  assert (occurrences text "Pass the computer to Player 1." = 1);
  assert (occurrences text "Player 1's hand:" = 3);
  assert (contains text "Player 1 played Shuffle.");
  assert (not (contains text "Pass the computer to Player 2."));
  let first = player 1 Player.Human Card.[ See_the_Future; Skip ] in
  let game =
    {
      game with
      state = { game.state with players = [ first; player 2 Player.Human [] ] };
    }
  in
  let text = transcript game "\n1\n1\n\n" in
  let public = after text "Pass the computer to Player 2." in
  assert (not (contains public "Upcoming cards"));
  assert (not (contains public "Exploding Kitten"))

(** Reverse must hand control to player 3 in a three-person clockwise game. *)
let test_reverse_handoff () =
  let game =
    game
      [
        player 1 Player.Human Card.[ Reverse ];
        player 2 Player.Human [];
        player 3 Player.Human [];
      ]
      Card.[ Exploding_Kitten; Exploding_Kitten ]
      []
  in
  let text = transcript game "\n1\n\n" in
  assert (contains text "Pass the computer to Player 3.");
  assert (not (contains text "Pass the computer to Player 2."))

(** A private bottom insertion allows the next player to draw Skip; a top
    insertion eliminates that player. Bad position input is retried first. *)
let test_human_defuse () =
  let game =
    game
      [ player 1 Player.Human Card.[ Defuse ]; player 2 Player.Human [] ]
      Card.[ Exploding_Kitten; Skip; Reverse; Shuffle; See_the_Future ]
      []
  in
  let bottom = transcript game "\nd\n5\nlast\n\n\nd\n\n" in
  assert (contains bottom "Choose an available numbered position or last.");
  assert (contains bottom "You drew Skip.");
  assert (not (contains bottom "exploded!"));
  assert (
    not
      (contains
         (after bottom "Pass the computer to Player 2.")
         "Privately choose"));
  let top = transcript game "\nd\n1\n\n\nd\n\n" in
  assert (contains top "Player 2 exploded!");
  assert (contains (last_screen top) "Player 1 wins!");
  assert (not (contains (last_screen top) "Privately choose"))

(** AI future cards and AI hands stay private. See the Future keeps the AI
    active until it draws the only kitten, making player 2 the winner. *)
let test_ai_privacy () =
  let game =
    game
      [ player 1 Player.AI Card.[ See_the_Future ]; player 2 Player.AI [] ]
      Card.[ Exploding_Kitten ]
      [ profile 1 Setup.Cautious []; profile 2 Setup.Aggressive [] ]
  in
  let text = transcript game "" in
  assert (contains text "Player 1 played See the Future.");
  assert (contains text "Player 1 exploded!");
  assert (occurrences text "Player 2 wins!" = 1);
  assert (not (contains text "Upcoming cards"));
  assert (not (contains text "'s hand:"));
  assert (not (contains text "press Enter"))

(** A human and an aggressive AI both defuse the sole kitten. The AI puts it on
    top automatically, so the human's next draw loses the complete game. *)
let test_mixed_game () =
  let mixed =
    game
      [
        player 1 Player.Human Card.[ Defuse ];
        player 2 Player.AI Card.[ Defuse ];
      ]
      Card.[ Exploding_Kitten ]
      [ profile 2 Setup.Aggressive [] ]
  in
  let text = transcript mixed "\nd\nlast\n\n\nd\n\n" in
  assert (occurrences text "Privately choose" = 1);
  assert (contains text "Player 2 used Defuse.");
  assert (contains text "Player 1 exploded!");
  assert (contains text "Player 2 wins!");
  assert (not (contains text "Player 2's hand:"));
  assert (not (contains text "Pass the computer to Player 2."));
  (* A larger pile distinguishes the two AI insertion strategies. *)
  let placement strategy =
    let game =
      game
        [ player 1 Player.AI Card.[ Defuse ]; player 2 Player.Human [] ]
        Card.[ Exploding_Kitten; Skip; Reverse; Shuffle ]
        [ profile 1 strategy [] ]
    in
    transcript game "\nd\n\n"
  in
  let aggressive = placement Setup.Aggressive in
  assert (contains aggressive "Player 2 exploded!");
  assert (contains aggressive "Player 1 wins!");
  assert (not (contains aggressive "Privately choose"));
  let cautious = placement Setup.Cautious in
  assert (contains cautious "You drew Skip.");
  assert (not (contains cautious "exploded!"));
  assert (not (contains cautious "Privately choose"))

(** Every strategy, and a mix of all three, can finish terminal games with 2--8
    AI players. No human input or private card output is needed. *)
let test_complete_ai_games () =
  List.iter
    (fun strategies ->
      for count = 2 to 8 do
        let configs =
          List.init count (fun index ->
              Setup.Ai_player
                (List.nth strategies (index mod List.length strategies)))
        in
        let random = rng () in
        let game = Result.get_ok (Setup.init ~rng:random configs) in
        let text =
          capture "" (fun input output ->
              Terminal.play input output random game)
        in
        assert (occurrences text " wins!" = 1);
        assert (not (contains text "Game stopped"));
        assert (not (contains text "'s hand:"));
        assert (not (contains text "Upcoming cards"));
        assert (not (contains text "Privately choose"))
      done)
    [
      [ Setup.Random_play ];
      [ Setup.Cautious ];
      [ Setup.Aggressive ];
      [ Setup.Random_play; Setup.Cautious; Setup.Aggressive ];
    ]

(** The setup menu retries invalid counts and controllers, then runs the
    selected all-AI game. Human selection stops at its private handoff. *)
let test_setup_menu () =
  let run commands =
    capture commands (fun input output -> Terminal.run input output (rng ()))
  in
  let text = run "abc\n1\n9\n2\nx\nr\na\n" in
  assert (occurrences text "Choose a number from 2 to 8." = 3);
  assert (contains text "Choose h, r, c, or a");
  assert (contains text "Game started: 2 players.");
  assert (occurrences text " wins!" = 1);
  let text = run "2\nh\nc\n" in
  assert (contains text "Pass the computer to Player 1.");
  assert (not (contains text "'s hand:"));
  assert (last_screen text = "Game stopped.\n")

(** Quit and EOF work during setup, handoff, card choice, Defuse placement, and
    end-of-turn confirmation. They always clear private output. *)
let test_quit_and_eof () =
  let game =
    game
      [ player 1 Player.Human Card.[ Defuse ]; player 2 Player.Human [] ]
      Card.[ Exploding_Kitten ]
      []
  in
  List.iter
    (fun commands ->
      assert (last_screen (transcript game commands) = "Game stopped.\n"))
    [
      "";
      "q\n";
      "\n";
      "\nquit\n";
      "\nd\n";
      "\nd\nq\n";
      "\nd\nlast\n";
      "\nd\nlast\nq\n";
    ];
  List.iter
    (fun commands ->
      let text =
        capture commands (fun input output ->
            Terminal.run input output (rng ()))
      in
      assert (last_screen text = "Game stopped.\n"))
    [ ""; "q\n"; "2\n"; "2\nh\nquit\n" ]

(** Broken game data reports a clear error instead of looping or revealing a
    hand. An AI without its profile is also rejected. *)
let test_invalid_game () =
  let game =
    game
      [ player 1 Player.AI []; player 2 Player.Human [] ]
      Card.[ Exploding_Kitten ]
      []
  in
  assert (contains (transcript game "") "Player 1 has no AI profile.");
  let invalid =
    { game with state = { game.state with remaining_players = 5 } }
  in
  assert (contains (transcript invalid "") "The game state is inconsistent.")

(** The status bar shows a real starting deal. Defuse preserves the kitten
    count; an elimination decreases it at the next human turn. *)
let test_status_display () =
  let initial =
    Result.get_ok
      (Setup.init ~rng:(rng ()) (List.init 3 (fun _ -> Setup.Human_player)))
  in
  assert (
    contains
      (transcript initial "\nq\n")
      "Players left: 3 | Draw pile: 14 cards | Exploding Kittens: 2");
  let game =
    game
      [
        player 1 Player.Human Card.[ Defuse ];
        player 2 Player.Human [];
        player 3 Player.Human [];
      ]
      Card.[ Exploding_Kitten; Skip; Exploding_Kitten; Reverse ]
      []
  in
  let text = transcript game "\nd\n1\n\n\nd\n\n\nq\n" in
  assert (
    occurrences text
      "Players left: 3 | Draw pile: 4 cards | Exploding Kittens: 2"
    = 2);
  assert (contains text "Player 2 exploded!");
  assert (contains text "Player 3's turn | Clockwise");
  assert (
    contains text "Players left: 2 | Draw pile: 3 cards | Exploding Kittens: 1")

let () =
  test_action_input ();
  test_position_input ();
  test_game_memory ();
  test_handoff ();
  test_invalid_action_retry ();
  test_continuing_cards ();
  test_reverse_handoff ();
  test_human_defuse ();
  test_ai_privacy ();
  test_mixed_game ();
  test_complete_ai_games ();
  test_setup_menu ();
  test_quit_and_eof ();
  test_invalid_game ();
  test_status_display ()
