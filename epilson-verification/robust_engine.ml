type sexp =
  | Atom of string
  | List of sexp list

let a s = Atom s
let l xs = List xs
let app f xs = l (a f :: xs)

let rec sexp_to_string = function
  | Atom s -> s
  | List xs -> "(" ^ String.concat " " (List.map sexp_to_string xs) ^ ")"

let print_sexp s = print_endline (sexp_to_string s)

let bool b = if b then a "true" else a "false"
let int n = a (string_of_int n)
let real s = a s

let and_ xs = match xs with [] -> bool true | [x] -> x | _ -> app "and" xs
let or_ xs = match xs with [] -> bool false | [x] -> x | _ -> app "or" xs
let not_ x = app "not" [x]
let implies p q = app "=>" [p; q]
let eq x y = app "=" [x; y]
let neq x y = not_ (eq x y)
let lt x y = app "<" [x; y]
let le x y = app "<=" [x; y]
let gt x y = app ">" [x; y]
let ge x y = app ">=" [x; y]
let add x y = app "+" [x; y]
let sub x y = app "-" [x; y]
let mul x y = app "*" [x; y]
let div x y = app "/" [x; y]
let abs x = app "abs" [x]
let ite c t e = app "ite" [c; t; e]
let distinct xs = app "distinct" xs
let max_ x y = ite (ge x y) x y
let min_ x y = ite (le x y) x y
let forall vars body = app "forall" [l vars; body]
let exists vars body = app "exists" [l vars; body]
let assert_ e = l [a "assert"; e]
let declare_const name sort = l [a "declare-const"; a name; a sort]
let declare_fun name args ret = l [a "declare-fun"; a name; l (List.map a args); a ret]
let define_fun name args ret body = l [a "define-fun"; a name; l args; a ret; body]
let get_model = l [a "get-model"]
let check_sat = l [a "check-sat"]
let set_logic s = l [a "set-logic"; a s]
let set_option k v = l [a "set-option"; a k; a v]
let named_assert name e = assert_ (app "!" [e; a (":named"); a name])

let var name sort = l [a name; a sort]

type sort =
  | BoolSort
  | IntSort
  | RealSort
  | CustomSort of string

let string_of_sort = function
  | BoolSort -> "Bool"
  | IntSort -> "Int"
  | RealSort -> "Real"
  | CustomSort s -> s

type decl = { name : string; sort : sort }

type transition_style =
  | ClosedStep
  | OpenStep

type symb_game = {
  logic : string;
  prelude : sexp list;
  state_vars : decl list;
  obs_vars : decl list;
  action_vars : decl list;
  local_vars : decl list;
  params : decl list;
  init : sexp;
  obs_rel : sexp;
  strategy : sexp;
  trans : sexp;
  safety : sexp;
  invariant : sexp;
  transition_style : transition_style;
}

let uniq_by_name ds =
  let rec go seen acc = function
    | [] -> List.rev acc
    | d :: tl ->
        if List.mem d.name seen then go seen acc tl
        else go (d.name :: seen) (d :: acc) tl
  in
  go [] [] ds

let curr d = d.name
let next d = d.name ^ "_next"

let rec subst env expr =
  match expr with
  | Atom s -> (try List.assoc s env with Not_found -> expr)
  | List xs -> List (List.map (subst env) xs)

let rename_to_next decls expr =
  let env = List.map (fun d -> (d.name, a (next d))) decls in
  subst env expr

let all_decls g = uniq_by_name (g.params @ g.state_vars @ g.obs_vars @ g.action_vars @ g.local_vars)
let curr_quantified g = uniq_by_name (g.state_vars @ g.obs_vars)
let step_quantified g = uniq_by_name (g.state_vars @ g.obs_vars @ g.action_vars @ g.local_vars @ List.map (fun d -> { d with name = next d }) (g.state_vars @ g.obs_vars))

let declare_next_state_vars g =
  List.map (fun d -> declare_const (next d) (string_of_sort d.sort)) (g.state_vars @ g.obs_vars)

