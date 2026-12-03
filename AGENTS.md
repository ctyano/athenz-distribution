# athenz-distribution repository instructions

Project conventions for AI assistants working in this repository. Apply them within the scope of the user's request.

## Purpose and source map

This unofficial Athenz distribution makes it easier to build, install, and try Athenz. It provides OCI images, Linux packages, and reproducible Docker Compose and Kubernetes examples for workload identity, authentication, and authorization. The build obtains the Athenz implementation from a selected upstream release or source ref.

| Area | What to look up | Source |
| --- | --- | --- |
| Getting started | Minimal Docker Compose and Kubernetes setups, documentation index, and published artifacts | [README](README.md), [docs](docs/README.md), [distributions](docs/DISTRIBUTIONS.md) |
| Build and source selection | Upstream checkout, version resolution, overlays, image tags, and top-level commands | [Makefile](Makefile), [patchfiles](patchfiles/), [submodule definitions](.gitmodules) |
| Docker | Dockerfiles, entrypoints, runtime defaults, and Compose lifecycle | [docker](docker/), [Compose](docker/docker-compose.yaml), [Compose build](docker/docker-compose-build.yaml), [Docker Makefile](docker/Makefile) |
| Kubernetes and kind | Kustomize resources, bootstrap, image loading, and scenario tests | [kubernetes](kubernetes/), [Kubernetes Makefile](kubernetes/Makefile), [Kubernetes showcases](docs/SHOWCASES_KUBERNETES.md), [user authentication showcases](docs/SHOWCASES_USERAUTH_KUBERNETES.md) |
| Helm | Phase order, values, hook Jobs, and bundled Kubernetes resources | [showcase chart](charts/athenz-showcase/README.md), [values](charts/athenz-showcase/values.yaml) |
| Certificates | OpenSSL profiles and local certificate preparation | [openssl](openssl/), [certificate guide](docs/CERTIFICATES.md) |
| CI and releases | Test scenarios, image builds, package layouts, and publication | [GitHub Actions](.github/workflows/), [nFPM definitions](nfpm/) |

Read the relevant README, Make recipe, and workflow before changing behavior. Check the defaults in the configuration used by the deployment path you are changing.

## Working style and evidence

- Use `rg` for local discovery and `gh` for GitHub issues, PRs, and workflow runs
- Trace changes from their normal entry point through Dockerfiles, Make recipes, manifests, or chart templates as applicable
- Confirm version-dependent behavior against the selected Athenz ref and the artifact actually built or deployed
- Keep changes focused, follow nearby conventions, and reuse existing recipes, templates, and validation targets

## Editing and action boundaries

- Check `git status --short` first and preserve existing changes, including untracked files and local edits in the upstream checkout
- Use short branch names without slashes or hyphens, such as `agents`
- Use a disposable kind cluster or isolated Compose project for integration checks. Verify the active Kubernetes context and Compose project before running deploy or cleanup targets
- Inspect the effects of cleanup and scenario switches. `clean-kubernetes-athenz` deletes showcase namespaces and local certificates, `clean-docker-athenz` brings down the Compose project, and the RustFS scenario can patch CoreDNS in `kube-system`
- Keep generated private keys, real credentials, and rendered Secret data out of diffs, logs, and artifacts. Use generated showcase material for local tests
- Check the destination and scope before triggering CI with publication enabled, pushing images, or publishing releases. Keep Git and publication actions within the user's request

## Build and packaging conventions

