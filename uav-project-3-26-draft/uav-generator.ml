type sexp =
  | Atom of string
  | List of sexp list

let a s = Atom s
let l xs = List xs
let app f xs = l (a f :: xs)

let and_ xs = app "and" xs
let not_ x = app "not" [x]
let implies p q = app "=>" [p; q]
let eq x y = app "=" [x; y]
let le x y = app "<=" [x; y]
let ge x y = app ">=" [x; y]
let add x y = app "+" [x; y]
let sub x y = app "-" [x; y]
let ite c t e = app "ite" [c; t; e]
let forall vars body = app "forall" [l vars; body]
let var name sort = l [a name; a sort]
let assert_ e = l [a "assert"; e]
let declare_const name sort = l [a "declare-const"; a name; a sort]
let define_fun name args ret body = l [a "define-fun"; a name; l args; a ret; body]

let rec sexp_to_string = function
  | Atom s -> s
  | List xs -> "(" ^ String.concat " " (List.map sexp_to_string xs) ^ ")"

let print_sexp s = print_endline (sexp_to_string s)

let rec subst env expr =
  match expr with
  | Atom s -> (try List.assoc s env with Not_found -> expr)
  | List xs -> List (List.map (subst env) xs)

type symb_game = {
  types : sexp list;
  init : sexp;
  trans : sexp;
  strategy : sexp;
  safety : sexp;
  invariant : sexp;
}

type config = {
  l_bound : string;
  u_bound : string;
  target : string;
  control_step : string;
  delta : string;
  epsilon : string;
  margin : string;
}

let trim = String.trim

let strip_comment s =
  match String.index_opt s '#' with
  | None -> s
  | Some i -> String.sub s 0 i

let parse_line line =
  let line = strip_comment line |> trim in
  if line = "" then None
  else
    match String.split_on_char '=' line with
    | [k; v] -> Some (trim k, trim v)
    | _ -> failwith ("Bad config line: " ^ line)

let read_assoc filename =
  let ch = open_in filename in
  let rec loop acc =
    match input_line ch with
    | line ->
        let acc = match parse_line line with None -> acc | Some kv -> kv :: acc in
        loop acc
    | exception End_of_file ->
        close_in ch;
        List.rev acc
  in
  loop []

let req assoc key =
  try List.assoc key assoc
  with Not_found -> failwith ("Missing config key: " ^ key)

let read_config filename =
  let assoc = read_assoc filename in
  {
    l_bound = req assoc "L";
    u_bound = req assoc "U";
    target = req assoc "T";
    control_step = req assoc "u";
    delta = req assoc "delta";
    epsilon = req assoc "epsilon";
    margin = req assoc "m";
  }

let action_datatype =
  l [a "declare-datatypes"; l []; l [l [a "Action"; a "Up"; a "Hold"; a "Down"]]]

let make_uav_game () =
  let x = a "alt" in
  let y = a "altObs" in
  let x2 = a "alt_next" in
  let y2 = a "altObs_next" in
  let act = a "a" in
  let dist = a "d" in

  let lbound = a "L" in
  let ubound = a "U" in
  let target = a "T" in
  let u = a "u" in
  let delta = a "delta" in
  let epsilon = a "epsilon" in
  let margin = a "m" in

  let init =
    and_ [
      le lbound x;
      le x ubound;
      le (sub x epsilon) y;
      le y (add x epsilon);
    ]
  in

  let safety = and_ [le lbound x; le x ubound] in

  let invariant =
    and_ [
      safety;
      le (sub x epsilon) y;
      le y (add x epsilon);
    ]
  in

  let delta_fun =
    define_fun "Delta" [var "act" "Action"] "Real"
      (ite (eq (a "act") (a "Up")) u
         (ite (eq (a "act") (a "Hold")) (a "0.0")
            (sub (a "0.0") u)))
  in

  let strategy =
    ite (ge y (add target margin))
      (eq act (a "Down"))
      (ite (le y (sub target margin))
         (eq act (a "Up"))
         (eq act (a "Hold")))
  in

  let trans =
    and_ [
      le (sub (a "0.0") delta) dist;
      le dist delta;
      eq x2 (add (add x (app "Delta" [act])) dist);
      le (sub x2 epsilon) y2;
      le y2 (add x2 epsilon);
    ]
  in

  ( { types = []; init; trans; strategy; safety; invariant }, delta_fun )

let emit_query game =
  let current_vars = [var "alt" "Real"; var "altObs" "Real"] in
  let step_vars =
    [ var "alt" "Real"; var "altObs" "Real"; var "a" "Action";
      var "alt_next" "Real"; var "altObs_next" "Real"; var "d" "Real" ]
  in
  let inv_next = subst [ ("alt", a "alt_next"); ("altObs", a "altObs_next") ] game.invariant in
  let initiation = forall current_vars (implies game.init game.invariant) in
  let consecution = forall step_vars (implies (and_ [game.invariant; game.strategy; game.trans]) inv_next) in
  let safety_clause = forall current_vars (implies game.invariant game.safety) in
  assert_ (not_ (and_ [initiation; consecution; safety_clause]))

let emit cfg =
  let game, delta_fun = make_uav_game () in
  print_sexp (l [a "set-logic"; a "ALL"]);
  print_sexp action_datatype;

  List.iter print_sexp [
    declare_const "L" "Real";
    declare_const "U" "Real";
    declare_const "T" "Real";
    declare_const "u" "Real";
    declare_const "delta" "Real";
    declare_const "epsilon" "Real";
    declare_const "m" "Real";
    declare_const "alt" "Real";
    declare_const "altObs" "Real";
    declare_const "alt_next" "Real";
    declare_const "altObs_next" "Real";
    declare_const "d" "Real";
    declare_const "a" "Action";
  ];

  List.iter print_sexp [
    assert_ (app "<" [a "L"; a "U"]);
    assert_ (app "<" [a "0.0"; a "u"]);
    assert_ (le (a "0.0") (a "delta"));
    assert_ (le (a "0.0") (a "epsilon"));
    assert_ (le (a "L") (a "T"));
    assert_ (le (a "T") (a "U"));
    assert_ (le (a "0.0") (a "m"));

    assert_ (eq (a "L") (a cfg.l_bound));
    assert_ (eq (a "U") (a cfg.u_bound));
    assert_ (eq (a "T") (a cfg.target));
    assert_ (eq (a "u") (a cfg.control_step));
    assert_ (eq (a "delta") (a cfg.delta));
    assert_ (eq (a "epsilon") (a cfg.epsilon));
    assert_ (eq (a "m") (a cfg.margin));
  ];

  print_sexp delta_fun;
  print_sexp (emit_query game);
  print_sexp (l [a "check-sat"]);
  print_sexp (l [a "get-model"])

let () =
  if Array.length Sys.argv <> 2 then begin
    prerr_endline "Usage: ./yourtool config.file";
    exit 1
  end;
  let cfg = read_config Sys.argv.(1) in
  emit cfg
