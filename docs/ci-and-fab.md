# CI, reviewed native builds and Fab handoff

## Before merging a PR

`main` and `dev` require a PR, successful `source-policy`, `.NET` `Build and test`, and the `Unreal PR validation` commit status. Force pushes and deletion are blocked. No external review approval is required for the solo maintainer. Version tags matching `v*` cannot be updated or deleted.

Only repository administrators may create version tags. The dispatch token belongs to the `trusted-ci` Actions environment, whose deployment policies allow only branch `main` and tags `v*`; remove the repository-secret copy. Do not grant repository write access to untrusted contributors: use forks. Writers are trusted maintainers able to request native builds. Required statuses are bound to the GitHub Actions app; this is not a cryptographic identity for one specific workflow. A dedicated signing GitHub App would be needed if mutually untrusted writers were ever admitted.

Unreal compilation runs **before merge**, including for documentation-only PRs. A missing native status blocks merging. It is intentionally not an automatic execution of arbitrary public PR code on the persistent Windows computer.

1. Review the PR, including C++, tests, build scripts and dependency changes. Mark it ready for review.
2. Obtain its current 40-character head SHA: `gh pr view NUMBER --json headRefOid --jq .headRefOid`.
3. In source Actions, open **Validate Unreal PR**, choose workflow branch **main**, and provide the PR number and reviewed SHA. Or run:

   ```powershell
   gh workflow run validate-unreal-pr.yml --ref main -f pr_number=NUMBER -f source_sha=REVIEWED_SHA
   ```

4. The hosted controller verifies the PR metadata and requests a private native build. The private controller independently verifies head SHA, base SHA and merge SHA before assigning the runner. It tests the exact GitHub merge result on UE 5.6 and UE 5.8: package build, native tests, HTTP shutdown, automatic indexing and distribution policy.
5. The source status becomes successful only after the private run succeeds and the PR head/base/merge result is rechecked. A new head commit needs a new review/build. Strict up-to-date branch checks require updating the PR when its target changes. Do not merge while the status is missing, pending or failed.

Only trusted main controller code runs in the hosted privileged workflow. PR code runs solely on the private runner after the explicit maintainer dispatch. No publication token is supplied to the PR build. The computer is still persistent, not an ephemeral sandbox: reviewing a PR before dispatch is a security boundary. Do not dispatch unknown code merely to see whether it compiles.

Cancellation or controller timeout may leave a pending status; it remains blocking. Inspect/cancel the private run before retrying. Never manually mark the status successful to bypass a failed build.

Validation attempts for one PR are serialized. Statuses are attached to both reviewed head and tested merge SHA. The source bridge requires both engine jobs and every mandatory acceptance step to succeed, even if a workflow-level conclusion says success. It follows the run ID returned by dispatch and reads jobs from the same run attempt as its conclusion.

## Results

The source workflow waits for the private run rather than reporting dispatch as success. Its summary links the private execution and lists each engine job and named build/test check with its actual conclusion. The private run also summarizes native automation counts. Private logs are visible only to authorized maintainers; no personal-machine log archive is published.

Release requests use the same result bridge: the source workflow fails if the private build or publication fails. The existing release path still generates four engine ZIPs, the Fab dossier and a SHA256 manifest, then publishes only after all checks/uploads pass. PR validation never publishes a release or creates a version tag.

## Fab automation boundary

Already automated: compiling/testing the plugin, source/binary packaging, license inventory, dossier assembly, checksums and GitHub release downloads. The media renderer can regenerate gallery images; factual and visual review remains necessary.

Can be prepared automatically: direct immutable FabSource download URLs, release notes, technical-field copy, dependency/version/license inventory and an upload checklist per supported engine. These outputs reduce portal work but are not an Epic submission.

The public Fab publishing documentation describes portal uploads, version selection, declarations, submission and review. No supported public publisher upload/submission API was identified during this implementation. Do not treat Fab's storefront/download APIs or Epic Games Store tooling as a Fab publisher API. Portal upload/attachment, license and AI/third-party declarations, submission and final publication remain owner actions. Fab itself automatically compiles submitted code plugins and reviews them; our CI cannot replace or guarantee those checks.

Browser automation is technically possible but fragile around authentication, MFA and UI changes. It is not implemented here, and would require explicit user authorization. No Epic password, cookies or session token belongs in GitHub CI. If Epic provides a supported publisher API later, add a separate deployment stage with its documented authentication and owner approval.

References: [Fab publishing](https://dev.epicgames.com/documentation/fab/publishing-assets-for-sale-or-free-download-in-fab), [Fab file requirements](https://dev.epicgames.com/documentation/fab/asset-file-format-and-structure-requirements-in-fab), [GitHub rulesets](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/available-rules-for-rulesets).
