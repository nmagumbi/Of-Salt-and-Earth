# Release gates (blocking)

1. Source: exact reviewed commit, clean checkout; no credentials, journals, or SavedVariables.
2. Scripture: official WEBP archive from https://ebible.org/Scriptures/engwebp_vpl.zip ; record archive and extracted text SHA-256, retrieval date, translation and license. Verify all 66 books and 1,189 chapters, exact verse identifiers and words against the official text, including verse ranges and any omissions present in the edition. Counts alone are not proof of fidelity. Independently compare generated data, not merely the importer output with itself. Preserve wording; distinguish original commentary. No beta or CurseForge submission without signed-off verification. Include public-domain notice and source URL in TOC, README and packaged notice. KJV alpha is development only; rights vary by jurisdiction.
3. Validate Lua syntax, saved-data migration, first-run state, search and memory; run the live checklist on the exact release commit with client build, tester, date and reproducible failures. No automated check substitutes for live testing.
4. Build a ZIP containing a single SaltAndLight/ directory, matching TOC filename, interface 16001 (verify client), version, referenced files and notices. Exclude build tooling, test fixtures, and private data. Verify clean install and update.
5. Independent review, owner sign-off, annotate Git tag matching version, create GitHub release only after approval, then submit ZIP to CurseForge with accurate game flavor/version, changelog, license and icon. No claim of CurseForge approval until confirmed.

Status: official dataset unavailable in development workspace; full Bible and beta gate NOT PASSED.
