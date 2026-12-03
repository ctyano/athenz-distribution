# Vegeta Instruction for Kubernetes

## How to setup

```
DOCKER_REGISTRY=ghcr.io/ctyano
kustomize edit set image ghcr.io/ctyano/docker-vegeta:latest=${DOCKER_REGISTRY:-ghcr.io/ctyano/}docker-vegeta:latest
kubectl apply -k kustomize
```

## How to try them out

### client2server

```mermaid
flowchart LR
A(vegeta) -->|https/tls| B(egress client proxy envoy\nwith token sidecar) -->|https/tls| C(ingress server proxy envoy\nwith authorization sidecar) -->|http| D(echoserver)
```

```
kubectl -n athenz exec pod/vegeta -- /bin/sh -c "echo 'GET https://client.athenz.svc.cluster.local/client2server' | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false" > /tmp/results.bin
```

### client2servermtls

```mermaid
flowchart LR
A(vegeta) -->|https/tls| B(egress client proxy envoy\nwith token sidecar) -->|https/mutual tls| C(ingress server proxy envoy\nwith authorization sidecar) -->|http| D(echoserver)
```

```
kubectl -n athenz exec pod/vegeta -- /bin/sh -c "echo 'GET https://client.athenz.svc.cluster.local/client2servermtls' | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false" > /tmp/results.bin
```

### client2authzproxy

```mermaid
flowchart LR
A(vegeta) -->|https/tls| B(egress client proxy envoy\nwith token sidecar) -->|https/tls| C(authorization-proxy) -->|http| D(echoserver)
```

```
kubectl -n athenz exec pod/vegeta -- /bin/sh -c "echo 'GET https://client.athenz.svc.cluster.local/client2authzproxy' | vegeta attack -workers=100 -rate=100 -duration=30s -keepalive false" > /tmp/results.bin
```

### ZTS policy bundle authorization

Vegeta sends HTTPS requests to `/client2grpcauthorizer` on athenz-client.
The client obtains an access token from SIA and forwards each request to
`/server` on the gRPC authorizer, which checks the ZTS bundle policy before
forwarding to the echo server.

Deploy the standard workloads with Athenz `v1.12.52` or newer and the updated
client Envoy configuration. Then run from the repository root.

```sh
make deploy-kubernetes-athenz-grpc-authorizer
make deploy-kubernetes-athenz-loadtest
make test-kubernetes-athenz-grpc-authorizer-loadtest
make report-kubernetes-athenz-grpc-authorizer-loadtest
```

Open `client2grpcauthorizer.html` in the repository root. The test uses the
same 100 requests per second for 30 seconds as the other Envoy scenarios.
When the gRPC authorizer is deployed, the combined load test runs this case
and the combined report target includes its results. The Kubernetes load
test workflow publishes the HTML with the other reports to GitHub Pages.

## How to see results

```
cat /tmp/results.bin | vegeta plot > /tmp/vegeta.html && open /tmp/vegeta.html 
```

```
cat /tmp/results.bin | vegeta report 
```
