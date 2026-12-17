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

domain_status=$(curl -sS --max-time 15 -o /dev/null -w '%{http_code}' \
    --cert "$admin_cert" --key "$admin_key" "$zms/domain/$domain")
case "$domain_status" in
    200) ;;
    404) curl -fsS --max-time 15 --cert "$admin_cert" --key "$admin_key" \
        -H 'Content-Type: application/json' \
        -d '{"name":"mcpdemo","adminUsers":["user.athenz_admin"]}' "$zms/domain" >/dev/null ;;
    *) printf 'ZMS lookup failed with HTTP %s\n' "$domain_status" >&2; exit 1 ;;
esac

zms-cli -z "$zms" -key "$admin_key" -cert "$admin_cert" -c "$ca" -d "$domain" \
    set-external-member-validator com.yahoo.athenz.auth.impl.EmailClaimExternalMemberValidator

# The identity_provisioning template creates the agent service and its launch policy.
zms-cli -z "$zms" -key "$admin_key" -cert "$admin_cert" -c "$ca" -d "$domain" \
    set-domain-template identity_provisioning instanceprovider=sys.auth.zts service=agent
openssl genrsa -out "$agent_key" 2048
openssl pkey -in "$agent_key" -pubout -out "$scratch/agent.pub.pem"
zms-cli -z "$zms" -key "$admin_key" -cert "$admin_cert" -c "$ca" -d "$domain" \
    add-public-key agent "$key_id" "$scratch/agent.pub.pem"
trap '
    zms-cli -z "$zms" -key "$admin_key" -cert "$admin_cert" -c "$ca" -d "$domain" \
        delete-public-key agent "$key_id" >/dev/null 2>&1 || :
    rm -rf "$scratch"
' EXIT
zms-cli -z "$zms" -key "$admin_key" -cert "$admin_cert" -c "$ca" -d "$domain" \
    set-service-client-id agent "$client_id"

# ZMS refreshes external member validators once a minute in this showcase.
attempt=1
until zms-cli -z "$zms" -key "$admin_key" -cert "$admin_cert" -c "$ca" -d "$domain" \
    add-regular-role mcp-read mcpdemo:ext.reader@athenz.io mcpdemo:ext.writer@athenz.io \
    > "$scratch/role.log" 2>&1
do
    if [ "$attempt" -ge 25 ] || ! grep -q 'External member validator for domain mcpdemo is not available' "$scratch/role.log"; then
        cat "$scratch/role.log" >&2
        exit 1
    fi
    attempt=$((attempt + 1))
    sleep 3
done
zms-cli -z "$zms" -key "$admin_key" -cert "$admin_cert" -c "$ca" -d "$domain" \
    add-regular-role mcp-write mcpdemo:ext.writer@athenz.io
zms-cli -z "$zms" -key "$admin_key" -cert "$admin_cert" -c "$ca" -d "$domain" \
    add-regular-role jag-exchangers "$domain.agent"
zms-cli -z "$zms" -key "$admin_key" -cert "$admin_cert" -c "$ca" -d "$domain" \
    add-policy issue-read-jag grant zts.jag_exchange to jag-exchangers on role.mcp-read
zms-cli -z "$zms" -key "$admin_key" -cert "$admin_cert" -c "$ca" -d "$domain" \
    add-policy issue-write-jag grant zts.jag_exchange to jag-exchangers on role.mcp-write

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

for user in reader writer; do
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
        | jq -ej '.access_token' > "$scratch/$user.token"

    jq -Re --arg user "$user" --arg issuer "$zts" \
        'split(".")[1] | gsub("-"; "+") | gsub("_"; "/") | @base64d | fromjson |
         .iss == $issuer and (.aud == "mcpdemo" or .aud == ["mcpdemo"]) and
         .sub == ("mcpdemo:ext." + $user + "@athenz.io") and
         (.scp | sort) == (if $user == "reader" then ["mcp-read"] else ["mcp-read", "mcp-write"] end) and
         (.cnf["x5t#S256"] | length == 43)' "$scratch/$user.token" >/dev/null
    printf 'Authorization: Bearer %s\n' "$(cat "$scratch/$user.token")" > "$scratch/$user.header"
done
echo 'PASS ZTS issued ID-JAGs and certificate-bound access tokens with the expected users and roles'

