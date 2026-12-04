# Kubernetes load tests with Vegeta

## Setup

Point `kubectl` at a Kubernetes cluster running the Athenz servers, identity
provider, and standard workloads. See the
[Kubernetes showcase setup](../../docs/SHOWCASES_KUBERNETES.md).

To include `client2grpcauthorizer`, use Athenz `v1.12.52` or newer and run
`make deploy-kubernetes-athenz-grpc-authorizer` from the repository root.
The Envoy suite runs and reports this case when the authorizer is deployed.
See the [gRPC authorizer prerequisites](../athenz-grpc-authorizer/README.md#prerequisites).

## Run the full suite

From the repository root, deploy Vegeta, run the benchmarks, and generate the
HTML reports.

```sh
make deploy-kubernetes-athenz-loadtest
make test-kubernetes-athenz-loadtest
make report-kubernetes-athenz-loadtest
```

Each case targets 100 requests per second for 30 seconds. The test prints a
summary and saves `/data/<case>.bin` in the Vegeta Pod. Open the generated
`<case>.html` files in the repository root in a browser. The
[Kubernetes load test workflow](../../.github/workflows/test-kubernetes-load.yaml)
publishes the reports to GitHub Pages.

## Benchmark cases

Vegeta sends HTTPS GET requests to the named services in the `athenz`
namespace. Each case links to its published HTML report.

### Client Envoy forwarding routes

These cases send `GET /<case>` to `client.athenz.svc.cluster.local`. Each
upstream protocol applies to the connection from the client Envoy.

| Case | Upstream | What it measures |
| --- | --- | --- |
| [`client2echoserver`](https://ctyano.github.io/athenz-distribution/client2echoserver.html) | Local echo server | Client token sidecar lookup and forwarding to the echo server |
| [`client2extauthz`](https://ctyano.github.io/athenz-distribution/client2extauthz.html) | `authorizer` over TLS | Envoy external authorization through the Athenz authorization sidecar |
| [`client2extauthzmtls`](https://ctyano.github.io/athenz-distribution/client2extauthzmtls.html) | `authorizer` over mTLS | The same sidecar check over a connection authenticated with a role certificate |
| [`client2filterauthzmtls`](https://ctyano.github.io/athenz-distribution/client2filterauthzmtls.html) | `authzenvoy` over mTLS | Envoy Lua authorization based on a role certificate |
| [`client2filterauthzjwt`](https://ctyano.github.io/athenz-distribution/client2filterauthzjwt.html) | `authzenvoy` over TLS | Envoy JWT authentication and Lua authorization |
| [`client2filterauthzmtlsjwt`](https://ctyano.github.io/athenz-distribution/client2filterauthzmtlsjwt.html) | `authzenvoy` over mTLS | Envoy JWT authentication and Lua authorization over mTLS |
| [`client2webhookauthzmtls`](https://ctyano.github.io/athenz-distribution/client2webhookauthzmtls.html) | `authzwebhook` over mTLS | ZTS access check for the identity from the role certificate |
| [`client2webhookauthzjwt`](https://ctyano.github.io/athenz-distribution/client2webhookauthzjwt.html) | `authzwebhook` over TLS | ZTS access check for the identity from the JWT |
| [`client2webhookauthzmtlsjwt`](https://ctyano.github.io/athenz-distribution/client2webhookauthzmtlsjwt.html) | `authzwebhook` over mTLS | ZTS access check for the identity from the JWT over mTLS |
| [`client2authzproxy`](https://ctyano.github.io/athenz-distribution/client2authzproxy.html) | `authzproxy` over TLS | Authorization proxy with the token supplied by the client sidecar |
| [`client2grpcauthorizer`](https://ctyano.github.io/athenz-distribution/client2grpcauthorizer.html) | gRPC authorizer at `/server` over HTTP | Envoy external authorization through OPA using a signed ZTS policy bundle |

### Authentication and authorization endpoints

| Case | Service and path | What it measures |
| --- | --- | --- |
| [`tokensidecar`](https://ctyano.github.io/athenz-distribution/tokensidecar.html) | `client` at `/tokensidecar` | Token retrieval for the `envoyclients` role |
| [`authorizationsidecar`](https://ctyano.github.io/athenz-distribution/authorizationsidecar.html) | `authorizer` at `/authorizationsidecar` | Access token authorization for the `get` action on `/extauthz` |
| [`envoyjwtfilter`](https://ctyano.github.io/athenz-distribution/envoyjwtfilter.html) | `authzenvoy` at `/jwtauthn` | JWT authentication and Lua authorization with a token supplied by Vegeta |
| [`envoywebhook`](https://ctyano.github.io/athenz-distribution/envoywebhook.html) | `authzwebhook` at `/jwtauthn` | JWT authentication and a ZTS access check with a token supplied by Vegeta |
| [`authzproxy`](https://ctyano.github.io/athenz-distribution/authzproxy.html) | `authzproxy` at `/server/test` | Authorization proxy with an `authorization-proxy-clients` token supplied by Vegeta |

### Echo server baselines

These cases measure Envoy forwarding to an echo server in the same Pod.

| Case | Service and path |
| --- | --- |
| [`echoserver.client`](https://ctyano.github.io/athenz-distribution/echoserver.client.html) | `client` at `/echoserver` |
| [`echoserver.authorizer`](https://ctyano.github.io/athenz-distribution/echoserver.authorizer.html) | `authorizer` at `/echoserver` |
| [`echoserver.authzenvoy`](https://ctyano.github.io/athenz-distribution/echoserver.authzenvoy.html) | `authzenvoy` at `/echoserver` |

### Athenz APIs

| Case | Service and path | What it measures |
| --- | --- | --- |
| [`zms`](https://ctyano.github.io/athenz-distribution/zms.html) | `client` at `/zms/v1/domain/sys.auth/service` | Listing service identities in `sys.auth` through ZMS |
| [`zts`](https://ctyano.github.io/athenz-distribution/zts.html) | `client` at `/zts/v1/domain/sys.auth/service` | Listing service identities in `sys.auth` through ZTS |

## Run selected cases

After deploying Vegeta, run the matching `run-` and `report-` targets from the
repository root. Set `benchmark` to a suffix from the table.

```sh
benchmark=athenz-envoy-loadtest
make -C kubernetes/loadtest "run-$benchmark" "report-$benchmark"
```

| Cases | Target suffix |
| --- | --- |
| Client Envoy forwarding routes | `athenz-envoy-loadtest` |
| `client2grpcauthorizer` | `athenz-grpc-authorizer-loadtest` |
| `tokensidecar` and `authorizationsidecar` | `athenz-sidecar-loadtest` |
| `envoyjwtfilter` | `athenz-envoyfilter-loadtest` |
| `envoywebhook` | `athenz-envoywebhook-loadtest` |
| `authzproxy` | `athenz-authzproxy-loadtest` |
| Echo server baselines | `athenz-echoserver-loadtest` |
| Athenz APIs | `athenz-loadtest` |