let declarations g =
  List.map (fun d -> declare_const d.name (string_of_sort d.sort)) (all_decls g) @ declare_next_state_vars g

let initiation_vc g =
  forall (List.map (fun d -> var d.name (string_of_sort d.sort)) (curr_quantified g))
    (implies g.init g.invariant)

let consecution_body g =
  let inv_next = rename_to_next (g.state_vars @ g.obs_vars) g.invariant in
  let antecedent =
    match g.transition_style with
    | ClosedStep -> and_ [g.invariant; g.obs_rel; g.strategy; g.trans]
    | OpenStep ->
        and_ [
          g.invariant;
          g.obs_rel;
          g.strategy;
          g.trans;
          rename_to_next (g.state_vars @ g.obs_vars) g.safety;
        ]
  in
  implies antecedent inv_next

let consecution_vc g =
  forall (List.map (fun d -> var d.name (string_of_sort d.sort)) (step_quantified g))
    (consecution_body g)

let safety_vc g =
  forall (List.map (fun d -> var d.name (string_of_sort d.sort)) (curr_quantified g))
    (implies g.invariant g.safety)

let emit_query g =
  named_assert "robust_vc_neg"
    (not_ (and_ [initiation_vc g; consecution_vc g; safety_vc g]))

let emit_game g =
  let is_datatype_decl = function
    | List (Atom "declare-datatypes" :: _) -> true
    | _ -> false
  in
  let datatype_prelude, other_prelude = List.partition is_datatype_decl g.prelude in
  print_sexp (set_logic g.logic);
  print_sexp (set_option ":produce-models" "true");
  List.iter print_sexp datatype_prelude;
  List.iter print_sexp (declarations g);
  List.iter print_sexp other_prelude;
  print_sexp (emit_query g);
  print_sexp check_sat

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

let req_opt assoc key =
  try Some (List.assoc key assoc) with Not_found -> None

let action_datatype actions =
  l [a "declare-datatypes"; l []; l [l (a "Action" :: List.map a actions)]]

let lower_opt assoc key default =
  req_opt assoc key |> Option.map String.lowercase_ascii |> Option.value ~default

let req_or assoc key fallback_key =
  match req_opt assoc key with
  | Some v -> v
  | None -> req assoc fallback_key

