# ZTS policy bundle with Envoy and OPA

This standalone showcase runs Envoy, OPA's gRPC external authorization plugin,
and an echo server in the `provider` namespace. The policy lives in ZMS as
`athenz:bundle.authorizer`. ZTS serves a signed OPA bundle, including its JWKS.
OPA polls and verifies the bundle; Envoy asks OPA whether `GET /server` may
reach the echo server. A valid `athenz:role.envoyclients` access token is
allowed; a request without that token receives HTTP 403.

## Prerequisites

1. Use Athenz ZMS, ZTS, and database images from release `v1.12.52` or newer.
   This release includes the [policy bundle API](https://github.com/AthenZ/athenz/pull/3602).
   Existing databases need `servers/zms/schema/updates/update-20261105.sql`
   before starting the updated ZMS.
2. Apply the updated ZMS and ZTS manifests in this repository. Both bundle
   endpoints, signed JWS domain sync, bundle signing, and JWKS inclusion are
   enabled in their properties files. The Helm chart's vendored core manifests
   carry the same settings. Restart the servers after updating their ConfigMaps.
3. Deploy the standard Athenz workloads with the updated client Envoy config.
   For an existing Kustomize installation, restart `client-deployment` after
   applying the new ConfigMap. The smoke test uses the client's
   `athenz:role.envoyclients` access token.
4. Have `kubectl` and `jq` locally, with access to the Athenz cluster and its
   Secrets.

For Kustomize, set `ATHENZ_IMAGE_TAG=v1.12.52` when deploying the core
and standard workloads. For Helm, set `athenzImageTag=v1.12.52` on
the [basic setup phases](../../charts/athenz-showcase/README.md#basic-setup).
Once the core and client workload are ready, run from the repository root.

```sh
make deploy-kubernetes-athenz-grpc-authorizer
make test-kubernetes-athenz-grpc-authorizer
make test-kubernetes-athenz-envoy2grpc-authorizer
```

The deploy target grants ZTS access to bundles in signed domain data,
registers the Rego policy in ZMS, and deploys the authorizer. OPA uses the
demo administrator certificate to authenticate to ZTS. The test waits for
OPA to activate the bundle and checks HTTP 200 for an `envoyclients` token
and HTTP 403 for anonymous requests or a different role.

The last command also runs as part of `make test-kubernetes-athenz-showcases`
and in the Kubernetes workflow. It runs curl inside the athenz-client Pod
against its local Envoy listener at `/client2grpcauthorizer`. The client
proxy obtains an `envoyclients` access token from its SIA sidecar and
forwards the request to `/server` on the gRPC authorizer. The output shows
the curl command, HTTP status and headers, and selected fields from the
echo server response, including the `/server` path.

The Rego source is [policy/bundle/authz.rego](policy/bundle/authz.rego), the OPA
bundle configuration is [policy/bundle/config.yaml](policy/bundle/config.yaml),
and the gRPC Envoy filter is [envoy/config.yaml](envoy/config.yaml). OPA reads
the ZTS public key from a mounted file and verifies the bundle signature
and scope before activating it.

The showcase uses the upstream `latest-envoy-static` image for amd64 and
arm64. This tag follows OPA Envoy releases across major versions.
