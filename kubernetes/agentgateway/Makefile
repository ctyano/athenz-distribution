SHELL := /bin/bash
.DEFAULT_GOAL := deploy

ifeq ($(DOCKERIO_REGISTRY),)
DOCKERIO_REGISTRY=docker.io
endif
ifeq ($(GHCR_REGISTRY),)
GHCR_REGISTRY=ghcr.io
endif
ifeq ($(AGENTGATEWAY_REGISTRY),)
AGENTGATEWAY_REGISTRY=$(GHCR_REGISTRY)/agentgateway
endif

CLI_EXEC := kubectl -n athenz exec deployment/athenz-cli -c athenz-cli
ZMS_URL := https://athenz-zms-server.athenz:4443/zms/v1
ZTS_URL := https://athenz-zts-server.athenz:4443/zts/v1
KEYCLOAK_ISSUER := http://keycloakx-http.keycloak/realms/mcpdemo
ADMIN_CERT := /var/run/athenz/athenz_admin.cert.pem
ADMIN_KEY := /var/run/athenz/athenz_admin.private.pem
CA_CERT := /etc/ssl/certs/ca-certificates.crt
ZMS_ARGS := -z $(ZMS_URL) -cert $(ADMIN_CERT) -key $(ADMIN_KEY) -c $(CA_CERT) -d mcpdemo
DEMO_PASSWORD := kubectl -n athenz get secret agentgateway-mcp-user -o go-template='{{.data.password | base64decode}}{{"\n"}}'
export MCP_USER ?= writer

.PHONY: setup-keycloak deploy register test opencode mcp-stdio check-mcp-user

setup-keycloak:
	kubectl -n athenz rollout status deployment/athenz-cli --timeout=120s
	@set -eu; \
	keycloak=$$(kubectl -n keycloak get statefulset keycloakx --ignore-not-found -o name); \
	if [ -z "$$keycloak" ]; then \
	  $(MAKE) -C ../keycloak deploy-keycloak; \
	fi
	kubectl -n keycloak rollout status statefulset/keycloakx --timeout=240s
	# Add only the demo realm. Leave the shared Keycloak Pod and the athenz realm intact.
	@set -euo pipefail; \
	status=$$($(CLI_EXEC) -- curl -sS --retry 5 --retry-all-errors --retry-delay 2 --max-time 15 -o /dev/null -w '%{http_code}' \
	  $(KEYCLOAK_ISSUER)/.well-known/openid-configuration); \
	case "$$status" in \
	  200) kubectl -n athenz get secret agentgateway-mcp-user -o name ;; \
	  404) \
	    umask 077; \
	    password=$$(mktemp); \
	    trap 'rm -f "$$password"' EXIT; \
	    openssl rand -hex 24 | tr -d '\n' > "$$password"; \
	    test -s "$$password"; \
	    kubectl -n athenz create secret generic agentgateway-mcp-user --from-file="password=$$password" --dry-run=client -o yaml | \
	      kubectl -n athenz apply --server-side -f -; \
	    jq --rawfile password "$$password" '.users[].credentials = [{type:"password", value:$$password}]' mcpdemo-realm.json | \
	      kubectl -n keycloak exec -i statefulset/keycloakx -c keycloak -- sh -ec '\
	        export KC_CLI_PASSWORD="$$KC_BOOTSTRAP_ADMIN_PASSWORD"; \
	        exec /opt/keycloak/bin/kcadm.sh create realms --no-config --server http://127.0.0.1:8080 \
	          --realm master --user "$$KC_BOOTSTRAP_ADMIN_USERNAME" -f -' ;; \
	  *) printf 'Keycloak realm lookup failed with HTTP %s\n' "$$status" >&2; exit 1 ;; \
	esac

