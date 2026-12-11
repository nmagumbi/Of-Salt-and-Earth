# Contributing

Follow [COLLABORATION.md](COLLABORATION.md). Open an issue, create a feature branch, commit scoped changes and open a PR. Record the exact SHA and evidence for each finding. Nicholas is the owner and final approver; AI reviews are advisory and must be independently verified. Grok currently reads public content only; relay its review manually and label it as relayed. Never share private SavedVariables, credentials or journals.

## Repository settings (owner action)
Configure a ruleset for main: require pull requests, prevent force pushes/deletion, require passing CI and an independent human approval if another authorized reviewer is available. If Nicholas is the sole human maintainer, GitHub does not allow approving one's own PR; use documented owner sign-off and a separate maintainer when feasible. CODEOWNERS identifies ownership but does not enforce approval without a ruleset. Do not require a check until it has actually run. No automatic release. These settings are recommendations, not enabled by this PR.
