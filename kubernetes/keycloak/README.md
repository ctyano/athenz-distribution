# keycloak

## kustomization

Run from `kubernetes/keycloak` with kubectl, Kustomize and Helm installed.
The chart uses `quay.io/keycloak/keycloak:latest` with `IfNotPresent` to reuse
the image preloaded by `make load-kubernetes-images` from the repository root.

```sh
kustomize build --enable-helm ./kustomize | kubectl -n keycloak apply -f -
```

## accessing keycloak web ui

```
kubectl -n keycloak port-forward service/keycloakx-http 8080:80
```