deploy: setup-keycloak
	kubectl -n athenz rollout status deployment/athenz-zts-server --timeout=120s
	@set -euo pipefail; \
	umask 077; \
	scratch=$$(mktemp -d); \
	trap 'rm -f "$$scratch"/*; rmdir "$$scratch"' EXIT; \
	openssl rand -hex 32 > "$$scratch/session-key"; \
	kubectl -n athenz create secret generic agentgateway-session --from-file="key=$$scratch/session-key" --dry-run=client -o yaml | \
	  kubectl -n athenz apply --server-side -f -; \
	printf '%s\n' 'subjectAltName=DNS:agentgateway-showcase.athenz' 'extendedKeyUsage=serverAuth' > "$$scratch/openssl.ext"; \
	openssl req -new -newkey rsa:2048 -nodes -subj /CN=agentgateway-showcase.athenz \
	  -keyout "$$scratch/tls.key" -out "$$scratch/tls.csr" 2>/dev/null; \
	openssl x509 -req -in "$$scratch/tls.csr" -CA ../../certs/ca.cert.pem \
	  -CAkey ../../keys/ca.private.pem -set_serial "0x$$(openssl rand -hex 16)" \
	  -days 7 -extfile "$$scratch/openssl.ext" -out "$$scratch/tls.crt"; \
	kubectl -n athenz create secret tls agentgateway-showcase-tls \
	  --cert="$$scratch/tls.crt" --key="$$scratch/tls.key" --dry-run=client -o yaml | \
	  kubectl -n athenz apply --server-side -f -
	# Apply registry overrides without changing the checked-in Kustomization.
	@set -eu; \
	config=$$(mktemp -d); \
	trap 'rm -f "$$config"/*; rmdir "$$config"' EXIT; \
	cp kustomize/* "$$config/"; \
	cd "$$config"; \
	kustomize edit set image \
	  ghcr.io/agentgateway/agentgateway=$(AGENTGATEWAY_REGISTRY)/agentgateway \
	  docker.io/mcp/playwright=$(DOCKERIO_REGISTRY)/mcp/playwright \
	  docker.io/openpolicyagent/opa=$(DOCKERIO_REGISTRY)/openpolicyagent/opa; \
	kubectl -n athenz apply -k .
	kubectl -n athenz patch deployment athenz-zts-server --type=strategic --patch-file zts-patch.yaml
	kubectl -n athenz rollout status deployment/athenz-zts-server --timeout=240s
	# The ZTS rollout can change the signing key ID. Fetch the public JWKS afterwards.
	@set -euo pipefail; \
	jwks=$$(mktemp); \
	trap 'rm -f "$$jwks"' EXIT; \
	$(CLI_EXEC) -- curl -fsS --max-time 15 --cert $(ADMIN_CERT) --key $(ADMIN_KEY) \
	  '$(ZTS_URL)/oauth2/keys?rfc=true' > "$$jwks"; \
	jq -e '.keys | length > 0' "$$jwks" >/dev/null; \
	kubectl -n athenz create configmap agentgateway-showcase-jwks --from-file="keys.json=$$jwks" --dry-run=client -o yaml | \
	  kubectl -n athenz apply --server-side -f -
	kubectl -n athenz rollout restart deployment/agentgateway-showcase
	kubectl -n athenz rollout status deployment/agentgateway-showcase --timeout=240s

register:
	@set -euo pipefail; \
	status=$$($(CLI_EXEC) -- curl -sS --max-time 15 -o /dev/null -w '%{http_code}' \
	  --cert $(ADMIN_CERT) --key $(ADMIN_KEY) $(ZMS_URL)/domain/mcpdemo); \
	case "$$status" in \
	  200) ;; \
	  404) $(CLI_EXEC) -- curl -fsS --max-time 15 --cert $(ADMIN_CERT) --key $(ADMIN_KEY) \
	    -H 'Content-Type: application/json' \
	    -d '{"name":"mcpdemo","adminUsers":["user.athenz_admin"]}' $(ZMS_URL)/domain >/dev/null ;; \
	  *) printf 'ZMS lookup failed with HTTP %s\n' "$$status" >&2; exit 1 ;; \
	esac
	$(CLI_EXEC) -- zms-cli $(ZMS_ARGS) set-external-member-validator com.yahoo.athenz.auth.impl.EmailClaimExternalMemberValidator
	$(CLI_EXEC) -- zms-cli $(ZMS_ARGS) set-domain-template identity_provisioning instanceprovider=sys.auth.zts service=agent
	$(CLI_EXEC) -- zms-cli $(ZMS_ARGS) set-service-client-id agent mcpdemo-agent
	# The test and the OpenCode demo share these roles and policies.
	# ZMS refreshes the external member validators once a minute.
	@set -euo pipefail; \
	for attempt in {1..25}; do \
	  if result=$$($(CLI_EXEC) -- zms-cli $(ZMS_ARGS) -overwrite add-regular-role mcp-read \
	    mcpdemo:ext.reader@athenz.io mcpdemo:ext.writer@athenz.io 2>&1); then \
	    break; \
	  fi; \
	  if [[ "$$attempt" = 25 || "$$result" != *"External member validator for domain mcpdemo is not available"* ]]; then \
	    printf '%s\n' "$$result" >&2; \
	    exit 1; \
	  fi; \
	  sleep 3; \
	done
	$(CLI_EXEC) -- zms-cli $(ZMS_ARGS) -overwrite add-regular-role mcp-write mcpdemo:ext.writer@athenz.io
	$(CLI_EXEC) -- zms-cli $(ZMS_ARGS) -overwrite add-regular-role jag-exchangers mcpdemo.agent
	$(CLI_EXEC) -- zms-cli $(ZMS_ARGS) -overwrite add-policy issue-read-jag grant zts.jag_exchange to jag-exchangers on role.mcp-read
	$(CLI_EXEC) -- zms-cli $(ZMS_ARGS) -overwrite add-policy issue-write-jag grant zts.jag_exchange to jag-exchangers on role.mcp-write

# Keep credentials in the CLI Pod and reserve stdout for MCP when using stdio.
define AGENTGATEWAY_CLIENT
set -euo pipefail
IFS= read -r demo_password
test -n "$$demo_password"
umask 077
scratch=$$(mktemp -d /dev/shm/mcpdemo.XXXXXX)
trap 'rm -f "$$scratch"/*; rmdir "$$scratch"' EXIT

zts=$(ZTS_URL)
keycloak=$(KEYCLOAK_ISSUER)
mcp=https://agentgateway-showcase.athenz:8443/mcp
agent_cert=$$scratch/agent.cert.pem
agent_key=$$scratch/agent.key.pem
key_id=$$(openssl rand -hex 8)
openssl genrsa -out "$$agent_key" 2048
openssl pkey -in "$$agent_key" -pubout -out "$$scratch/agent.pub.pem"
zms-cli $(ZMS_ARGS) add-public-key agent "$$key_id" "$$scratch/agent.pub.pem" >/dev/null
trap '
    if [ -s "$$scratch/session" ]; then mcp_close || :; fi
    zms-cli $(ZMS_ARGS) delete-public-key agent "$$key_id" >/dev/null 2>&1 || :
    rm -f "$$scratch"/*
    rmdir "$$scratch"
' EXIT

# Domain and policy updates propagate to ZTS asynchronously.
attempt=1
while ! zts-svccert -zts "$$zts" -cacert $(CA_CERT) -domain mcpdemo -service agent \
    -provider sys.auth.zts -instance mcpdemo.agent -dns-domain zts.athenz.cloud \
    -spiffe-svid -private-key "$$agent_key" -key-version "$$key_id" \
    -cert-file "$$agent_cert" -signer-cert-file "$$scratch/signer.pem" > "$$scratch/register.log" 2>&1
do
    if [ "$$attempt" -ge 20 ]; then
        echo 'ZTS did not issue the agent certificate after the ZMS updates' >&2
        exit 1
    fi
    attempt=$$((attempt + 1))
    sleep 3
done

for user in "$$@"; do
    echo "Requesting the Keycloak ID token for $$user" >&2
    # curl --data-urlencode reads the entire file, including any trailing newline.
    printf '%s' "$$demo_password" | curl -fsS --max-time 15 -d grant_type=password -d client_id=mcpdemo-agent \
        -d "username=$$user" --data-urlencode 'password@-' \
        --data-urlencode 'scope=openid email' "$$keycloak/protocol/openid-connect/token" \
        | jq -ej '.id_token' > "$$scratch/id-token"

    echo "Requesting the ID-JAG for $$user" >&2
    curl -fsS --max-time 15 --cert "$$agent_cert" --key "$$agent_key" "$$zts/oauth2/token" \
        -d grant_type=urn:ietf:params:oauth:grant-type:token-exchange \
        -d requested_token_type=urn:ietf:params:oauth:token-type:id-jag \
        -d subject_token_type=urn:ietf:params:oauth:token-type:id_token \
        --data-urlencode "subject_token@$$scratch/id-token" --data-urlencode "audience=$$zts" \
        --data-urlencode 'scope=mcpdemo:role.mcp-read mcpdemo:role.mcp-write' \
        | jq -ej 'select(.issued_token_type == "urn:ietf:params:oauth:token-type:id-jag") | .access_token' > "$$scratch/id-jag"

    echo "Redeeming the ID-JAG for $$user" >&2
    curl -fsS --max-time 15 --cert "$$agent_cert" --key "$$agent_key" "$$zts/oauth2/token" \
        -d grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer \
        -d openid_issuer=true --data-urlencode "assertion@$$scratch/id-jag" \
        | jq -ej '.access_token' > "$$scratch/$$user.token"

    jq -Re --arg user "$$user" --arg issuer "$$zts" \
        'split(".")[1] | gsub("-"; "+") | gsub("_"; "/") | @base64d | fromjson |
         .iss == $$issuer and (.aud == "mcpdemo" or .aud == ["mcpdemo"]) and
         .sub == ("mcpdemo:ext." + $$user + "@athenz.io") and
         (.scp | sort) == (if $$user == "reader" then ["mcp-read"] else ["mcp-read", "mcp-write"] end) and
         (.cnf["x5t#S256"] | length == 43)' "$$scratch/$$user.token" >/dev/null
    printf 'Authorization: Bearer %s\n' "$$(cat "$$scratch/$$user.token")" > "$$scratch/$$user.header"
done

cat > "$$scratch/mcp.headers" <<'HEADERS'
Content-Type: application/json
Accept: application/json, text/event-stream
HEADERS

mcp_request() {
    status=$$(curl -sS --max-time 30 --cert "$$agent_cert" --key "$$agent_key" \
        -H "@$$scratch/mcp.headers" -H "@$$scratch/$$user.header" -H "@$$scratch/session" \
        -d "$$1" -D "$$scratch/headers" -o "$$scratch/response" -w '%{http_code}' "$$mcp")

    # Streamable HTTP returns JSON directly or in an SSE data event.
    sed -n 's/^data: *//p' "$$scratch/response" > "$$scratch/result"
    if [ ! -s "$$scratch/result" ]; then
        cp "$$scratch/response" "$$scratch/result"
    fi
    if [ ! -s "$$scratch/session" ]; then
        test "$$status" = 200
        awk 'tolower($$1) == "mcp-session-id:" {sub(/\r$$/, ""); print}' "$$scratch/headers" > "$$scratch/session"
        test -s "$$scratch/session"
        jq -er '.result.protocolVersion | select(.) | "MCP-Protocol-Version: \(.)"' "$$scratch/result" >> "$$scratch/session"
    fi
}

