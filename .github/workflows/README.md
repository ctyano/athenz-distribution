# Pull request checks

The [PR validation workflow](pull-request.yaml) runs the checks that apply to
the changes in each PR targeting `main`. Its final `build` job reports success
to branch protection after those checks succeed. PR jobs use read-only tokens
and pull images with the GitHub Actions token. The
[image build workflow](docker-build.yaml) inherits the caller's permissions.
The [publishing workflow](docker-build-publish.yaml) grants package write access
at the release and manual entry points.

## Dependabot auto-merge

The [Dependabot auto-merge workflow](dependabot-auto-merge.yaml) queues a squash
merge for same-repository Dependabot PRs targeting `main` in
`ctyano/athenz-distribution` and `athenz-community/athenz-distribution`. The
workflow checks the signed Dependabot commit and requires a patch version
increase for every dependency in the PR. GitHub Actions and workflow file
updates, major and minor updates, and updates with unconfirmed version metadata
remain available for manual review. GitHub merges eligible PRs after the
required `build` check and any other branch protection requirements pass.

### Configure the repository

Complete these steps as an administrator in each repository after the workflow
is on `main`.

1. Under **Settings → Actions → Policies**, create an active workflow execution
   policy. In workflow targeting, include the exact path
   `.github/workflows/dependabot-auto-merge.yaml`.
2. In **Restrict events**, allow only `pull_request_target` and save the policy.
   This workflow-scoped rule permits the event for the selected file. If an
   applicable actor policy is already in force, allow Dependabot to trigger
   this workflow. See [GitHub's workflow execution policy guide][actions-policy].
3. Under **Settings → General → Pull Requests**, enable **Allow auto-merge** and
   **Allow squash merging**. Keep the GitHub Actions `build` check required on
   `main`. If a ruleset restricts updates to `main`, verify that the workflow can
   merge eligible PRs with the required check still enforced.
4. On a new Dependabot patch PR, confirm that auto-merge is enabled and that
   GitHub waits for the required checks. Check **Policy insights** if the
   workflow fails to start.

[actions-policy]: https://docs.github.com/en/actions/how-tos/administer/control-workflow-execution

## Releases

The [package release workflow](github-releases.yaml) publishes releases and
assets to the repository running the workflow and links to that run in the
release notes.