- Keep complex command sequences for local development and CI in Makefile recipes or YAML workflow steps, following existing patterns. Prefer the shell and tools already available, and minimize the use of Python, JavaScript, and similar scripts to avoid adding runtimes and dependencies
- Use the root Makefile to select the Athenz release with `VERSION`, or set `TRACKING_GIT_REPO` and `TRACKING_GIT_REF` for a source build. `ATHENZ_IMAGE_TAG` selects images to use at deployment time
- To reduce routine version updates, prefer supported major-only tags for container images and major-version constraints for packages. Use a narrower version series or an exact version when compatibility requires it
- Keep distribution overlays under `patchfiles/`. Use `patchfiles/.versions/<repo-slug>/<version>/` for compatibility fixes tied to a specific upstream release, and check application order with the `patch` target
- Keep durable distribution changes in this repository. Treat `athenz/` as the upstream build checkout and preserve local work there when switching refs. The external identity provider policy has its own repository and a tracked submodule under its Kubernetes component
- Use `make build` or an affected `build-athenz-*` target for local image builds. Check `PUSH` before using `buildx` targets, since they default to pushing, and treat `buildx-manifest` as a registry write. When tag logic changes, verify both release and source tags against CI and deployment overrides
- For an image or package change, check build output paths, entrypoint behavior, image tags, and architecture-specific inputs as applicable. Review both `linux/amd64` and `linux/arm64` when changing shared image build logic

## Docker Compose and Kubernetes showcases

- Check the corresponding Docker, Kustomize, and Helm configurations when changing shared runtime behavior. Review image references, mounted paths, ConfigMaps, certificate inputs, and service endpoints that the change affects
- Make shared manifest changes in the Kustomize sources and refresh the affected files in `charts/athenz-showcase/files/manifests/` with `make -C kubernetes sync-helm-manifests` after preparing the source Kustomizations' generated inputs. Use `HELM_MANIFESTS_DEST` to regenerate into a separate directory when comparing output or preserving local edits
- Keep Helm phase orchestration, hooks, and user overrides in the chart templates and values. Check the equivalent Make deployment sequence and the Helm CI scenarios when changing bootstrap or readiness behavior
- Keep alternate certificate signers and the ZMS Domain Syncer opt-in. The syncer scenario switches ZTS to the S3 change log store after the initial sync succeeds
- Keep kind image loading aligned with the active `kind-<name>` context or a matching `KIND_CLUSTER_NAME` override. Some deployment targets edit Kustomize image overrides or ZTS properties in place, so inspect the worktree after testing

## Documentation and PR writing

- Use English for durable repository instructions and follow the conventions of the document being edited
- Update the relevant setup guide, component README, or chart README when commands, requirements, or defaults change. State the working directory for command examples and include the prerequisites needed to run them
- Use the repository template for PRs. Explain the motivation, user-visible impact, and validation performed, and record any Kubernetes build inputs needed to reproduce the checks. [PR template](.github/pull_request_template.md), [review style guide](.gemini/styleguide.md)

## Validation and handoff

Run the checks relevant to the changed path. Commands below assume the repository root unless they specify a directory.

| Change | Checks |
| --- | --- |
| Documentation | Review Markdown structure, links, and command references |
| Shell or workflow | Syntax-check changed shell steps with the shell they use. Check job dependencies, permissions, and publication conditions when editing CI |
| Docker Compose | From `docker/`, run `docker compose -f docker-compose.yaml config --quiet` for the default Compose file, or use `docker-compose-build.yaml` for the build variant. On a deployed test stack, run `make check-docker-athenz test-docker-athenz` from the root. [Compose CI](.github/workflows/test-docker-compose.yaml) |
| Kubernetes or OPA | Run `kustomize build` for the affected directory once its generated inputs are available. On a deployed test cluster, run `make check-kubernetes-athenz test-kubernetes-athenz` for the core stack and the relevant `test-kubernetes-*` target for each affected showcase. Run the component's OPA tests for policy changes. [Kubernetes CI](.github/workflows/test-kubernetes.yaml) |
| Helm | Run `helm lint charts/athenz-showcase --strict --set phase=<phase>` and inspect the rendered resources for affected values. Follow the phase and scenario matrix in CI. [Helm CI](.github/workflows/test-kubernetes-helm.yaml) |
| Images or packages | Build the affected artifacts and check image tags, target architectures, or package contents as applicable |

- Run `git diff --check` and inspect the final diff. Check new untracked files separately because ordinary `git diff` omits them
- Report the checks run, the tested ref or scenario when relevant, and any checks left pending. Distinguish static rendering, local integration tests, and CI results
