# Fab resubmission — 0.3.1

Addresses the three failures in Epic's Technical Review Checklist dated 6 December 2026. A corrected package is not an approval guarantee; the publisher must replace the portal files and resubmit.

## Owner portal steps

1. Open the existing listing in **Changes needed** or **Draft**. Do not create a duplicate product.
2. In Unreal Engine technical details, paste `technical-information.txt`, including the required built-in **SQLiteCore** plugin. It is already enabled through the plugin descriptor; no separate SQLite installation is needed.
3. Replace each existing project version's file with its **v0.3.1 FabSource** ZIP, not the Win64 download, GitHub-generated source ZIP or the entire dossier. Keep Windows x64 only and the matching engine version (5.6 or 5.8).
4. Set the version titles to `0.3.1 — UE 5.6` and `0.3.1 — UE 5.8`. Preserve the existing accurate third-party and AI declarations.
5. In publisher notes/reviewer response, paste the text below. Preview the listing and submit again for review.

Immutable file links after the v0.3.1 GitHub release is published:

- UE 5.6: https://github.com/espritm/game-production-ai-assistant/releases/download/v0.3.1/GameProductionAIAssistant-native-v0.3.1-UE5.6-FabSource.zip
- UE 5.8: https://github.com/espritm/game-production-ai-assistant/releases/download/v0.3.1/GameProductionAIAssistant-native-v0.3.1-UE5.8-FabSource.zip

## Reviewer response (English)

Thank you for the technical review. Version 0.3.1 addresses the reported issues:

1. The technical information now explicitly identifies Unreal Engine's built-in SQLiteCore plugin as a required dependency. It is already declared and enabled in our .uplugin descriptor; no separate SQLite installation is needed.
2. The FabSource archives no longer contain the product-wide LICENSE file at the plugin root. Third-party licenses, copyright notices and attribution files are preserved under Source/ThirdParty.
3. All additional distributed files are covered by Config/FilterPlugin.ini. Documentation remains included through /Docs/...; the unlisted root LICENSE has been removed from the Fab package.

The source packages have been rebuilt and validated for Windows x64 on UE 5.6 and UE 5.8. Packaging and dependency-declaration regression checks have been added to our CI.

## Distribution scope

The GitHub repository and GitHub Win64 downloads retain MIT for original project code. FabSource archives do not include an additional product-wide license agreement. Third-party licenses and notices remain unmodified and are verified against the dependency lock. Do not remove them to satisfy the product-wide-license observation.