cat > "$scratch/mcp.headers" <<'HEADERS'
Content-Type: application/json
Accept: application/json, text/event-stream
MCP-Protocol-Version: 2025-06-18
HEADERS
printf 'Authorization: Bearer %s\n' "$(cat "$scratch/id-jag")" > "$scratch/id-jag.header"

list='{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}}'
read='{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"read_data","arguments":{}}}'
write_value=updated-$key_id
write=$(jq -nc --arg value "$write_value" \
    '{jsonrpc:"2.0",id:3,method:"tools/call",params:{name:"write_data",arguments:{body:{value:$value}}}}')

status=$(curl -sS --max-time 15 --cert "$agent_cert" --key "$agent_key" \
    -H "@$scratch/mcp.headers" -d "$list" -o /dev/null -w '%{http_code}' "$mcp")
test "$status" = 401
echo 'PASS missing access token is rejected'

status=$(curl -sS --max-time 15 --cert "$agent_cert" --key "$agent_key" \
    -H "@$scratch/mcp.headers" -H "@$scratch/id-jag.header" -d "$list" \
    -o /dev/null -w '%{http_code}' "$mcp")
test "$status" = 401
echo 'PASS an ID-JAG cannot be used as an MCP access token'

status=$(curl -sS --max-time 15 --cert "$admin_cert" --key "$admin_key" \
    -H "@$scratch/mcp.headers" -H "@$scratch/reader.header" -d "$list" \
    -o /dev/null -w '%{http_code}' "$mcp")
test "$status" = 403
echo 'PASS the same token is rejected with a different trusted certificate'

status=$(curl -sS --max-time 15 --cert "$agent_cert" --key "$agent_key" \
    -H "@$scratch/mcp.headers" -H "@$scratch/reader.header" -d "$list" \
    -o "$scratch/reader-list.response" -w '%{http_code}' "$mcp")
test "$status" = 200
status=$(curl -sS --max-time 15 --cert "$agent_cert" --key "$agent_key" \
    -H "@$scratch/mcp.headers" -H "@$scratch/reader.header" -d "$read" \
    -o "$scratch/reader-before.response" -w '%{http_code}' "$mcp")
test "$status" = 200
status=$(curl -sS --max-time 15 --cert "$agent_cert" --key "$agent_key" \
    -H "@$scratch/mcp.headers" -H "@$scratch/reader.header" -d "$write" \
    -o "$scratch/reader-write.response" -w '%{http_code}' "$mcp")
test "$status" = 400

status=$(curl -sS --max-time 15 --cert "$agent_cert" --key "$agent_key" \
    -H "@$scratch/mcp.headers" -H "@$scratch/writer.header" -d "$list" \
    -o "$scratch/writer-list.response" -w '%{http_code}' "$mcp")
test "$status" = 200
status=$(curl -sS --max-time 15 --cert "$agent_cert" --key "$agent_key" \
    -H "@$scratch/mcp.headers" -H "@$scratch/writer.header" -d "$write" \
    -o "$scratch/writer-write.response" -w '%{http_code}' "$mcp")
test "$status" = 200
status=$(curl -sS --max-time 15 --cert "$agent_cert" --key "$agent_key" \
    -H "@$scratch/mcp.headers" -H "@$scratch/reader.header" -d "$read" \
    -o "$scratch/reader-after.response" -w '%{http_code}' "$mcp")
test "$status" = 200

# Streamable HTTP may return JSON directly or wrap it in a single SSE data event.
for response in "$scratch"/*.response; do
    sed -n '/^data: /s/^data: //p' "$response" > "$response.json"
    if [ ! -s "$response.json" ]; then
        cp "$response" "$response.json"
    fi
    test -s "$response.json"
done
jq -e '[.result.tools[].name] == ["read_data"]' "$scratch/reader-list.response.json" >/dev/null
jq -e --arg value "$write_value" '.result.structuredContent.value != $value' "$scratch/reader-before.response.json" >/dev/null
jq -e '.error != null' "$scratch/reader-write.response.json" >/dev/null
echo 'PASS the reader can discover and call read_data, and a direct write_data call is denied'

jq -e '[.result.tools[].name] | sort == ["read_data", "write_data"]' "$scratch/writer-list.response.json" >/dev/null
jq -e --arg value "$write_value" '.result.structuredContent.value == $value' "$scratch/writer-write.response.json" >/dev/null
jq -e --arg value "$write_value" '.result.structuredContent.value == $value' "$scratch/reader-after.response.json" >/dev/null
echo 'PASS the writer can update the value and the reader sees the update'
