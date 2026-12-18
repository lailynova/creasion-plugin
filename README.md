# Creasion plugin for Claude Code

Upload videos and images, then schedule and publish posts across your social accounts with [Creasion](https://creasionapp.com), straight from Claude Code.

## What it does

- Lists your connected social accounts.
- Uploads local videos and images to Creasion.
- Drafts captions and YouTube titles that follow each platform's rules.
- Schedules posts, or publishes them now after you confirm.
- Checks post status.

Supported platforms include YouTube, Instagram (including Reels), TikTok, X (Twitter) and Threads, plus any other platform your Creasion workspace connects.

The plugin contains:

| Part | Path |
| --- | --- |
| MCP server `creasion` | `.mcp.json` |
| Skill `creasion` | `skills/creasion/SKILL.md` |
| Upload script | `skills/creasion/scripts/upload_media.sh` |
| Slash command `/creasion-post` | `commands/creasion-post.md` |

## Prerequisites

1. A Creasion account with at least one connected social account.
2. A Creasion API key from your Creasion dashboard.
3. `curl`, and `python3` or `jq` (preinstalled on most macOS and Linux systems).

Set the key in your shell profile (`~/.zshrc` or `~/.zshenv` for zsh, `~/.bashrc` for bash):

```bash
export CREASION_API_KEY="crsn_live_your_key_here"
```

Open a new terminal (or `source` the profile), then start Claude Code. Never commit your key or paste it into a chat.

## Install

In Claude Code:

```
/plugin marketplace add lailynova/creasion-plugin
/plugin install creasion@creasion
```

Restart Claude Code, or run `/reload-plugins`, then check that the `creasion` server is connected with `/mcp`.

### Local development

```bash
git clone https://github.com/lailynova/creasion-plugin
claude --plugin-dir ./creasion-plugin
```

## Usage

Run the guided command:

```
/creasion-post ~/Videos/launch.mp4 announce our new feature
```

Or just ask:

- "List my Creasion accounts."
- "Upload ~/Videos/demo.mp4 and schedule it to Instagram, TikTok and YouTube tomorrow at 9am."
- "What's the status of my scheduled posts?"

Claude always shows the caption, target accounts and schedule time, and waits for your approval before it schedules or publishes anything. Posts to X are billed from your prepaid Creasion credit ($0.02 per post, $0.25 with links), and Claude tells you before posting there.

## Data & network

The plugin talks only to Creasion and to the upload URLs Creasion issues. It sends nothing anywhere else, collects no analytics, and stores nothing on disk outside a temporary folder it deletes when an upload finishes.

| Destination | When | What is sent |
| --- | --- | --- |
| `https://creasionapp.com/v1/mcp` (MCP server) | Listing accounts, scheduling, publishing, checking status | Your API key (as a Bearer token), captions, YouTube titles, target account refs, schedule times, media ids |
| `https://creasionapp.com/v1/media` | Starting an upload (`upload_media.sh`) | Your API key, the file name, content type and size in bytes |
| Presigned upload URL returned by Creasion (Amazon S3) | Uploading a file (`upload_media.sh`) | The media file's bytes. The URL carries its own short-lived signature (300 s); your API key is not sent to it |
| `https://creasionapp.com/v1/media/{id}/confirm` | Finishing an upload | Your API key and the media id |

What the plugin reads on your computer:

- The `CREASION_API_KEY` environment variable, only to authenticate to Creasion. It is never printed, logged or written to a file.
- The media files you ask it to upload, and nothing else.

Creasion handles your data under its privacy policy: https://creasionapp.com/privacy

## Troubleshooting

**`CREASION_API_KEY is not set`.** Export the key as shown above, open a new terminal, and restart Claude Code.

**Large video upload times out.** Upload URLs expire after 300 seconds. For files over about 50–80 MB, or on slow connections, make a compressed web-ready copy and upload that:

```bash
ffmpeg -i input.mov -c:v libx264 -crf 23 -preset medium -c:a aac -b:a 128k -movflags +faststart output.mp4
```

**Editing or cancelling a scheduled post.** The plugin cannot edit or cancel scheduled posts. Use the Creasion web dashboard.

**Editing a published post.** Edit it on the platform itself, for example in YouTube Studio or the Instagram app.

**No location or geotag.** Creasion's MCP tools cannot set a location.

## License

[MIT](LICENSE)

Privacy policy: https://creasionapp.com/privacy
