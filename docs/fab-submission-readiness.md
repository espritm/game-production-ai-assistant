# Fab resubmission readiness — 0.3.1

Prepared 9 December 2026 after the Technical Review Checklist dated 6 December 2026. This is a correction dossier, not an Epic approval or portal submission.

## Review findings and corrections

1. **Missing SQLiteCore dependency in technical information:** `fab/technical-information.txt` explicitly identifies the built-in SQLiteCore plugin. The descriptor already enables it. A metadata check rejects any enabled plugin dependency missing from the copy-ready technical text. The publisher must paste that text into the actual portal field.
2. **Additional root LICENSE agreement:** FabSource ZIPs omit the product-wide root LICENSE. The GitHub repository and GitHub Win64 downloads retain MIT for original code. All third-party license/attribution files remain inside Source/ThirdParty and are hash-verified.
3. **Root LICENSE absent from FilterPlugin.ini:** the file is absent from FabSource rather than added back through a filter. /Docs/... covers shipped documentation. Only GitHub Win64 packages include /LICENSE in their own filter. The layout verifier rejects any unfiltered additional file and an unwanted root agreement in FabSource, including in the final ZIP representation.

No C++ runtime, search, inference or UI behavior changes are part of this patch. The earlier review marked descriptor/platform configuration, compilation/no consequential warnings, source layout, documentation, media and the third-party declaration as passing.

## Scope and dossier contents

- Publisher Maxime ESPRIT, contact@maximeesprit.fr, Free.
- Windows x64 editor plugin; UE 5.6 and UE 5.8 only (test installations 5.6.1 and 5.8.4).
- Four engine archives: FabSource and Win64 for each supported engine. Upload only the matching FabSource ZIPs to Fab.
- Copy-ready technical information, listing description, reviewer response and portal instructions.
- Documentation, third-party declaration/lock, three gallery images and branding assets.
- SHA256 manifest identifying the exact payload files.

The transfer dossier contains GitHub Win64 archives and publisher material as well as FabSource archives; it is not itself a product upload. No chat model weights, credentials, personal logs or demo assets are bundled in the plugin ZIPs.

## Validation and release

Hosted CI runs the Fab regression fixtures under Windows PowerShell 5, plus existing source/release guard tests. The required private PR gate builds/tests the exact merge result on both engines before merge. The main version tag rebuilds release archives, runs native automation, HTTP shutdown, startup/minute indexing and distribution-policy negative tests, then assembles the dossier and publishes checksummed downloads. Successful CI does not guarantee Fab approval.

Source is public. Native builds remain on the separate private runner; source/private workflow results are bridged to the required PR check. Version tags are immutable. Preparing or publishing a GitHub release does not upload to or submit on Fab.

## Publisher actions still required

Follow [resubmission-0.3.1.md](fab/resubmission-0.3.1.md). Update the existing listing, paste the technical information including SQLiteCore, replace both version files, preserve accurate third-party/AI declarations, preview and resubmit. Existing third-party licenses must not be deleted to satisfy the observation about the product-wide LICENSE.

References: [Fab publishing](https://dev.epicgames.com/documentation/fab/publishing-assets-for-sale-or-free-download-in-fab), [Fab file requirements](https://dev.epicgames.com/documentation/fab/asset-file-format-and-structure-requirements-in-fab), [Fab technical requirements](https://www.fab.com/o/technical-requirements).
