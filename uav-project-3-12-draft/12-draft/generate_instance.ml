open Yojson.Basic

(* parameters describing the UAV game *)
let instance =
  `Assoc [
    ("L", `Float 450.0);        (* lower safe altitude *)
    ("U", `Float 550.0);        (* upper safe altitude *)
    ("target", `Float 500.0);   (* desired altitude *)
    ("step", `Float 8.0);       (* control step size *)
    ("delta", `Float 2.0);      (* disturbance bound *)
    ("epsilon", `Float 3.0);    (* observation error *)
    ("margin", `Float 5.0);     (* controller threshold *)
    ("horizon", `Int 10);       (* number of time steps *)
    ("init_lo", `Float 495.0);  (* initial altitude range *)
    ("init_hi", `Float 505.0)
  ]

let () =
  Yojson.Basic.to_file "uav_instance.json" instance;
  print_endline "Wrote uav_instance.json"


  (* generate the SMT lib file directly *)