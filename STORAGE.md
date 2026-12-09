# Storage layout

The [Bug Report](https://siji.dev/app/bugreport) app writes everything to **one private S3-compatible bucket
that you own** (Tigris, Cloudflare R2 or similar). There is no server of ours in between. This page describes
the files in that bucket so that your own scripts or coding agents can read and update them.

## Keys

```
reports/<id>/report.json        the report; written LAST
reports/<id>/screenshot.<ext>   first image (png, jpg)
reports/<id>/screenshot-2.<ext> second image, then screenshot-3, ... (up to 10 images in total)
reports/<id>/original.<ext>     same image without the user's drawing, only if drawn on; original-2, ... for later images
config/apps.json                app to repository mapping, exported by the app
```

- `<id>` is a lowercase UUID, created on the phone. Uploading the same report again overwrites the same keys,
  so retries never create duplicates.
- Images are uploaded first and `report.json` last. A folder without `report.json` is an unfinished upload:
  ignore it. Never treat a report as ready before its `report.json` exists.
- The bucket is private. Do not make it public and do not use presigned links as the only copy of an image.

## `report.json`

JSON, UTF-8, dates in ISO 8601 (UTC). Fields written by the app:

| Field | Meaning |
|---|---|
| `id` | Report UUID, same as the folder name |
| `created_at` | When the report was created |
| `text` | The user's note; may be empty (an empty note means "look at what is wrong on this screen") |
| `screenshot` | File name of the first image, relative to the folder |
| `screenshot_content_type` | MIME type of that file |
| `original_screenshot` | Present only if the user drew on the image: the same image without marks |
| `image_metadata` | Size, color profile and similar; never contains location |
| `extra_screenshots` | Optional list for the 2nd and later images; items have `screenshot`, `screenshot_content_type`, optionally `original_screenshot` and `image_metadata` |
| `source_app` | `bundle_id`, `name`, `version`, `screen`, `detection`, `marker_tag` (all optional except `detection`) |
| `repository` | `owner/name` if the app was mapped to a repository; may be absent |
| `device` | `model`, `os` |
| `status` | `pending` when created |
| `issues` | Empty list when created |

`source_app.detection` says how the app was recognized: `manual` (the user picked it, most reliable), `marker`
(pixel marker from this package), `beacon` (App Group record from this package), `metadata`, or `none`.

The user's drawing (red, yellow, black lines on `screenshot`) marks **where the problem is**; it is not part of
the app's interface. If marks hide something, open `original_screenshot`. Black may have been used to cover
personal data: never copy `original_screenshot` or anything visible only on it to a public place.

### Fields written by an agent or script

| Field | Meaning |
|---|---|
| `status` | `pending` → `processing` → `processed` \| `needs_review` \| `error` |
| `claimed_at` | When processing started |
| `processed_at` | When it finished |
| `result` | Short human-readable outcome, or the question to the user for `needs_review` |
| `repository` | `owner/name` chosen by the agent |
| `issues` | List of `{ "url", "repo", "number", "relation" }`, relation is `new`, `updated`, `regression` or `duplicate` |
| `closed_at` | Set when every linked issue is closed, removed if one is reopened |

Rules for updating: read the whole file, change only the fields you own, write the whole file back. Keep unknown
fields untouched. Use only the status values above: the app hides reports with a status it does not know.

## `config/apps.json`

```json
[ { "bundle_id": "com.example.app", "name": "Example", "repository": "owner/name" } ]
```

The app overwrites this file when the user edits the Apps tab. Read it to map `source_app.bundle_id` to a repository.

## Reading the bucket without the app

Any S3 client works. Use SigV4, region `auto`, the endpoint of your provider and a key that has access to this
bucket only. For example with the AWS CLI:

```bash
export AWS_ACCESS_KEY_ID=...  AWS_SECRET_ACCESS_KEY=...  AWS_DEFAULT_REGION=auto
EP=https://t3.storage.dev                      # Tigris; R2: https://<account-id>.r2.cloudflarestorage.com
aws s3api list-objects-v2 --endpoint-url $EP --bucket BUCKET --prefix reports/ --delimiter /
aws s3 cp --endpoint-url $EP s3://BUCKET/reports/ID/report.json -
```
