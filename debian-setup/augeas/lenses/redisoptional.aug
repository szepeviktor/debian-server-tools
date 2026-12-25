(* Redis/Valkey bind addresses may have a '-' prefix: an unavailable address
 * then does not prevent startup. Keep that prefix in the ip node's value.
 * Reuse the stock Redis grammar except for bind; do not autoload alongside it.
 *)
module RedisOptional =

let address = /-?/ . (Rx.ip | /\*|::\*/)
let bind_entry =
  let ip = Util.del_ws_spc . Quote.do_quote_opt_nil (store address) in
  Util.indent . [ key "bind" . [ label "ip" . ip ]+ ] . Util.eol

let entry = Redis.standard_entry
          | Redis.save_entry
          | Redis.renamecmd_entry
          | Redis.replicaof_entry
          | bind_entry
          | Redis.sentinel_entry
          | Redis.client_output_buffer_limit_entry

let lns = (Util.comment | Util.empty | entry)*
