# Pull request checks

The [PR validation workflow](pull-request.yaml) runs the checks that apply to
the changes in each PR targeting `main`. Its final `build` job reports success
to branch protection after those checks succeed.

## Dependabot auto-merge

The [Dependabot auto-merge workflow](dependabot-auto-merge.yaml) queues a squash
merge for Dependabot PRs opened from the same repository in
`ctyano/athenz-distribution` and `athenz-community/athenz-distribution`.
GitHub merges them after the required `build` check and any other branch
protection requirements are satisfied.

In each repository, enable **Allow auto-merge** and **Allow squash merging**
under **Settings → General → Pull Requests**. Keep the GitHub Actions `build`
status check required on `main`. If a ruleset restricts updates to `main`,
check that it permits the merge while still enforcing the required check.

## Images and releases

The [Helm tests](test-kubernetes-helm.yaml) use the workflow repository owner's
GHCR namespace for Athenz distribution images. Showcase helper images are
pulled from their shared `ghcr.io/ctyano/` namespace. The
[package release workflow](github-releases.yaml) publishes releases and assets
to the repository running the workflow and links to that run in the release
notes.
