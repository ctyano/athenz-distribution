#!/bin/sh
set -eu

IFS= read -r demo_password
test -n "$demo_password"
umask 077
scratch=$(mktemp -d /dev/shm/mcpdemo.XXXXXX)
trap 'rm -rf "$scratch"' EXIT

zms=https://athenz-zms-server.athenz:4443/zms/v1
zts=https://athenz-zts-server.athenz:4443/zts/v1
keycloak=http://agentgateway-keycloak.athenz:8080/realms/mcpdemo
mcp=https://agentgateway-showcase.athenz:8443/mcp
admin_cert=/var/run/athenz/athenz_admin.cert.pem
admin_key=/var/run/athenz/athenz_admin.private.pem
ca=/etc/ssl/certs/ca-certificates.crt
agent_cert=$scratch/agent.cert.pem
agent_key=$scratch/agent.key.pem
domain=mcpdemo
client_id=mcpdemo-agent
key_id=$(openssl rand -hex 8)

zms_cli() {
    zms-cli -z "$zms" -key "$admin_key" -cert "$admin_cert" -c "$ca" -d "$domain" "$@"
}

domain_status=$(curl -sS --max-time 15 -o /dev/null -w '%{http_code}' \
    --cert "$admin_cert" --key "$admin_key" "$zms/domain/$domain")
case "$domain_status" in
    200) ;;
    404) curl -fsS --max-time 15 --cert "$admin_cert" --key "$admin_key" \
        -H 'Content-Type: application/json' \
        -d '{"name":"mcpdemo","adminUsers":["user.athenz_admin"]}' "$zms/domain" >/dev/null ;;
    *) printf 'ZMS lookup failed with HTTP %s\n' "$domain_status" >&2; exit 1 ;;
esac

openssl genrsa -out "$agent_key" 2048
openssl pkey -in "$agent_key" -pubout -out "$scratch/agent.pub.pem"
if zms_cli show-service agent >/dev/null 2>&1; then
    zms_cli add-public-key agent "$key_id" "$scratch/agent.pub.pem"
else
    zms_cli add-service agent "$key_id" "$scratch/agent.pub.pem"
fi
trap 'zms_cli delete-public-key agent "$key_id" >/dev/null 2>&1 || :; rm -rf "$scratch"' EXIT
zms_cli set-service-client-id agent "$client_id"
zms_cli set-domain-template identity_provisioning instanceprovider=sys.auth.zts service=agent
zms_cli add-regular-role mcp-read mcpdemo:ext.reader@example.test mcpdemo:ext.writer@example.test
zms_cli add-regular-role mcp-write mcpdemo:ext.writer@example.test
zms_cli add-regular-role jag-exchangers "$domain.agent"
zms_cli add-policy issue-read-jag grant zts.jag_exchange to jag-exchangers on role.mcp-read
zms_cli add-policy issue-write-jag grant zts.jag_exchange to jag-exchangers on role.mcp-write

# Domain and policy updates propagate to ZTS asynchronously.
attempt=1
while ! zts-svccert -zts "$zts" -cacert "$ca" -domain "$domain" -service agent \
    -provider sys.auth.zts -instance "$domain.agent" -dns-domain zts.athenz.cloud \
    -spiffe-svid -private-key "$agent_key" -key-version "$key_id" \
    -cert-file "$agent_cert" -signer-cert-file "$scratch/signer.pem" > "$scratch/register.log" 2>&1
do
    if [ "$attempt" -ge 20 ]; then
        echo 'ZTS did not issue the agent certificate after the ZMS updates' >&2
        exit 1
    fi
    attempt=$((attempt + 1))
    sleep 3
done

mint() {
    user=$1
    # curl --data-urlencode reads the entire file, including any trailing newline.
    curl -fsS --max-time 15 -d grant_type=password -d "client_id=$client_id" \
        -d "username=$user" --data-urlencode "password=$demo_password" \
        --data-urlencode 'scope=openid email' "$keycloak/protocol/openid-connect/token" \
        | jq -ej '.id_token' > "$scratch/id-token"

    curl -fsS --max-time 15 --cert "$agent_cert" --key "$agent_key" "$zts/oauth2/token" \
        -d grant_type=urn:ietf:params:oauth:grant-type:token-exchange \
        -d requested_token_type=urn:ietf:params:oauth:token-type:id-jag \
        -d subject_token_type=urn:ietf:params:oauth:token-type:id_token \
        --data-urlencode "subject_token@$scratch/id-token" --data-urlencode "audience=$zts" \
        --data-urlencode "scope=$domain:role.mcp-read $domain:role.mcp-write" \
        | jq -ej 'select(.issued_token_type == "urn:ietf:params:oauth:token-type:id-jag") | .access_token' > "$scratch/id-jag"

    curl -fsS --max-time 15 --cert "$agent_cert" --key "$agent_key" "$zts/oauth2/token" \
        -d grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer \
        -d openid_issuer=true --data-urlencode "assertion@$scratch/id-jag" \
        | jq -er '.access_token' > "$scratch/$user.token"
}