mcp_close() {
    curl -fsS --max-time 15 --cert "$$agent_cert" --key "$$agent_key" -X DELETE \
        -H "@$$scratch/mcp.headers" -H "@$$scratch/$$user.header" -H "@$$scratch/session" -o /dev/null "$$mcp"
    : > "$$scratch/session"
}

# Forward OpenCode's newline-delimited JSON-RPC over one Streamable HTTP session.
mcp_stdio() {
    while IFS= read -r body; do
        mcp_request "$$body"
        case "$$status" in
            202) continue ;;
            200|400) jq -c '.' "$$scratch/result" ;;
            *) echo "agentgateway returned HTTP $$status" >&2; exit 1 ;;
        esac
    done
}
: > "$$scratch/session"
endef

define AGENTGATEWAY_TEST
$(AGENTGATEWAY_CLIENT)
echo 'PASS ZTS issued ID-JAGs and certificate-bound access tokens with the expected users and roles'
printf 'Authorization: Bearer %s\n' "$$(cat "$$scratch/id-jag")" > "$$scratch/id-jag.header"

initialize='{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"athenz-demo","version":"1.0"}}}'
initialized='{"jsonrpc":"2.0","method":"notifications/initialized"}'
list='{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}'
snapshot='{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"browser_snapshot","arguments":{}}}'
click='{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"browser_click","arguments":{"target":"#approve"}}}'

