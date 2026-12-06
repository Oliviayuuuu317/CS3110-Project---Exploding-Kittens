(** The terminal interface for local human and AI games. Input and output
    channels let tests supply commands and check the resulting messages. *)

val parse_action : Player.player -> string -> (Card.action, string) result
(** [parse_action player input] interprets [d] as drawing and a one-based card
    number as playing that card from [player]'s hand. It ignores case and
    surrounding spaces. Invalid input returns an explanation. *)

val parse_position : int -> string -> (int, string) result
(** [parse_position size input] converts positions 1 through 4, when they exist,
    or [last] / [l], to a zero-based kitten insertion index. [size] counts cards
    in the pile before reinsertion. Requires: [size >= 0]. *)

val play : in_channel -> out_channel -> Random.State.t -> Setup.setup -> unit
(** [play input output rng game] runs [game] through the supplied channels.
    Humans confirm each handoff before seeing private cards; AI turns use the
    configured strategies. It announces the winner, or stops with an explanation
    on invalid game data. [q], [quit], and end-of-input stop cleanly and clear
    the private display. Requires: each AI seat has one corresponding profile,
    as produced by [Setup.init]. *)

val run : in_channel -> out_channel -> Random.State.t -> unit
(** [run input output rng] asks for 2--8 human/AI seats, initializes a game, and
    runs it. Invalid selections are retried. [q], [quit], and end-of-input also
    stop cleanly during setup. *)
