package athenz.authorizer.authz

import rego.v1

default allow := false

# Envoy calls this decision for GET /server. ZTS supplies the JWKS in the
# bundle, so token verification does not need a network request per decision.
allow if {
    input.attributes.request.http.method == "GET"
    input.attributes.request.http.path == "/server"
    authorization := input.attributes.request.http.headers.authorization
    parts := split(authorization, " ")
    count(parts) == 2
    lower(parts[0]) == "bearer"
    token := parts[1]
    jwks := json.marshal(data.athenz.authorizer.athenz.zts.keys)
    verified := io.jwt.decode_verify(token, {"cert": jwks, "aud": "athenz"})
    verified[0]
    claims := verified[2]
    claims.scp[_] == "envoyclients"
}