status=$$(curl -sS --max-time 15 --cert "$$agent_cert" --key "$$agent_key" \
    -H "@$$scratch/mcp.headers" -d "$$initialize" -o /dev/null -w '%{http_code}' "$$mcp")
test "$$status" = 401
echo 'PASS missing access token is rejected'

status=$$(curl -sS --max-time 15 --cert "$$agent_cert" --key "$$agent_key" \
    -H "@$$scratch/mcp.headers" -H "@$$scratch/id-jag.header" -d "$$initialize" \
    -o /dev/null -w '%{http_code}' "$$mcp")
test "$$status" = 401
echo 'PASS an ID-JAG cannot be used as an MCP access token'

status=$$(curl -sS --max-time 15 --cert $(ADMIN_CERT) --key $(ADMIN_KEY) \
    -H "@$$scratch/mcp.headers" -H "@$$scratch/reader.header" -d "$$initialize" \
    -o /dev/null -w '%{http_code}' "$$mcp")
test "$$status" = 403
echo 'PASS the same token is rejected with a different trusted certificate'

# Each user negotiates a separate MCP session and gets a fresh browser page.
for user in writer reader; do
    echo "Initializing the Playwright MCP session for $$user"
    mcp_request "$$initialize"
    mcp_request "$$initialized"
    test "$$status" = 202

    for step in list before click after; do
        case "$$step" in
            list) body=$$list ;;
            before) body=$$snapshot ;;
            click) body=$$click ;;
            after) body=$$(printf '%s' "$$snapshot" | jq -c '.id = 5') ;;
        esac
        mcp_request "$$body"
        echo "$$user $$step returned HTTP $$status"

        if [ "$$user" = reader ] && [ "$$step" = click ]; then
            test "$$status" = 400
            jq -e '.error != null' "$$scratch/result" >/dev/null
            continue
        fi
        test "$$status" = 200
        jq -e '.result != null and .result.isError != true' "$$scratch/result" >/dev/null
        case "$$step" in
            list)
                jq -e --arg user "$$user" '[.result.tools[].name] | sort ==
                    (if $$user == "reader" then ["browser_snapshot"] else ["browser_click", "browser_snapshot"] end)' \
                    "$$scratch/result" >/dev/null ;;
            before|after)
                checked=false
                if [ "$$user" = writer ] && [ "$$step" = after ]; then
                    checked=true
                fi
                jq -e --argjson checked "$$checked" 'any(.result.content[]; .type == "text" and
                    (.text | contains("checkbox \"Approve request\"")) and
                    ((.text | contains("[checked]")) == $$checked))' "$$scratch/result" >/dev/null ;;
        esac
    done
    mcp_close
    echo "PASS $$user tool discovery, click authorization and checkbox state"