let mk_uav assoc =
  let state_vars = [ { name = "alt"; sort = RealSort } ] in
  let obs_vars = [ { name = "alt_hat"; sort = RealSort } ] in
  let action_vars = [ { name = "act"; sort = CustomSort "Action" } ] in
  let local_vars = [ { name = "d"; sort = RealSort } ] in
  let params =
    List.map (fun n -> { name = n; sort = RealSort })
      [ "L"; "U"; "T"; "u"; "delta_down"; "delta_up"; "epsilon"; "m"; "m_up"; "m_down" ]
  in
  let alt = a "alt" and alt2 = a "alt_next" in
  let obs = a "alt_hat" and obs2 = a "alt_hat_next" in
  let act = a "act" and d = a "d" in
  let lbound = a "L" and ubound = a "U" and target = a "T" in
  let u = a "u" and delta_down = a "delta_down" and delta_up = a "delta_up" and epsilon = a "epsilon" and margin = a "m" in
  let margin_up = a "m_up" and margin_down = a "m_down" in
  let strategy_kind = lower_opt assoc "strategy_kind" "threshold_margin" in
  let action_effect =
    ite (eq act (a "Up")) u
      (ite (eq act (a "Hold")) (a "0.0") (sub (a "0.0") u))
  in
  let init = and_ [le lbound alt; le alt ubound; le (abs (sub obs alt)) epsilon] in
  let obs_rel = le (abs (sub obs alt)) epsilon in
  let threshold_strategy =
    ite (ge obs (add target margin))
      (eq act (a "Down"))
      (ite (le obs (sub target margin)) (eq act (a "Up")) (eq act (a "Hold")))
  in
  let threshold_no_hold_strategy =
    ite (ge obs target) (eq act (a "Down")) (eq act (a "Up"))
  in
  let biased_threshold_strategy =
    ite (ge obs (add target margin_up))
      (eq act (a "Down"))
      (ite (le obs (sub target margin_down)) (eq act (a "Up")) (eq act (a "Hold")))
  in
  let strategy =
    match strategy_kind with
    | "threshold_margin" -> threshold_strategy
    | "threshold_no_hold" -> threshold_no_hold_strategy
    | "biased_threshold" -> biased_threshold_strategy
    | "always_hold" -> eq act (a "Hold")
    | "always_up" -> eq act (a "Up")
    | "always_down" -> eq act (a "Down")
    | s -> failwith ("Unknown UAV strategy_kind: " ^ s)
  in
  let trans =
    and_ [
      le (sub (a "0.0") delta_down) d;
      le d delta_up;
      eq alt2 (add (add alt action_effect) d);
      le (abs (sub obs2 alt2)) epsilon;
    ]
  in
  let safety = and_ [le lbound alt; le alt ubound] in
  let threshold_invariant =
    and_ [
      safety;
      le (abs (sub obs alt)) epsilon;
      ite (ge obs (add target margin))
        (ge alt (add lbound (add u delta_down)))
        (ite (le obs (sub target margin))
           (le alt (sub ubound (add u delta_up)))
           (and_ [ge alt (add lbound delta_down); le alt (sub ubound delta_up)]));
    ]
  in
  let threshold_no_hold_invariant =
    and_ [
      safety;
      le (abs (sub obs alt)) epsilon;
      ite (ge obs target)
        (ge alt (add lbound (add u delta_down)))
        (le alt (sub ubound (add u delta_up)));
    ]
  in
  let biased_threshold_invariant =
    and_ [
      safety;
      le (abs (sub obs alt)) epsilon;
      ite (ge obs (add target margin_up))
        (ge alt (add lbound (add u delta_down)))
        (ite (le obs (sub target margin_down))
           (le alt (sub ubound (add u delta_up)))
           (and_ [ge alt (add lbound delta_down); le alt (sub ubound delta_up)]));
    ]
  in
  let invariant =
    match strategy_kind with
    | "threshold_margin" -> threshold_invariant
    | "threshold_no_hold" -> threshold_no_hold_invariant
    | "biased_threshold" -> biased_threshold_invariant
    | "always_hold" | "always_up" | "always_down" ->
        and_ [safety; le (abs (sub obs alt)) epsilon]
    | _ -> assert false
  in
  {
    logic = "ALL";
    prelude =
      [ action_datatype ["Up"; "Hold"; "Down"] ]
      @ List.map (fun (k,v) -> assert_ (eq (a k) (a v))) [
          ("L", req assoc "L"); ("U", req assoc "U"); ("T", req assoc "T");
          ("u", req assoc "u");
          ("delta_down", req_or assoc "delta_down" "delta");
          ("delta_up", req_or assoc "delta_up" "delta");
          ("epsilon", req assoc "epsilon");
          ("m", req assoc "m");
          ("m_up", req_opt assoc "m_up" |> Option.value ~default:(req assoc "m"));
          ("m_down", req_opt assoc "m_down" |> Option.value ~default:(req assoc "m"))
        ]
      @ [
          assert_ (lt lbound ubound);
          assert_ (lt (a "0.0") u);
          assert_ (le (a "0.0") delta_down);
          assert_ (le (a "0.0") delta_up);
          assert_ (le (a "0.0") epsilon);
          assert_ (le lbound target);
          assert_ (le target ubound);
          assert_ (le (a "0.0") margin);
          assert_ (le (a "0.0") margin_up);
          assert_ (le (a "0.0") margin_down);
        ];
    state_vars; obs_vars; action_vars; local_vars; params;
    init; obs_rel; strategy; trans; safety; invariant;
    transition_style = ClosedStep;
  }

