let () =
  let rng = Random.State.make_self_init () in
  Kittens.Terminal.run stdin stdout rng
