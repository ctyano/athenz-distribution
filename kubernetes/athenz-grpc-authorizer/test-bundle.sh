#!/usr/bin/env bash
set -euo pipefail

endpoint=http://authorizer.provider.svc.cluster.local:8080
in_cluster_curl() {
  kubectl -n athenz exec deployment/athenz-cli -c athenz-cli -- curl -sS "$@"
}

# /health?bundles becomes healthy only after OPA has activated the ZTS bundle.
for attempt in {1..90}; do
  if in_cluster_curl -f "$endpoint/health?bundles" >/dev/null 2>&1; then
    break
  fi
  if (( attempt == 90 )); then
    echo "OPA did not activate the ZTS policy bundle" >&2
    exit 1
  fi
  sleep 2
done

denied=$(in_cluster_curl -o /dev/null -w '%{http_code}' "$endpoint/server")
[[ "$denied" == 403 ]] || { echo "Expected 403 without a token, got $denied" >&2; exit 1; }

token=$(kubectl -n athenz exec deployment/client-deployment -c sia -- \
  cat '/var/run/athenz/athenz:role.envoyclients.accesstoken')
allowed=$(in_cluster_curl -o /dev/null -w '%{http_code}' \
  -H "Authorization: Bearer $token" "$endpoint/server")
[[ "$allowed" == 200 ]] || { echo "Expected 200 for envoyclients, got $allowed" >&2; exit 1; }

echo "ZTS bundle activated; Envoy denied anonymous access and allowed envoyclients."
