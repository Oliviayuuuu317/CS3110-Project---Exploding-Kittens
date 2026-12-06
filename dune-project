(lang dune 3.24)

(name kittens)

(generate_opam_files true)

(source
 (github Oliviayuuuu317/CS3110-Project---Exploding-Kittens))

(authors "Eleene, Lora, Suzy, Olivia, Daniel")

(maintainers "Eleene, Lora, Suzy, Olivia, Daniel")

(documentation https://github.com/Oliviayuuuu317/CS3110-Project---Exploding-Kittens#readme)

(package
 (name kittens)
 (synopsis "A terminal Exploding Kittens game")
 (description "A local game for 2-8 human or AI players with three AI strategies.")
 (depends (ocaml (>= 5.3)))
 (tags
  ("game" "terminal" "ocaml")))
