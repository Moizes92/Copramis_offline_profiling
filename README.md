# copramis_profiling_tool

COPRAMIS Grower Profiling Tool - Offline-first agent app for grower registration

## Automatic Android uploads

Certification uploads use the existing queue and selected operation. Ready
applications (`READY_TO_SYNC` / `RETRY`) upload automatically after a ready save,
reconnection, or opening/resuming the app. Submitted batches refresh their
statuses from the backend. Drafts and correction-required records stay local;
access-blocked uploads require deliberate manual retry. Pull and stock uploads
remain manual. The Push button remains available.

While open, the app checks every 30 seconds without a blocking progress modal.
Android WorkManager persists network-constrained one-off work and a 15-minute
periodic fallback, with exponential retry. Android controls actual execution
timing, especially with the screen locked or battery restrictions enabled.
Force stop prevents background execution until the user opens the app again.
There is no battery-exemption or notification-permission prompt.

Workers restore the account's private database and realm, revalidate the selected
operation, and reuse saved upload references. SQLite leases coordinate manual
and background work; expired leases recover after process termination. Logout
cancels scheduled work. Schema v16 adds only the upload coordination table.

Validate on an Android device with ready and unfinished applications: restore
internet while open, background the app, swipe it away, restart the phone, and
return to the app after backend processing. Confirm ready records upload once,
drafts stay local, and server statuses refresh. Also exercise manual Push during
an automatic run, lost upload responses, logout/account switching, and Force
stop (reopening is required). Closed-app scheduling needs device testing;
desktop tests cover queue recovery, leases, isolation, and scheduling requests.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
