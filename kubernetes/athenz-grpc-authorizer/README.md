# ZTS policy bundle with Envoy and OPA

This standalone showcase runs Envoy, OPA's gRPC external authorization plugin,
and an echo server in the `provider` namespace. The policy lives in ZMS as
`athenz:bundle.authorizer`. ZTS serves a signed OPA bundle, including its JWKS.
OPA polls and verifies the bundle; Envoy asks OPA whether `GET /server` may
reach the echo server. A valid `athenz:role.envoyclients` access token is
allowed; a request without that token receives HTTP 403.

## Prerequisites

1. Use Athenz ZMS, ZTS, and database images that include
   [AthenZ issue #3600](https://github.com/AthenZ/athenz/issues/3600). Existing
   databases need `servers/zms/schema/updates/update-20261105.sql` from that
   release before starting the updated ZMS. The existing `latest` images in a
   cluster may predate this feature.
2. Apply the updated ZMS and ZTS manifests in this repository. Both bundle
   endpoints, signed JWS domain sync, bundle signing, and JWKS inclusion are
   enabled in their properties files. The Helm chart's vendored core manifests
   carry the same settings. Restart the servers after updating their ConfigMaps.
3. Deploy the normal Athenz workloads, including `client-deployment`, whose
   `athenz:role.envoyclients` token is used by the smoke test.
4. Have `kubectl` and `jq` locally, with access to the Athenz cluster and its
   Secrets.

For a Helm showcase, run the basic setup phases from the repository root,
then run the bundle setup.

```sh
helm upgrade --install showcase-pki charts/athenz-showcase -n default --set phase=pki --wait --timeout 15m
helm upgrade --install showcase-core charts/athenz-showcase -n default --set phase=core --wait --timeout 15m
helm upgrade --install showcase-identityprovider charts/athenz-showcase -n default --set phase=identityprovider --wait --timeout 15m
helm upgrade --install showcase-workloads charts/athenz-showcase -n default --set phase=workloads --wait --timeout 15m
./kubernetes/athenz-grpc-authorizer/setup-bundle.sh
```

For Kustomize installations, update the ZMS and ZTS deployments and the
standard client workload before running `make -C kubernetes setup-athenz-grpc-authorizer`
from the repository root.

The script checks that the ZMS bundle API is available, grants ZTS permission
to receive bundles in signed domain data, grants the demo administrator
permission to fetch this bundle, uploads the Rego policy to ZMS, and deploys
the standalone authorizer. It copies the required demo credentials from
`athenz` to `provider` without putting private keys in the repository. The
final smoke test waits for OPA to activate the bundle and verifies HTTP 403
without a token and HTTP 200 with the client workload's `envoyclients` token.

Re-run `./kubernetes/athenz-grpc-authorizer/test-bundle.sh` after changing
the bundle to verify that OPA has received the active version.

The Rego source is [policy/bundle/authz.rego](policy/bundle/authz.rego), the OPA
bundle configuration is [policy/bundle/config.yaml](policy/bundle/config.yaml),
and the gRPC Envoy filter is [envoy/config.yaml](envoy/config.yaml). OPA's init
container reads the current ZTS signing key ID from the JWKS endpoint and uses
the matching ZTS public key Secret for signature verification.
