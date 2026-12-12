#!/bin/sh
set -eu

umask 077
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

kube() {
    kubectl -n athenz "$@"
}

kube rollout status deployment/athenz-cli --timeout=120s
kube rollout status deployment/athenz-zts-server --timeout=120s

if [ -z "$(kube get secret agentgateway-keycloak-user --ignore-not-found -o name)" ]; then
    openssl rand -hex 24 | tr -d '\n' > "$scratch/password"
    test -s "$scratch/password"
    kube create secret generic agentgateway-keycloak-user --from-file="password=$scratch/password"
fi

cat > "$scratch/openssl.ext" <<'EXT'
subjectAltName=DNS:agentgateway-showcase.athenz
extendedKeyUsage=serverAuth
EXT
openssl req -new -newkey rsa:2048 -nodes -subj /CN=agentgateway-showcase.athenz \
    -keyout "$scratch/tls.key" -out "$scratch/tls.csr" 2>/dev/null
openssl x509 -req -in "$scratch/tls.csr" -CA ../../certs/ca.cert.pem \
    -CAkey ../../keys/ca.private.pem -set_serial "0x$(openssl rand -hex 16)" \
    -days 7 -extfile "$scratch/openssl.ext" -out "$scratch/tls.crt"
kube create secret tls agentgateway-showcase-tls \
    --cert="$scratch/tls.crt" --key="$scratch/tls.key" --dry-run=client -o yaml > "$scratch/tls.yaml"
kube apply --server-side -f "$scratch/tls.yaml"

kube apply -k kustomize
kube rollout status deployment/agentgateway-keycloak --timeout=240s
kube patch deployment athenz-zts-server --type=strategic --patch-file zts-patch.yaml
kube rollout status deployment/athenz-zts-server --timeout=240s

# Snapshot the public JWKS after the ZTS rollout, which can change the key ID.
kube exec deployment/athenz-cli -- curl -fsS --max-time 15 \
    --cert /var/run/athenz/athenz_admin.cert.pem --key /var/run/athenz/athenz_admin.private.pem \
    'https://athenz-zts-server.athenz:4443/zts/v1/oauth2/keys?rfc=true' > "$scratch/keys.json"
jq -e '.keys | length > 0' "$scratch/keys.json" >/dev/null
kube create configmap agentgateway-showcase-jwks --from-file="keys.json=$scratch/keys.json" \
    --dry-run=client -o yaml > "$scratch/jwks.yaml"
kube apply --server-side -f "$scratch/jwks.yaml"
kube rollout restart deployment/agentgateway-showcase
kube rollout status deployment/agentgateway-showcase --timeout=240s
