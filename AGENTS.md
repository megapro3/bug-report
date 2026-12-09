# AGENTS.md

Instructions for coding agents working with this repository or with Bug Report data.

## What this repository is

`BugReportBeacon` is a small Swift package for iOS apps. It is **not** the Bug Report app itself. The app is on
the App Store; its product page is https://siji.dev/app/bugreport. The package lets the app recognize which app a
screenshot came from.

```
Sources/BugReportBeacon/   public API: BugReportBeacon.start(appGroup:appName:showMarker:), setScreenProvider
Sources/BugReportShared/   marker encoding (Marker.swift) and the App Group journal (BeaconStore.swift)
Tests/BugReportBeaconTests marker round-trip tests
STORAGE.md                 layout of the user's bucket and the report.json format
tools/bugreport            Python 3 CLI (standard library only) for working with the bucket
```

Build and test: `swift build && swift test`. On macOS the UIKit part is compiled out, so `swift test` covers only
the shared logic; check the UIKit code with an iOS build in a real project.

## Task 1: add the Beacon to the user's app

1. Add the SwiftPM dependency `https://github.com/megapro3/bug-report`, product `BugReportBeacon`, to the app target
   (not to extensions).
2. Call once at launch (SwiftUI `App.init` or UIKit `didFinishLaunchingWithOptions`):
   ```swift
   import BugReportBeacon
   BugReportBeacon.start(appGroup: "group.<the user's group>")
   ```
3. The App Group identifier must be the same one the Bug Report app uses and must be in the app's entitlements.
   If you do not know it, ask the user; do not invent one. Without a group the pixel marker still works.
4. Optional: `BugReportBeacon.setScreenProvider { currentScreenName }`.
5. Keep the marker DEBUG-only unless the user asks for `showMarker: true`.
6. Verify by building the app. Do not claim the marker works until a screenshot from a device or simulator was checked.

Do not change the marker layout (`Marker.swift`) in a single place: the Bug Report app decodes the same format, so
a change breaks recognition in every installed build.

## Task 2: turn reports into issues (when the user asks)

Read [STORAGE.md](STORAGE.md) first. Credentials come from the user's environment; never print, log or commit them,
and never put them into issues.

## The `tools/bugreport` CLI

Prefer it to a raw S3 client: it already follows the rules below. Python 3.9+, no dependencies, needs `gh` for
GitHub commands. Credentials: environment variables `BUGREPORT_BUCKET`, `BUGREPORT_ACCESS_KEY_ID`,
`BUGREPORT_SECRET_ACCESS_KEY` and either `BUGREPORT_ENDPOINT` (for example `https://t3.storage.dev` for Tigris) or
`BUGREPORT_ACCOUNT_ID` (Cloudflare R2), or `~/.config/bugreport/config.json` with the same names in snake_case
(`chmod 600`). Never print or commit them.

```
tools/bugreport list [--status S ...] [--all] [--json]    pending reports, plus processing ones stuck > 1 hour
tools/bugreport show ID                                   full report.json
tools/bugreport download ID [--dir DIR]                   images + report.json into a folder, prints the paths
tools/bugreport claim ID [--force]                        status=processing (refuses if already taken)
tools/bugreport set-repo ID owner/name                    record the repository
tools/bugreport add-issue ID --url URL --repo owner/name --number N --relation new|updated|regression|duplicate
tools/bugreport finish ID --result "..." [--status processed|needs_review|error]
tools/bugreport set-status ID STATUS [--result "..."]
tools/bugreport apps                                      config/apps.json
tools/bugreport publish-image ID --assets-repo owner/assets [--branch main]   images to a private assets repo, prints markdown
tools/bugreport sync-closed [ID ...] [--dry-run]          set or clear closed_at from GitHub issue states
tools/bugreport selftest                                  offline SigV4 check
```

`publish-image` uploads only `screenshot*` files (never `original*`) to `bug-reports/<id>/` in the assets repository
you name, on the branch you name, and prints markdown to paste into the issue. Use a private repository.

Hard rules:
- Never delete anything from the bucket. Do not make the bucket public.
- Do not fix application code during triage unless the user asks separately. Triage is only: read, create issues,
  update the report.
- Do not invent a problem. If it is unclear what is wrong, set `needs_review` with a concrete question in `result`.
- Do not create duplicates: search existing issues (open and closed) first, and search for the report `id`.
- Do not add screenshots to the tested project's source code.
- Do not use an expiring signed link as the only place an image lives in an issue.

Per report:
1. List `reports/`, read each `report.json`. Handle `pending` reports (and `processing` ones older than an hour).
2. Claim it: set `status` to `processing` and `claimed_at`, write the file back. Skip it if someone else holds it.
3. Open **all** images (`screenshot` and `extra_screenshots`) and read `text`. Marks drawn on the image show where
   the problem is.
4. Pick the repository: `repository` if set; else map `source_app.bundle_id` through `config/apps.json`; else
   search the user's repositories. If still unknown, `needs_review` with what you tried.
5. Search existing issues. Decide: `new`, `updated` (comment on an open issue), `regression` (reopen or link a
   closed one), or `duplicate` (only link).
6. Create or update the issue: what the screenshot shows, the user's words as a quote, app, version, screen,
   device, and the line `bugreport:<id>` so a repeat run can find it. Publish the images (`screenshot` files only)
   to a place the user designated for assets.
7. Write back `issues`, `status` (`processed`, `needs_review` or `error`), `processed_at`, `result`.
8. An empty `text` means "see what is wrong": file an issue only for an obvious defect (clipped text, overlap,
   an error on screen, untranslated strings); otherwise `needs_review`.

Finish with a summary: how many were handled, links to issues, and which went to `needs_review` with the question.