done

# Exercise the OpenCode transport in CI without requiring a model or provider credentials.
user=reader
printf '%s\n' "$$initialize" "$$initialized" "$$list" "$$snapshot" | mcp_stdio | \
    jq -es 'map(.id) == [1,2,3] and [.[1].result.tools[].name] == ["browser_snapshot"] and
        any(.[2].result.content[]; .text | contains("Approve request"))' >/dev/null
mcp_close
echo 'PASS reader tool discovery and snapshot over MCP stdio'
endef
export AGENTGATEWAY_TEST

test: register
	@set -euo pipefail; \
	$(DEMO_PASSWORD) | $(CLI_EXEC) -i -- sh -c "$$AGENTGATEWAY_TEST" sh reader writer

define AGENTGATEWAY_STDIO
$(AGENTGATEWAY_CLIENT)
mcp_stdio
endef
export AGENTGATEWAY_STDIO

check-mcp-user:
	@case "$$MCP_USER" in reader|writer) ;; *) echo 'MCP_USER must be reader or writer' >&2; exit 1 ;; esac

mcp-stdio: check-mcp-user
	@set -euo pipefail; \
	{ $(DEMO_PASSWORD) && cat; } | $(CLI_EXEC) -i -- sh -c "$$AGENTGATEWAY_STDIO" sh "$$MCP_USER"

define OPENCODE_DEMO_CONFIG
{
  mcp: {agentgateway: {
    type: "local", timeout: 120000,
    command: ["make", "-s", "--no-print-directory", "-C", $$dir, "mcp-stdio"]
  }},
  permission: {"*": "deny", "agentgateway_*": "allow"},
  share: "disabled"
}
endef
export OPENCODE_DEMO_CONFIG

opencode: check-mcp-user
	@command -v opencode >/dev/null || { echo 'Install the OpenCode CLI to run this demo' >&2; exit 1; }
	@echo "Preparing the agentgateway demo for $$MCP_USER"
	@# Reuse the deployed permissions once register has created its last policy.
	@set -eu; \
	status=$$($(CLI_EXEC) -- curl -sS --max-time 15 -o /dev/null -w '%{http_code}' \
	  --cert $(ADMIN_CERT) --key $(ADMIN_KEY) $(ZMS_URL)/domain/mcpdemo/policy/issue-write-jag); \
	case "$$status" in \
	  200) ;; \
	  404) make -s register >/dev/null ;; \
	  *) echo "ZMS policy lookup failed with HTTP $$status" >&2; exit 1 ;; \
	esac
	@set -euo pipefail; \
	case "$$MCP_USER" in \
	  reader) prompt='Call agentgateway_browser_snapshot once and report the state of Approve request.' ;; \
	  writer) prompt='Call agentgateway_browser_snapshot, then agentgateway_browser_click with target #approve once, then agentgateway_browser_snapshot again. Report the before and after states of Approve request.' ;; \
	esac; \
	config=$$(jq -cn --arg dir "$$PWD" "$$OPENCODE_DEMO_CONFIG"); \
	work=$$(mktemp -d); \
	trap 'rmdir "$$work"' EXIT; \
	OPENCODE_CONFIG_CONTENT="$$config" opencode run --dir "$$work" --format json \
	  $${OPENCODE_MODEL:+--model "$$OPENCODE_MODEL"} "$$prompt" </dev/null | \
	  jq -rs --arg user "$$MCP_USER" -f opencode.jq
