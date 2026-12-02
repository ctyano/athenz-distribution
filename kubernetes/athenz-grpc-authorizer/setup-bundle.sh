#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

# Fail before changing the cluster when the deployed ZMS image or schema does
# not yet include issue #3600, or bundle support is still disabled.
if ! kubectl -n athenz exec deployment/athenz-cli -c athenz-cli -- \
  curl -fsS --cacert /etc/ssl/certs/ca-certificates.crt \
  --cert /var/run/athenz/athenz_admin.cert.pem \
  --key /var/run/athenz/athenz_admin.private.pem \
  https://athenz-zms-server.athenz:4443/zms/v1/domain/athenz/bundle | jq -e '.names' >/dev/null; then
  echo "ZMS bundle API is unavailable: deploy the issue #3600 schema and images, then enable bundle support." >&2
  exit 1
fi

kubectl create namespace provider --dry-run=client -o yaml | kubectl apply -f -

# The standalone example runs in provider. Copy only the keys it needs from
# the Athenz installation; do not keep a second copy in the repository.
kubectl -n athenz get secret athenz-admin-keys athenz-cacert athenz-zts-keys -o json |
  jq '{apiVersion:"v1",kind:"List",items:[
    {apiVersion:"v1",kind:"Secret",metadata:{name:"admin-tls",namespace:"provider"},type:"Opaque",data:{
      "tls.crt":(.items[]|select(.metadata.name=="athenz-admin-keys")|.data["athenz_admin.cert.pem"]),
      "tls.key":(.items[]|select(.metadata.name=="athenz-admin-keys")|.data["athenz_admin.private.pem"]),
      "ca.crt":(.items[]|select(.metadata.name=="athenz-cacert")|.data["ca.cert.pem"])}},
    {apiVersion:"v1",kind:"Secret",metadata:{name:"zts-bundle-key",namespace:"provider"},type:"Opaque",data:{
      "zts.public.pem":(.items[]|select(.metadata.name=="athenz-zts-keys")|.data["zts.public.pem"])}}
  ]}' | kubectl apply -f -

zms() {
  kubectl -n athenz exec deployment/athenz-cli -c athenz-cli -- \
    zms-cli -z https://athenz-zms-server.athenz:4443/zms/v1 \
    -key /var/run/athenz/athenz_admin.private.pem \
    -cert /var/run/athenz/athenz_admin.cert.pem \
    -c /etc/ssl/certs/ca-certificates.crt "$@"
}

ensure_member() {
  local domain=$1 role=$2 member=$3
  if ! zms -o json -d "$domain" show-role "$role" |
    jq -e --arg member "$member" '(.roleMembers // []) | any(.memberName == $member and .active == true)' >/dev/null; then
    zms -d "$domain" add-member "$role" "$member"
  fi
}

# Signed JWS domain sync filters bundles unless sys.auth.zts may read them.
zms -d sys.auth show-role zts-bundle-sync >/dev/null 2>&1 || zms -d sys.auth add-group-role zts-bundle-sync
ensure_member sys.auth zts-bundle-sync sys.auth.zts
zms -d sys.auth show-policy zts-bundle-sync >/dev/null 2>&1 || \
  zms -d sys.auth add-policy zts-bundle-sync grant zms.getbundle to zts-bundle-sync on attribute.bundle

# The OPA client presents the demo administrator certificate. Grant that
# identity access to the archive at ZTS.
zms -d athenz show-role bundle-consumers >/dev/null 2>&1 || zms -d athenz add-group-role bundle-consumers
ensure_member athenz bundle-consumers user.athenz_admin
zms -d athenz show-policy bundle-consumers >/dev/null 2>&1 || \
  zms -d athenz add-policy bundle-consumers grant zts.getbundle to bundle-consumers on bundle.authorizer

kubectl -n athenz exec -i deployment/athenz-cli -c athenz-cli -- \
  sh -c 'cat > /tmp/authorizer-bundle.rego' < policy/bundle/authz.rego
kubectl -n athenz exec deployment/athenz-cli -c athenz-cli -- sh -ec '
  jq -Rs '\''{name:"athenz:bundle.authorizer",engine:"rego",files:[{path:"athenz/authorizer/authz.rego",content:.}]}'\'' \
    /tmp/authorizer-bundle.rego |
  curl -fsS -X PUT -H "Content-Type: application/json" \
    --cacert /etc/ssl/certs/ca-certificates.crt \
    --cert /var/run/athenz/athenz_admin.cert.pem \
    --key /var/run/athenz/athenz_admin.private.pem \
    --data-binary @- \
    https://athenz-zms-server.athenz:4443/zms/v1/domain/athenz/bundle/authorizer
'

kubectl apply -k .
kubectl -n provider rollout status deployment/authorizer-deployment --timeout=180s
./test-bundle.sh
