---
name: creasion
description: Upload videos and images to Creasion, then schedule or publish posts to YouTube, Instagram, TikTok, X, Threads and other connected social accounts. Use when the user wants to post, schedule, cross-post or check the status of social media content through Creasion.
---

# Creasion

Creasion publishes one post to many social accounts. This skill uses two channels:

- **MCP tools** (server `creasion`) for accounts and posts.
- **REST API** (through `scripts/upload_media.sh`) for uploading media files.

Both authenticate with the `CREASION_API_KEY` environment variable.

## 1. MCP tools

| Tool | Use |
| --- | --- |
| `list_accounts` | List connected social accounts as `platform:id` refs. |
| `list_posts` | List recent and scheduled posts. |
| `publish_post` | Publish a post now. |
| `schedule_post` | Schedule a post for a future time. |
| `get_post_status` | Check whether a post is scheduled, published or failed. |

Always call `list_accounts` first. Use the exact `platform:id` refs it returns; never guess or build them yourself.

## 2. Media upload workflow

Upload local files with the bundled script. Never hardcode an absolute path to the script or to the user's home folder.

```bash
"${CLAUDE_PLUGIN_ROOT}/skills/creasion/scripts/upload_media.sh" "<file_path>"
```

On success the script prints `MEDIA_ID=media_...`. Pass that id in the post's `media` list.

The script follows a three-step API contract:

1. `POST https://creasionapp.com/v1/media` returns `media` (the id) and `upload.url` (a presigned S3 URL).
2. `PUT` the file bytes to `upload.url`.
3. `POST https://creasionapp.com/v1/media/{media}/confirm` returns `status: "ready"`.

The presigned URL expires after 300 seconds (`X-Amz-Expires=300`). If the video is large (over about 50–80 MB) or the upload times out on a slow connection, suggest the user makes a compressed, web-ready MP4 copy and retry with that, for example:

```bash
ffmpeg -i input.mov -c:v libx264 -crf 23 -preset medium -c:a aac -b:a 128k -movflags +faststart output.mp4
```

## 3. Platform rules and gotchas

- **YouTube**
  - `video_title` is at most 100 characters. If it is not set, it defaults to line 1 of `content`, with hashtags appended while they fit. Keep line 1 clean and punchy.
  - Custom thumbnails use `youtube_thumbnail_media_id`: a static JPG or PNG of 2 MB or less, uploaded like any media. Keep it out of `media[]`.
- **Instagram Reels**
  - `cover_url` and `thumb_offset` are mutually exclusive: set one or neither.
  - `share_to_feed` is optional.
- **TikTok**
  - `tiktok_post_mode` is `publish` or `draft`.
  - `tiktok_video_cover_timestamp_ms` applies to Direct Post videos only.
- **X (Twitter)**
  - Each post is billed from the user's prepaid credit: $0.02, or $0.25 when it contains links. Always tell the user the cost before posting to any `x:` account.
- **Threads**
  - `topic_tag` is optional: 1–50 characters, with no `.` or `&`.

### Limitations

- The MCP tools cannot edit or cancel a post that is already scheduled. The user must do that in the Creasion web dashboard.
- The MCP tools cannot set a location or geotag.
- To change a post after it is published, the user edits it on the platform itself, for example in YouTube Studio or the Instagram app.

## 4. Safety guardrails

- Before calling `schedule_post` or `publish_post`, show the user the draft caption, the YouTube title if any, the target accounts and the schedule time, and wait for their approval.
- Never call `publish_post` without the user's explicit confirmation in this conversation.
- Never print, echo, log or commit `$CREASION_API_KEY`. Refer to it only by name.
- If `CREASION_API_KEY` is missing, tell the user to set it (see the plugin README) and stop. Do not ask them to paste the key into the chat.
