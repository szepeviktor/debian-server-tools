module Test_RedisOptional =

let conf = "# Keep optional IPv6 loopback\nbind 127.0.0.1 -::1\nmaxmemory 0\nmaxmemory-policy noeviction\n"

test RedisOptional.lns get conf =
  { "#comment" = "Keep optional IPv6 loopback" }
  { "bind" { "ip" = "127.0.0.1" } { "ip" = "-::1" } }
  { "maxmemory" = "0" }
  { "maxmemory-policy" = "noeviction" }

test RedisOptional.lns put conf after
  set "/maxmemory" "512mb";
  set "/maxmemory-policy" "allkeys-lru"
= "# Keep optional IPv6 loopback\nbind 127.0.0.1 -::1\nmaxmemory 512mb\nmaxmemory-policy allkeys-lru\n"

test RedisOptional.lns put conf after set "/maxmemory" "0" = conf

test RedisOptional.lns get "bind * -::* -127.0.0.1 \"-::1\"\n" =
  { "bind" { "ip" = "*" } { "ip" = "-::*" }
           { "ip" = "-127.0.0.1" } { "ip" = "-::1" } }

test RedisOptional.lns put "bind 127.0.0.1 -::1\n# maxmemory 0\n" after
  set "/maxmemory" "512mb";
  set "/maxmemory-policy" "allkeys-lru";
  set "/maxmemory" "512mb"
= "bind 127.0.0.1 -::1\n# maxmemory 0\nmaxmemory 512mb\nmaxmemory-policy allkeys-lru\n"
