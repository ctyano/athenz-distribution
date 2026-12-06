# Pull request checks

The [PR validation workflow](pull-request.yaml) runs the checks that apply to
the changes in each PR targeting `main`. Its final `build` job reports success
to branch protection after those checks succeed.

## Dependabot auto-merge

The [Dependabot auto-merge workflow](dependabot-auto-merge.yaml) queues a squash
merge for Dependabot PRs from this repository. GitHub merges them after the
required `build` check and any other branch protection requirements are
satisfied.

Enable **Allow auto-merge** and **Allow squash merging** under
**Settings → General → Pull Requests**. Keep the GitHub Actions `build` status
check required on `main`.
