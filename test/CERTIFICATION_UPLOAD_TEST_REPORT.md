# Certification upload recovery test report

Date: 6 December 2026

## Result

The local verification passed. The Android release bundle compiled successfully.
Testing on an affected Android phone and confirmation against the live backend
have not been performed. These results support the fix but do not establish
production end-to-end acceptance.

## Test counts and evidence

| Check | Result | Local evidence |
| --- | --- | --- |
| Initial regression run across six test files | 86 passed | `build/large-payload-final-tests.log` |
| Updated large-payload suite, including two additional HTTP transport tests | 16 passed | `build/large-payload-http-tests.log` |
| Static analysis of the three changed production files and the new test file | No issues found | `build/large-payload-final-analysis.log` |
| Android release app bundle | Build succeeded | `build/large-payload-release-build.log` |

There are **88 distinct passing tests** across these runs. The second run repeats
the original 14 large-payload tests and adds two; this is not 102 distinct tests
and was not one combined run of 88 tests. Build logs are local generated files
and may be removed by cleaning the build directory.

The original regression run covered:

- `test/certification_large_payload_test.dart` (14 tests at that time).
- `test/certification_v2_upload_recovery_test.dart`.
- `test/services/account_scoped_database_test.dart`.
- `test/certification_draft_actions_test.dart`.
- `test/producer_farm_edit_test.dart`.
- `test/backoffice_certification_v2_test.dart`.

## Focused recovery scenarios verified

The final `certification_large_payload_test.dart` suite contains these 16 cases:

1. New large drafts use small database references and preserve every field.
2. Existing oversized inline drafts recover without resetting the schema and survive reopening.
3. Push counts do not read or migrate attachment JSON.
4. Existing oversized saved uploads preserve the complete original request and identifiers.
5. Selecting one operation does not load another operation's oversized uploads.
6. An unavailable migration directory leaves the original inline data recoverable.
7. A failed new payload write does not replace an existing registration.
8. A corrupt private payload raises an error rather than returning an empty registration.
9. An interruption after file verification rolls back the database change and allows migration to resume.
10. If the server accepts an upload but full local response saving fails, its receipt remains available and retry checks the accepted batch without a second POST.
11. Chunked reads preserve Unicode characters spanning byte boundaries.
12. Large reference catalogues are recovered through the same safe read path.
13. Payloads reopen for the same account and remain isolated from other accounts.
14. An existing large upload is submitted with its original reference and application contents.
15. Producer media survives legacy-row migration, database reopening and HTTP JSON encoding unchanged.
16. Warehouse media survives legacy-row migration, database reopening and HTTP JSON encoding unchanged.

The two HTTP tests use the actual upload repository with a simulated HTTP server.
They compare the complete outgoing request and decoded attachment bytes, using
512 KiB of simulated image content and 3 MiB of simulated document content.
These fixtures test content preservation, not image/PDF validity or backend
validation. Private storage references must not appear in the outgoing request.

## Data preservation and upload behavior

- Existing saved records are read in bounded byte chunks to avoid selecting an
  oversized JSON value into Android's CursorWindow.
- Large JSON values are written to private persistent files. File size and
  SHA-256 are checked before the database value is replaced with a reference.
- The same logical payload is restored before upload, including embedded Base64
  media, field values and original upload identifiers. The server receives JSON
  content, not a phone-local file path.
- No database reset, app-data clearing or re-registration is part of this fix.
- Push eligibility remains all statuses except DRAFT, APPLIED and NEEDS_REVIEW;
  APPLIED and NEEDS_REVIEW are the existing Synced outcomes.
- Network availability, server validation and server request-size limits still
  determine whether the backend can accept a particular upload.

## Required Android acceptance check before broad rollout

No Android device test has been completed. Desktop SQLite does not reproduce
Android's native CursorWindow implementation.

1. Update an affected phone in place using the same application ID and signing
   identity. Do not uninstall the old app or clear its storage.
2. Confirm its existing applications, field values, photos and documents remain
   accessible after updating and restarting the app.
3. Push existing oversized records, including a batch previously awaiting
   confirmation, and verify that the CursorWindow exception no longer occurs.
4. Verify receipt and final item statuses on the backend. Open the received photos
   and documents there and confirm their contents.
5. Interrupt connectivity during an upload, restore it, and retry. Confirm saved
   data remains available and the retry reconciles the original upload reference.
6. Confirm Draft and Synced records are excluded from Push.

The compiled bundle is `build/app/outputs/bundle/release/app-release.aab`.
It was built using the existing version `1.0.11+12`; the version was not bumped
for publication. No upload to Google Play or production deployment was performed.