claims() {
    jq -Rre 'split(".")[1] | gsub("-"; "+") | gsub("_"; "/") | @base64d | fromjson' "$1"
}

mint reader
mint writer
for user in reader writer; do
    claims "$scratch/$user.token" | jq -e --arg user "$user" --arg issuer "$zts" \
        '.iss == $issuer and (.aud == "mcpdemo" or .aud == ["mcpdemo"]) and
         .sub == ("mcpdemo:ext." + $user + "@example.test") and
         (.scp | sort) == (if $user == "reader" then ["mcp-read"] else ["mcp-read", "mcp-write"] end) and
         (.cnf["x5t#S256"] | length == 43)' >/dev/null
done
echo 'PASS ZTS issued ID-JAGs and certificate-bound access tokens with the expected users and roles'

mcp_request() {
    cert=$1
    key=$2
    token_file=$3
    body=$4
    if [ -n "$token_file" ]; then
        printf 'Authorization: Bearer %s\n' "$(cat "$token_file")" > "$scratch/auth-header"
    else
        : > "$scratch/auth-header"
    fi
    status=$(curl -sS --max-time 15 -X POST \
        --cert "$cert" --key "$key" -H "@$scratch/auth-header" \
        -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
        -H 'MCP-Protocol-Version: 2025-06-18' -d "$body" \
        -o "$scratch/response" -w '%{http_code}' "$mcp")
}

mcp_result() {
    # Streamable HTTP may return JSON directly or wrap it in a single SSE data event.
    sed -n '/^data: /s/^data: //p' "$scratch/response" > "$scratch/result"
    if [ ! -s "$scratch/result" ]; then
        cat "$scratch/response" > "$scratch/result"
    fi
    jq -e --arg write_value "$write_value" "$1" "$scratch/result" >/dev/null
}

list='{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}}'
read='{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"read_data","arguments":{}}}'
write_value=updated-$key_id
write=$(jq -nc --arg value "$write_value" \
    '{jsonrpc:"2.0",id:3,method:"tools/call",params:{name:"write_data",arguments:{body:{value:$value}}}}')

mcp_request "$agent_cert" "$agent_key" "" "$list"
test "$status" = 401
echo 'PASS missing access token is rejected'

mcp_request "$agent_cert" "$agent_key" "$scratch/id-jag" "$list"
test "$status" = 401
echo 'PASS an ID-JAG cannot be used as an MCP access token'

mcp_request "$admin_cert" "$admin_key" "$scratch/reader.token" "$list"
test "$status" = 403
echo 'PASS the same token is rejected with a different trusted certificate'

mcp_request "$agent_cert" "$agent_key" "$scratch/reader.token" "$list"
test "$status" = 200
mcp_result '[.result.tools[].name] == ["read_data"]'
mcp_request "$agent_cert" "$agent_key" "$scratch/reader.token" "$read"
test "$status" = 200
mcp_result '.result.structuredContent.value != $write_value'
mcp_request "$agent_cert" "$agent_key" "$scratch/reader.token" "$write"
test "$status" = 400
mcp_result '.error != null'
echo 'PASS the reader can discover and call read_data, and a direct write_data call is denied'

mcp_request "$agent_cert" "$agent_key" "$scratch/writer.token" "$list"
test "$status" = 200
mcp_result '[.result.tools[].name] | sort == ["read_data", "write_data"]'
mcp_request "$agent_cert" "$agent_key" "$scratch/writer.token" "$write"
test "$status" = 200
mcp_result '.result.structuredContent.value == $write_value'
mcp_request "$agent_cert" "$agent_key" "$scratch/reader.token" "$read"
test "$status" = 200
mcp_result '.result.structuredContent.value == $write_value'
echo 'PASS the writer can update the value and the reader sees the update'
