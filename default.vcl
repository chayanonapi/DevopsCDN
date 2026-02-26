vcl 4.0;

import std;

backend default {
    .host = "nginx-origin";
    .port = "80";
}

sub vcl_recv {
    std.log("URL received: " + req.url);
    return (pass);
}

sub vcl_backend_response {
    set beresp.ttl = 1m;
}
