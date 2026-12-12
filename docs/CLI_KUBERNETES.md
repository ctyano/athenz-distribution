# CLI Instruction for Kubernetes

## Testing with Kubernetes environment

### Prerequisite

- [kubectl](https://kubernetes.io/docs/reference/kubectl/)
- [jq](https://jqlang.github.io/jq/)
- [step](https://smallstep.com/docs/step-cli/)

### Athenz Domain Management

#### Listing existing domains

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zms-cli \
        -z https://athenz-zms-server.athenz:4443/zms/v1 \
        -key /var/run/athenz/athenz_admin.private.pem \
        -cert /var/run/athenz/athenz_admin.cert.pem \
        list-domain
```

#### Showing an existing domain

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zms-cli \
        -z https://athenz-zms-server.athenz:4443/zms/v1 \
        -key /var/run/athenz/athenz_admin.private.pem \
        -cert /var/run/athenz/athenz_admin.cert.pem \
        -d sys.auth \
        show-domain
```

#### Creating an Athenz Top-Level Domain (TLD)

Currently the zms-cli is not working in this usage, so you will need to add it with your own http client(e.g. curl).

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zms-cli \
        -z https://athenz-zms-server.athenz:4443/zms/v1 \
        -key /var/run/athenz/athenz_admin.private.pem \
        -cert /var/run/athenz/athenz_admin.cert.pem \
        add-domain \
        athenz
```

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    curl \
        -sv \
        -d"{\"name\":\"athenz\",\"adminUsers\":[\"user.athenz_admin\"]}" \
        -H"Content-Type: application/json" \
        --key /var/run/athenz/athenz_admin.private.pem \
        --cert /var/run/athenz/athenz_admin.cert.pem \
        "https://athenz-zms-server.athenz:4443/zms/v1/domain"
```

#### Creating an Athenz Sub Domain

Currently the zms-cli is not working in this usage, so you will need to add it with your own http client(e.g. curl).

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zms-cli \
        -z https://athenz-zms-server.athenz:4443/zms/v1 \
        -key /var/run/athenz/athenz_admin.private.pem \
        -cert /var/run/athenz/athenz_admin.cert.pem \
        add-domain \
        athenz.demo
```

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    curl \
        -sv \
        -d"{\"name\":\"demo\",\"parent\":\"athenz\",\"adminUsers\":[\"user.athenz_admin\"]}" \
        -H"Content-Type: application/json" \
        --key /var/run/athenz/athenz_admin.private.pem \
        --cert /var/run/athenz/athenz_admin.cert.pem \
        "https://athenz-zms-server.athenz:4443/zms/v1/subdomain/athenz"
```

#### Creating an Athenz Personal Domain (a.k.a home domain)

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zms-cli \
        -z https://athenz-zms-server.athenz:4443/zms/v1 \
        -key /var/run/athenz/athenz_admin.private.pem \
        -cert /var/run/athenz/athenz_admin.cert.pem \
        add-domain \
        home.athenz_admin
```

### Athenz Service Management

#### Creating an Athenz Service with a Solution Template

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zms-cli \
        -z https://athenz-zms-server.athenz:4443/zms/v1 \
        -key /var/run/athenz/athenz_admin.private.pem \
        -cert /var/run/athenz/athenz_admin.cert.pem \
        -d \
        athenz.demo \
        set-domain-template \
        identity_provisioning \
        instanceprovider="sys.auth.zts" \
        service="example-application"
```

#### Creating an Athenz Service

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zms-cli \
        -z https://athenz-zms-server.athenz:4443/zms/v1 \
        -key /var/run/athenz/athenz_admin.private.pem \
        -cert /var/run/athenz/athenz_admin.cert.pem \
        -d \
        athenz.demo \
        add-service \
        example-application
```

### Retriving identity certificate

#### Retriving with an Athenz service token

First, you will need to generate a Athenz service token.

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    /bin/sh -c " \
        zms-svctoken \
            -domain home.athenz_admin \
            -service showcase \
            -private-key /var/run/athenz/athenz_admin.private.pem \
            -key-version 0 \
        | tr -d '\n' \
        | tee /tmp/.ntoken \
    "
```

Next, you can get an Athenz service X.509 certificate by sending the service token.

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zts-svccert \
        -zts https://athenz-zts-server.athenz:4443/zts/v1 \
        -domain home.athenz_admin \
        -service showcase \
        -provider sys.auth.zts \
        -instance $(hostname) \
        -attestation-data /tmp/.ntoken \
        -dns-domain zts.athenz.cloud \
        -private-key /var/run/athenz/athenz_admin.private.pem \
        -key-version 0 \
        -cert-file /tmp/home.athenz_admin.showcase.cert.pem \
        -signer-cert-file /tmp/ca.cert.pem
```

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    cat /tmp/home.athenz_admin.showcase.cert.pem \
    | step certificate inspect --short --bundle
```

Alternatively, you can get an Athenz service X.509 certificate by sending an identity document that is issued by Athenz or other compatible identity providers.

#### Retriving with an Athenz identity document

First, you will need to retrieve a Athenz identity document jwt.

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zts-svccert \
        -get-instance-register-token \
        -zts https://athenz-zts-server.athenz:4443/zts/v1 \
        -domain home.athenz_admin \
        -service showcase \
        -provider sys.auth.zts \
        -instance $(hostname) \
        -attestation-data /tmp/.identitydocument.jwt \
        -dns-domain zts.athenz.cloud \
        -svc-key-file /var/run/athenz/athenz_admin.private.pem \
        -svc-cert-file /var/run/athenz/athenz_admin.cert.pem
```

Next, you can get an Athenz service X.509 certificate by sending the identity document.

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zts-svccert \
        -zts https://athenz-zts-server.athenz:4443/zts/v1 \
        -domain home.athenz_admin \
        -service showcase \
        -provider sys.auth.zts \
        -instance $(hostname) \
        -attestation-data /tmp/.identitydocument.jwt \
        -dns-domain zts.athenz.cloud \
        -private-key /var/run/athenz/athenz_admin.private.pem \
        -cert-file /tmp/home.athenz_admin.showcase.cert.pem \
        -signer-cert-file /tmp/ca.cert.pem
```

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    cat /tmp/home.athenz_admin.showcase.cert.pem \
    | step certificate inspect --short --bundle
```

### Retriving public keys

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    athenz-conf \
        -z https://athenz-zms-server.athenz:4443/zms/v1 \
        -t https://athenz-zts-server.athenz:4443/zts/v1 \
        -svc-key-file /var/run/athenz/athenz_admin.private.pem \
        -svc-cert-file /var/run/athenz/athenz_admin.cert.pem \
        -o /dev/stdout
```

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    curl \
        -s \
        -H"Content-type: application/json" \
        --key /var/run/athenz/athenz_admin.private.pem \
        --cert /var/run/athenz/athenz_admin.cert.pem \
        "https://athenz-zts-server.athenz:4443/zts/v1/oauth2/keys?rfc=true" \
    | tee keys/jwks.json
```

### Athenz Role Management

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zms-cli \
        -z https://athenz-zms-server.athenz:4443/zms/v1 \
        -key /var/run/athenz/athenz_admin.private.pem \
        -cert /var/run/athenz/athenz_admin.cert.pem \
        -d athenz.demo \
        add-group-role \
        clients
```

### Retriving RBAC token or Role cert

There are two types of RBAC tokens in Athenz.

The legacy Role Tokens, and the RFC 8705 standardized OAuth 2.0 based Access Tokens.

#### Retriving Role Token

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zts-roletoken \
        -zts https://athenz-zts-server.athenz:4443/zts/v1 \
        -svc-key-file /var/run/athenz/athenz_admin.private.pem \
        -svc-cert-file /var/run/athenz/athenz_admin.cert.pem \
        -domain sys.auth \
        -role admin \
    | rev | cut -d';' -f2- | rev \
    | tr ';' '\n'
```

#### Retriving Access Token

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zts-accesstoken \
        -zts https://athenz-zts-server.athenz:4443/zts/v1 \
        -svc-key-file /var/run/athenz/athenz_admin.private.pem \
        -svc-cert-file /var/run/athenz/athenz_admin.cert.pem \
        -domain sys.auth \
        -roles admin \
    | jq -r .access_token \
    | jq -Rr 'split(".") | .[0,1] | @base64d' \
    | jq -r .
```

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zts-accesstoken \
        -zts https://athenz-zts-server.athenz:4443/zts/v1 \
        -svc-key-file /var/run/athenz/athenz_admin.private.pem \
        -svc-cert-file /var/run/athenz/athenz_admin.cert.pem \
        -domain sys.auth \
        -roles admin \
    | jq -r .access_token \
    | step crypto jws verify --jwks=keys/jwks.json \
    && printf "\nValid Access Token\n" || printf "\nInvalid Access Token\n"
```

#### Delegating a user's role to a service with ID-JAG

In this example, `user.athenz_admin` gives `idjag-demo.delegate` an ID token addressed to that service.
The service uses its own X.509 certificate to obtain an ID-JAG for the user's `idjag-demo:role.clients`
role and redeem it for an access token. Only the ID token is handed over between the two identities.

Follow the Kubernetes setup in the [repository README](../README.md). From the repository root,
deploy a fresh showcase with `make deploy-kubernetes-athenz ATHENZ_IMAGE_TAG=v1.12.53`.
Open a shell in the CLI pod and run the remaining blocks in that same pod shell.

```sh
kubectl -n athenz exec -it deployment/athenz-cli -- sh
```

Create the demo domain and enroll its service with the showcase ZTS instance provider. Give the user
the `clients` role and give the service permission to exchange an ID token for that role.

```sh
ZMS=https://athenz-zms-server.athenz:4443/zms/v1
ZTS=https://athenz-zts-server.athenz:4443/zts/v1
USER_KEY=/var/run/athenz/athenz_admin.private.pem
USER_CERT=/var/run/athenz/athenz_admin.cert.pem
umask 077
DEMO_DIR=$(mktemp -d)
trap 'rm -rf "$DEMO_DIR"' EXIT

zms() {
    zms-cli -z "$ZMS" -key "$USER_KEY" -cert "$USER_CERT" "$@"
}

zms -addself=false add-domain idjag-demo user.athenz_admin
zms -d idjag-demo set-domain-template identity_provisioning instanceprovider=sys.auth.zts service=delegate
zms -d idjag-demo add-regular-role clients user.athenz_admin
zms -d idjag-demo add-regular-role exchangers idjag-demo.delegate
zms -d idjag-demo add-policy jag-exchange \
    grant zts.jag_exchange to exchangers on role.clients

wait_for_grant() {
    for attempt in $(seq 1 12); do
        if curl -fs --max-time 5 --cert "$USER_CERT" --key "$USER_KEY" \
            "$ZTS/access/$1/$2?principal=idjag-demo.delegate" \
            | jq -e '.granted == true' >/dev/null; then
            return 0
        fi
        sleep 5
    done
    echo "ZTS did not pick up the grant for $1 on $2" >&2
    exit 1
}

wait_for_grant zts.jag_exchange idjag-demo:role.clients

zts-svccert -use-instance-register-token -zts "$ZTS" \
    -svc-key-file "$USER_KEY" -svc-cert-file "$USER_CERT" \
    -domain idjag-demo -service delegate -provider sys.auth.zts -instance idjag-demo \
    -dns-domain zts.athenz.cloud -private-key "$DEMO_DIR/delegate.key.pem" \
    -cert-file "$DEMO_DIR/delegate.cert.pem"

as_user() {
    tool=$1
    shift
    "$tool" -zts "$ZTS" -svc-key-file "$USER_KEY" -svc-cert-file "$USER_CERT" "$@"
}

as_delegate() {
    zts-accesstoken -zts "$ZTS" \
        -svc-key-file "$DEMO_DIR/delegate.key.pem" \
        -svc-cert-file "$DEMO_DIR/delegate.cert.pem" "$@"
}
```

As the user, obtain a short-lived ID token with the delegate service as its audience. The file
represents the handoff of the ID token from the user to the service in this demo.

```sh
as_user zts-idtoken -client-id idjag-demo.delegate -scope openid \
    -nonce "$(openssl rand -hex 16)" -expire-time 5 > "$DEMO_DIR/user.id.jwt"
```

As the service, request an ID-JAG for `clients` and redeem it using the same service certificate.
The ID-JAG audience is the ZTS OpenID issuer and ZTS binds its `client_id` to the service.
The CLI's `-token-only` flag writes the issued JWT to the file for the next command.

```sh
as_delegate -grant-type token-exchange -requested-token-type id-jag \
    -subject-token-type id_token -subject-token "$DEMO_DIR/user.id.jwt" \
    -domain idjag-demo -roles clients -audience "$ZTS" -expire-time 5 \
    -token-only > "$DEMO_DIR/user.idjag.jwt"

as_delegate -grant-type jwt-bearer -assertion "$DEMO_DIR/user.idjag.jwt" \
    -domain idjag-demo -roles clients -token-only > "$DEMO_DIR/jag.access.jwt"
```

Verify the resulting access token signature and claims. The subject is the user, the client is
the service, and the scope contains the user's `clients` role.

```sh
curl -fsS --cert "$USER_CERT" --key "$USER_KEY" \
    "$ZTS/oauth2/keys?rfc=true" > "$DEMO_DIR/jwks.json"
step crypto jws verify --jwks "$DEMO_DIR/jwks.json" < "$DEMO_DIR/jag.access.jwt" \
    | jq -e '.sub == "user.athenz_admin"
             and .client_id == "idjag-demo.delegate"
             and .aud == "idjag-demo"
             and .scp == ["clients"]'
```

#### Exchanging access tokens with RFC 8693

The following examples reuse the same domain, user, service, and pod shell. They keep the access
token audience and role within the demo domain. Configure the source and target exchange policies
and wait for ZTS to pick them up before requesting the exchanges.

```sh
zms -d idjag-demo add-policy token-target-exchange \
    grant zts.token_target_exchange to exchangers on idjag-demo:idjag-demo:role.clients
zms -d idjag-demo add-policy token-source-exchange \
    grant zts.token_source_exchange to exchangers on idjag-demo:idjag-demo

wait_for_grant zts.token_source_exchange idjag-demo:idjag-demo
```

Issue an access token as the user, with `-actor` authorizing the service as `may_act.sub`.
Issue a separate access token as the service for use as the actor token.

```sh
as_user zts-accesstoken -domain idjag-demo -roles clients -actor idjag-demo.delegate \
    -expire-time 5 -token-only > "$DEMO_DIR/user.access.jwt"
as_delegate -domain idjag-demo -roles exchangers \
    -expire-time 5 -token-only > "$DEMO_DIR/actor.access.jwt"
```

For impersonation, submit the subject token with the service's X.509 credentials. ZTS checks
both the source and target exchange policies.

```sh
as_delegate -grant-type token-exchange -requested-token-type access_token \
    -subject-token-type access_token -subject-token "$DEMO_DIR/user.access.jwt" \
    -domain idjag-demo -roles clients -audience idjag-demo \
    -token-only > "$DEMO_DIR/impersonated.access.jwt"
```

For delegation, supply the service's actor token as well. ZTS checks that the actor token subject
matches both the caller's X.509 identity and the subject token's `may_act.sub` claim.

```sh
as_delegate -grant-type token-exchange -requested-token-type access_token \
    -subject-token-type access_token -subject-token "$DEMO_DIR/user.access.jwt" \
    -actor-token-type access_token -actor-token "$DEMO_DIR/actor.access.jwt" \
    -domain idjag-demo -roles clients -audience idjag-demo \
    -token-only > "$DEMO_DIR/delegated.access.jwt"

step crypto jws verify --jwks "$DEMO_DIR/jwks.json" < "$DEMO_DIR/delegated.access.jwt" \
    | jq -e '.sub == "user.athenz_admin" and .act.sub == "idjag-demo.delegate"'
```

Direct ID-token-to-access-token exchange requires an ID token with an Athenz source domain as its
audience and an OAuth `scope` claim that covers the requested roles. The ZTS ID token in this example
has a service audience, so use the ID-JAG flow above to exchange it.

#### Retriving Role Cert

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zts-rolecert \
        -zts https://athenz-zts-server.athenz:4443/zts/v1 \
        -svc-key-file /var/run/athenz/athenz_admin.private.pem \
        -svc-cert-file /var/run/athenz/athenz_admin.cert.pem \
        -role-domain athenz.demo \
        -role-name clients \
        -dns-domain zts.athenz.cloud \
        -role-key-file /var/run/athenz/athenz_admin.private.pem \
        -role-cert-file /tmp/athenz.demo:role.clients.cert.pem
```

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    cat /tmp/athenz.demo:role.clients.cert.pem \
    | step certificate inspect --short --bundle
```

### Athenz Policy Management

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zms-cli \
        -z https://athenz-zms-server.athenz:4443/zms/v1 \
        -key /var/run/athenz/athenz_admin.private.pem \
        -cert /var/run/athenz/athenz_admin.cert.pem \
        -d athenz.demo \
        add-policy \
        clients \
        grant get to clients on /authz*
```

### Retriving and Verifying Json Web Document(JWD) Policies

https://datatracker.ietf.org/doc/html/draft-smith-oauth-json-web-document-00

```
DOMAIN=athenz.demo \
kubectl -n athenz exec deployment/athenz-cli -it -- \
    curl \
        -H "Content-type: application/json" \
        -sXPOST \
        -d"{\"policyVersions\":{\"\":\"\"}}" \
        --key /var/run/athenz/athenz_admin.private.pem \
        --cert /var/run/athenz/athenz_admin.cert.pem \
        "https://athenz-zts-server.athenz:4443/zts/v1/domain/${DOMAIN:-sys.auth}/policy/signed" \
    | jq -r '[.protected,.payload,.signature] | join(".")' \
    | step crypto jws verify --jwks=keys/jwks.json \
    && printf "\nValid Policy\n" || printf "\nInvalid Policy\n"
```

### Retrieving User Certificate

You can retrieve a user certificate for mutual TLS authentication with `zts-usercert` using the pre-installed CLI in the `athenz-cli` deployment.
This requires an OIDC provider like `dex` or `keycloak` to be set up.

#### With Dex

Run the `zts-usercert` command inside the `athenz-cli` container.

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zts-usercert \
    -zts-url https://athenz-zts-server.athenz:4443 \
    -oidc-issuer http://oauth2.athenz:5556/dex \
    -oidc-client-id athenz-user-cert \
    -oidc-client-secret athenz-user-cert \
    -ca-cert /var/run/athenz/athenz_admin.cert.pem \
    -cert-file /tmp/user.cert.pem \
    -key-file /tmp/user.key.pem \
    -ca-cert-file /tmp/ca.cert.pem
```

#### With Keycloak

Run the `zts-usercert` command inside the `athenz-cli` container.

```
kubectl -n athenz exec deployment/athenz-cli -it -- \
    zts-usercert \
    -zts-url https://athenz-zts-server.athenz:4443 \
    -oidc-issuer http://keycloakx-http.keycloak:80/realms/athenz \
    -oidc-client-id athenz-user-cert \
    -oidc-client-secret athenz-user-cert \
    -ca-cert /var/run/athenz/athenz_admin.cert.pem \
    -cert-file /tmp/user.cert.pem \
    -key-file /tmp/user.key.pem \
    -ca-cert-file /tmp/ca.cert.pem
```


