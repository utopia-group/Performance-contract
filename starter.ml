(* Maps and sets over strings (used for effects) *)
module StringMap = Map.Make(String)
module StringSet = Set.Make(String)

(* Effect identifiers and costs *)
type effect_id = string
type cost = int

(* Program specification P_θ *)
type program_spec = {
  alphabet : char list;         (* allowed input characters X *)
  effects  : StringSet.t;       (* valid effects E *)
  costs    : cost StringMap.t;  (* effect -> cost *)
}

(* Check whether an effect is allowed *)
let is_valid_effect spec e =
  StringSet.mem e spec.effects

(* Get the cost of an effect *)
let cost_of spec e =
  match StringMap.find_opt e spec.costs with
  | Some c -> c
  | None -> failwith ("No cost defined for effect: " ^ e)


(* Build a spec from lists *)
let make_spec ~alphabet ~effects ~costs =
  let effect_set =
    List.fold_left (fun s e -> StringSet.add e s) StringSet.empty effects
  in
  let cost_map =
    List.fold_left (fun m (e,c) -> StringMap.add e c m) StringMap.empty costs
  in
  { alphabet; effects = effect_set; costs = cost_map }


  (* ---------- Strategy ---------- *)

(* Each node is identified by an integer ID *)
type node_id = int

(* One transition = one arrow in the strategy graph *)
type transition = {
  on_char : char;        (* input character that triggers this arrow *)
  emit    : effect_id;   (* effect produced *)
  goto    : node_id;     (* destination node *)
}

(* A node contains all outgoing transitions *)
type node = {
  id : node_id;
  transitions : transition list;
}

(* A strategy is a start node plus all nodes *)
type strategy = {
  start : node_id;
  nodes : node list;
}

(* Find a node by its ID *)
let find_node (strat : strategy) (nid : node_id) : node =
  match List.find_opt (fun n -> n.id = nid) strat.nodes with
  | Some n -> n
  | None -> failwith ("Unknown node id: " ^ string_of_int nid)

(* Choose the transition matching the current input character *)
let choose_transition (node : node) (ch : char) : transition =
  match List.find_opt (fun t -> t.on_char = ch) node.transitions with
  | Some t -> t
  | None ->
      failwith ("No transition from node " ^ string_of_int node.id ^
                " on '" ^ String.make 1 ch ^ "'")



(* ---------- Simulation on a fixed test string ---------- *)

(* One step of execution *)
type step = {
  from_node  : node_id;
  input_char : char;
  effect     : effect_id;
  step_cost  : int;
  to_node    : node_id;
}

(* Result of running a strategy on an input string *)
type run_result = {
  steps      : step list;       
  effects    : effect_id list;  
  total_cost : int;
  final_node : node_id;
}

let simulate (spec : program_spec) (strat : strategy) (input : string) : run_result =
  let len = String.length input in

  (* i = position in input
     curr = current node
     acc_steps = list of steps taken so far
     acc_effects = list of effects emitted so far
     acc_cost = total cost so far *)
  let rec loop i curr acc_steps acc_effects acc_cost =
    if i = len then
      {
        steps = List.rev acc_steps;
        effects = List.rev acc_effects;
        total_cost = acc_cost;
        final_node = curr;
      }
    else
      let ch = input.[i] in
      let node = find_node strat curr in
      let t = choose_transition node ch in

      (* Cost of the single effect emitted on the transition *)
      let c = cost_of spec t.emit in

      let st = {
        from_node = curr;
        input_char = ch;
        effect = t.emit;
        step_cost = c;
        to_node = t.goto;
      } in

      (* Advance to next input symbol and next node *)
      loop (i + 1) t.goto
        (st :: acc_steps)
        (t.emit :: acc_effects)
        (acc_cost + c)
  in

  loop 0 strat.start [] [] 0



  (* ---------- Run a concrete example ---------- *)

  (* build program spec *)
let () =
  let spec =
    make_spec
      ~alphabet:['a'; 'b']
      ~effects:["e"; "f"; "g"]
      ~costs:[("e",1); ("f",3); ("g",10)]
  in

  (* example strategy *)
  let strat =
    {
      start = 0;
      nodes = [
        { id = 0; transitions = [
            { on_char='a'; emit="e"; goto=1 };
            { on_char='b'; emit="f"; goto=2 };
          ]};
        { id = 1; transitions = [
            { on_char='a'; emit="e"; goto=1 };
            { on_char='b'; emit="g"; goto=2 };
          ]};
        { id = 2; transitions = [
            { on_char='a'; emit="f"; goto=0 };
            { on_char='b'; emit="e"; goto=2 };
          ]};
      ];
    }
  in

  (* fixed test input *)
  let input = "ababa" in

  (* run simulation *)
  let result = simulate spec strat input in

  (* print results *)
  Printf.printf "input      = %s\n" input;
  Printf.printf "effects    = %s\n" (String.concat "" result.effects);
  Printf.printf "total_cost = %d\n" result.total_cost;
  Printf.printf "final_node = %d\n\n" result.final_node;

  (* step-by-step trace *)
  List.iter (fun st ->
    Printf.printf "node %d --(%c / %s, cost %d)--> node %d\n"
      st.from_node
      st.input_char
      st.effect
      st.step_cost
      st.to_node
  ) result.steps


(* ---------- Run a slightly more complicated example ---------- *)

let () =
  let spec =
    make_spec
      ~alphabet:['a'; 'b'; 'c']
      ~effects:["e"; "f"; "g"; "h"]
      ~costs:[("e",1); ("f",3); ("g",10); ("h",2)]
  in

  (* Strategy with 4 nodes: 0=start, 1,2,3 *)
  let strat : strategy =
    {
      start = 0;
      nodes = [
        { id = 0; transitions = [
            { on_char='a'; emit="e"; goto=1 };
            { on_char='b'; emit="f"; goto=2 };
            { on_char='c'; emit="h"; goto=3 };
          ]};

        { id = 1; transitions = [
            { on_char='a'; emit="e"; goto=1 };  
            { on_char='b'; emit="g"; goto=3 };  
            { on_char='c'; emit="h"; goto=2 };
          ]};

        { id = 2; transitions = [
            { on_char='a'; emit="f"; goto=0 }; 
            { on_char='b'; emit="e"; goto=2 };  
            { on_char='c'; emit="g"; goto=1 };
          ]};

        { id = 3; transitions = [
            { on_char='a'; emit="h"; goto=2 };
            { on_char='b'; emit="f"; goto=0 };
            { on_char='c'; emit="e"; goto=3 };  
          ]};
      ];
    }
  in

  let input = "abccabacb" in

  let r = simulate spec strat input in

  (* Print summary *)
  Printf.printf "input      = %s\n" input;
  Printf.printf "effects    = %s\n" (String.concat "" r.effects);
  Printf.printf "total_cost = %d\n" r.total_cost;
  Printf.printf "final_node = %d\n\n" r.final_node;

  (* Print per-step trace *)
  List.iter (fun st ->
    Printf.printf "node %d --(%c / %s, cost %d)--> node %d\n"
      st.from_node st.input_char st.effect st.step_cost st.to_node
  ) r.steps