let mk_robot assoc =
  let state_vars = [
    { name = "x"; sort = RealSort };
    { name = "y"; sort = RealSort };
    { name = "steps"; sort = IntSort };
  ] in
  let obs_vars = [
    { name = "x_hat"; sort = RealSort };
    { name = "y_hat"; sort = RealSort };
    { name = "steps_hat"; sort = IntSort };
  ] in
  let action_vars = [ { name = "act"; sort = CustomSort "Action" } ] in
  let local_vars = [] in
  let params =
    [ { name = "eps_y"; sort = RealSort };
      { name = "eps_x"; sort = RealSort };
      { name = "max_steps"; sort = IntSort } ]
  in
  let x = a "x" and y = a "y" and steps = a "steps" in
  let x2 = a "x_next" and y2 = a "y_next" and steps2 = a "steps_next" in
  let xh = a "x_hat" and yh = a "y_hat" and sh = a "steps_hat" in
  let act = a "act" in
  let eps_y = a "eps_y" and eps_x = a "eps_x" and max_steps = a "max_steps" in
  let init = and_ [eq x (a "0.0"); eq y (a "0.0"); eq steps (a "0"); le (abs (sub xh x)) eps_x; le (abs (sub yh y)) eps_y; eq sh steps] in
  let obs_rel = and_ [le (abs (sub xh x)) eps_x; le (abs (sub yh y)) eps_y; eq sh steps] in
  let strategy =
    ite (lt xh (a "6.0"))
      (eq act (a "E"))
      (ite (lt yh (a "0.0")) (eq act (a "N")) (ite (gt yh (a "0.0")) (eq act (a "S")) (eq act (a "E"))))
  in
  let move_n = and_ [eq x2 x; ge y2 (add y (a "1.0")); le y2 (add y (a "1.5"))] in
  let move_s = and_ [eq x2 x; ge y2 (sub y (a "1.5")); le y2 (sub y (a "1.0"))] in
  let move_e = and_ [eq x2 (add x (a "2.0")); eq y2 y] in
  let move_w = and_ [eq x2 (sub x (a "2.0")); eq y2 y] in
  let trans = and_ [
    eq steps2 (add steps (a "1"));
    or_ [and_ [eq act (a "N"); move_n]; and_ [eq act (a "S"); move_s]; and_ [eq act (a "E"); move_e]; and_ [eq act (a "W"); move_w]];
    le (abs (sub (a "x_hat_next") x2)) eps_x;
    le (abs (sub (a "y_hat_next") y2)) eps_y;
    eq (a "steps_hat_next") steps2;
  ] in
  let err = or_ [or_ [and_ [lt x (a "5.0"); ge x2 (a "5.0")]; and_ [gt x (a "5.0"); le x2 (a "5.0")]]; le y2 (a "0.0"); ge y2 (a "2.0")] in
  let safety = and_ [gt x (a "-1.0"); lt x (a "9.0"); gt y (a "-4.0"); lt y (a "4.0"); not_ err; or_ [le steps max_steps; ge x (a "6.0")]] in
  let invariant = and_ [safety; obs_rel] in
  {
    logic = "ALL";
    prelude = [ action_datatype ["N"; "S"; "E"; "W"]; assert_ (eq eps_y (a (req assoc "eps_y"))); assert_ (eq eps_x (a (req_opt assoc "eps_x" |> Option.value ~default:(req assoc "eps_y")))); assert_ (eq max_steps (a (req_opt assoc "max_steps" |> Option.value ~default:"2"))); assert_ (le (a "0.0") eps_y); assert_ (le (a "0.0") eps_x) ];
    state_vars; obs_vars; action_vars; local_vars; params;
    init; obs_rel; strategy; trans; safety; invariant;
    transition_style = ClosedStep;
  }

