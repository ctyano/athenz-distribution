SHELL := /bin/bash

CLI_EXEC := kubectl -n athenz exec deployment/athenz-cli -c athenz-cli
ZMS_URL := https://athenz-zms-server.athenz:4443/zms/v1
ADMIN_CERT := /var/run/athenz/athenz_admin.cert.pem
ADMIN_KEY := /var/run/athenz/athenz_admin.private.pem
CA_CERT := /etc/ssl/certs/ca-certificates.crt
ZMS_CLI := $(CLI_EXEC) -- zms-cli -z $(ZMS_URL) -cert $(ADMIN_CERT) -key $(ADMIN_KEY) -c $(CA_CERT)
ZMS_CURL := curl -fsS --cert $(ADMIN_CERT) --key $(ADMIN_KEY) --cacert $(CA_CERT)
ENVOY_URL := http://authorizer.provider.svc.cluster.local:8080

define BUNDLE_SECRET_FILTER
(.items | map({key: .metadata.name, value: .data}) | from_entries) as $$secrets |
{"tls.crt": $$secrets["athenz-admin-keys"]["athenz_admin.cert.pem"],
 "tls.key": $$secrets["athenz-admin-keys"]["athenz_admin.private.pem"],
 "ca.crt": $$secrets["athenz-cacert"]["ca.cert.pem"],
 "zts.public.pem": $$secrets["athenz-zts-keys"]["zts.public.pem"]} |
if any(.[]; . == null or . == "") then error("Missing showcase credential or ZTS public key")
else {apiVersion: "v1", kind: "Secret", type: "Opaque",
      metadata: {name: "admin-tls", namespace: "provider"}, data: .}
end
endef
export BUNDLE_SECRET_FILTER

define DEMO_REQUEST_FILTER
select(.http.method == "GET" and .http.originalUrl == "/server")
| .request.headers as $$headers
| select($$headers["x-athenz-proxy"] == "ingress envoy with ZTS bundle authorization")
| select($$headers.authorization == null and $$headers["athenz-role-auth"] == null)
| {method: .http.method, path: .http.originalUrl, headers: {"x-athenz-proxy": $$headers["x-athenz-proxy"]}}
endef
export DEMO_REQUEST_FILTER

.PHONY: deploy register-bundle test demo

deploy: register-bundle
	@set -euo pipefail; \
	kubectl create namespace provider --dry-run=client -o yaml | kubectl apply -f -; \
	kubectl -n athenz get secret athenz-admin-keys athenz-cacert athenz-zts-keys -o json | \
	  jq -e "$$BUNDLE_SECRET_FILTER" | \
	  kubectl apply --server-side -f -
	kubectl apply -k .

register-bundle:
	@set -euo pipefail; \
	if ! $(CLI_EXEC) -- $(ZMS_CURL) "$(ZMS_URL)/domain/athenz/bundle" | \
	  jq -e '.names | type == "array"' >/dev/null; then \
	  echo "ZMS bundle API is unavailable. Use Athenz v1.12.52 or newer and enable bundle support." >&2; \
	  exit 1; \
	fi; \
	ensure_grant() { \
	  local domain=$$1 role=$$2 member=$$3 action=$$4 resource=$$5; \
	  $(ZMS_CLI) -d "$$domain" show-role "$$role" >/dev/null 2>&1 || \
	    $(ZMS_CLI) -d "$$domain" add-group-role "$$role"; \
	  if ! $(ZMS_CLI) -o json -d "$$domain" show-role "$$role" | \
	    jq -e --arg member "$$member" 'any(.roleMembers[]?; .memberName == $$member and .active == true)' >/dev/null; then \
	    $(ZMS_CLI) -d "$$domain" add-member "$$role" "$$member"; \
	  fi; \
	  $(ZMS_CLI) -d "$$domain" show-policy "$$role" >/dev/null 2>&1 || \
	    $(ZMS_CLI) -d "$$domain" add-policy "$$role" grant "$$action" to "$$role" on "$$resource"; \
	}; \
	ensure_grant sys.auth zts-bundle-sync sys.auth.zts zms.getbundle attribute.bundle; \
	ensure_grant athenz bundle-consumers user.athenz_admin zts.getbundle bundle.authorizer; \
	jq -n --rawfile policy policy/bundle/authz.rego \
	  '{name: "athenz:bundle.authorizer", engine: "rego", files: [{path: "athenz/authorizer/authz.rego", content: $$policy}]}' | \
	  $(CLI_EXEC) -i -- $(ZMS_CURL) -X PUT -H "Content-Type: application/json" --data-binary @- \
	    "$(ZMS_URL)/domain/athenz/bundle/authorizer"

test:
	kubectl -n provider rollout status deployment/authorizer-deployment --timeout=240s
	@set -euo pipefail; \
	$(CLI_EXEC) -- curl -fsS --max-time 10 --retry 10 --retry-connrefused --retry-delay 1 \
	  "$(ENVOY_URL)/health?bundles&plugins" >/dev/null; \
	check_status() { \
	  local expected=$$1 status; shift; \
	  status=$$($(CLI_EXEC) -i -- curl -sS --max-time 10 -o /dev/null -w '%{http_code}' "$$@" "$(ENVOY_URL)/server") || return 1; \
	  if [ "$$status" != "$$expected" ]; then \
	    echo "Expected HTTP $$expected from Envoy, got $$status" >&2; \
	    return 1; \
	  fi; \
	}; \
	check_role() { \
	  local role=$$1 expected=$$2 attempt token; \
	  for attempt in {1..30}; do \
	    if token=$$(kubectl -n athenz exec deployment/client-deployment -c sia -- \
	      cat "/var/run/athenz/athenz:role.$$role.accesstoken" 2>/dev/null) && [ -n "$$token" ]; then \
	      printf 'Authorization: Bearer %s\n' "$$token" | check_status "$$expected" -H @-; \
	      return; \
	    fi; \
	    sleep 2; \
	  done; \
	  echo "Client access token for $$role was not provisioned" >&2; \
	  return 1; \
	}; \
	check_status 403; \
	check_role authorization-proxy-clients 403; \
	check_role envoyclients 200; \
	echo "Envoy used the ZTS bundle to authorize envoyclients and deny the other requests."

demo:
	kubectl -n provider rollout status deployment/authorizer-deployment --timeout=240s
	set -o pipefail; \
	kubectl -n athenz exec deployment/client-deployment -c athenz-cli -- \
	  curl -fsS --max-time 15 --retry 5 --retry-connrefused --retry-delay 2 \
	    --dump-header /dev/stderr http://127.0.0.1:8080/client2grpcauthorizer | \
	jq -e "$$DEMO_REQUEST_FILTER"
