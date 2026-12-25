(* unscd 0.54: nscd.c parse_conffile() and conf_words[].
 *
 * Global: /threads = "64"
 * Per cache: /enable-cache/hosts = "yes"
 * Repeated directives remain separate, indexed nodes in file order.
 * Disabled directives remain #comment nodes; setting a key does not enable them.
 * Unknown directives/services and ignored trailing arguments are preserved.
 * Values are tokens, as in the daemon: quoting has no special meaning.
 * This is a syntax lens, not a validator for numeric ranges or boolean values.
 * Input uses LF-terminated lines; the daemon's 127-byte line limit is not enforced.
 *)
module Unscd =
  autoload xfm

let token = /[^ \t\r\n#]+/
let arguments = token . (/[ \t]+/ . token)*

let global_keys = /logfile|debug-level|threads|max-threads|server-user/
let ignored_keys = /stat-user|paranoia|reload-count|restart-interval/
let cache_keys = /enable-cache|positive-time-to-live|negative-time-to-live|suggested-size|check-files/
let ignored_cache_keys = /persistent|shared|auto-propagate/
let known_keys = global_keys | ignored_keys | cache_keys | ignored_cache_keys

(* The daemon reads only its expected tokens, ignoring any remaining arguments. *)
let extra = [ label "#extra" . Sep.space . store arguments ]?
let ending = Util.comment_or_eol

let global = [ Util.indent . key global_keys . Sep.space . store token
               . extra . ending ]
let ignored = [ Util.indent . key ignored_keys
                . (Sep.space . store token . extra)? . ending ]
let cache = [ Util.indent . key cache_keys . Sep.space
              . [ key token . Sep.space . store token ] . extra . ending ]
let ignored_cache = [ Util.indent . key ignored_cache_keys . Sep.space
                      . [ key token . (Sep.space . store token . extra)? ] . ending ]
let unknown = [ Util.indent . key (token - known_keys)
                . [ label "#arguments" . Sep.space . store arguments ]? . ending ]

let lns = (Util.comment | Util.empty | global | ignored | cache | ignored_cache | unknown)*
let filter = incl "/etc/nscd.conf"
let xfm = transform lns filter