let mk_cca assoc =
  let state_vars = [
    { name = "q"; sort = RealSort };
    { name = "rtt"; sort = RealSort };
    { name = "c"; sort = RealSort };
    { name = "r"; sort = RealSort };
  ] in
  let obs_vars = [
    { name = "rtt_hat"; sort = RealSort };
    { name = "ack_hat"; sort = RealSort };
  ] in
  let action_vars = [ { name = "a_rate"; sort = RealSort } ] in
  let local_vars = [ { name = "j"; sort = RealSort } ] in
  let params = List.map (fun n -> { name = n; sort = RealSort }) ["B"; "q0"; "r0"; "rtt0"; "c_min"; "c_max"; "r_min"; "r_max"; "rtt_base"; "k"; "J"; "eps_rtt"; "eps_ack"; "th_lo"; "th_hi"; "step"] in
  let q = a "q" and rtt = a "rtt" and c = a "c" and r = a "r" in
  let q2 = a "q_next" and rtt2 = a "rtt_next" and c2 = a "c_next" and r2 = a "r_next" in
  let rtt_hat = a "rtt_hat" and ack_hat = a "ack_hat" in
  let rtt_hat2 = a "rtt_hat_next" and ack_hat2 = a "ack_hat_next" in
  let a_rate = a "a_rate" and j = a "j" in
  let p s = a s in
  let min_rc = min_ r c and min_r2c2 = min_ r2 c2 in
  let obs_rel = and_ [le (abs (sub rtt_hat rtt)) (p "eps_rtt"); le (abs (sub ack_hat min_rc)) (p "eps_ack")] in
  let init = and_ [ge q (a "0.0"); le q (p "q0"); eq rtt (p "rtt0"); ge c (p "c_min"); le c (p "c_max"); eq r (p "r0"); obs_rel] in
  let strategy =
    and_ [
      ge a_rate (p "r_min");
      le a_rate (p "r_max");
      ite (gt rtt_hat (p "th_hi"))
        (eq a_rate (max_ (p "r_min") (sub r (p "step"))))
        (ite (lt rtt_hat (p "th_lo"))
           (eq a_rate (min_ (p "r_max") (add r (p "step"))))
           (eq a_rate r))
    ]
  in
  let trans = and_ [
    eq r2 a_rate;
    ge c2 (p "c_min"); le c2 (p "c_max");
    ge j (sub (a "0.0") (p "J")); le j (p "J");
    eq q2 (max_ (a "0.0") (add q (sub r2 c2)));
    eq rtt2 (add (add (p "rtt_base") (mul (p "k") q2)) j);
    le (abs (sub rtt_hat2 rtt2)) (p "eps_rtt");
    le (abs (sub ack_hat2 min_r2c2)) (p "eps_ack");
  ] in
  let safety = and_ [ge q (a "0.0"); lt q (p "B"); ge r (a "0.0")] in
  let invariant = and_ [safety; obs_rel; ge c (p "c_min"); le c (p "c_max")] in
  let binds = ["B"; "q0"; "r0"; "rtt0"; "c_min"; "c_max"; "r_min"; "r_max"; "rtt_base"; "k"; "J"; "eps_rtt"; "eps_ack"; "th_lo"; "th_hi"; "step"] |> List.map (fun k -> assert_ (eq (a k) (a (req assoc k)))) in
  {
    logic = "ALL";
    prelude = binds;
    state_vars; obs_vars; action_vars; local_vars; params;
    init; obs_rel; strategy; trans; safety; invariant;
    transition_style = ClosedStep;
  }

let build_game assoc =
  match String.lowercase_ascii (req assoc "game") with
  | "uav" -> mk_uav assoc
  | "robot" -> mk_robot assoc
  | "cca" -> mk_cca assoc
  | g -> failwith ("Unknown game: " ^ g)

let () =
  if Array.length Sys.argv <> 2 then begin
    prerr_endline "Usage: ./robust_engine config.file > query.smt2";
    exit 1
  end;
  let assoc = read_assoc Sys.argv.(1) in
  let game = build_game assoc in
  emit_game game
