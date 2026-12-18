---
description: Upload media and schedule or publish a post with Creasion
argument-hint: "[path to video or image] [what to post]"
---

Create a social media post with Creasion. Follow the `creasion` skill for tool names, platform rules and safety guardrails.

User input: $ARGUMENTS

1. **Media (optional).** If the input names a local file, check that it exists. If the user wants media but named no file, ask for its path.
2. **Accounts.** Call `list_accounts` and show the connected accounts. Ask which ones to post to, unless the input already says.
3. **Draft.** Write the caption. If a YouTube account is chosen, also write a `video_title` of 100 characters or less. Apply each platform's rules from the skill.
4. **When.** Ask whether to publish now or schedule, and for what date, time and time zone.
5. **Confirm.** Show the caption, the YouTube title, the target accounts, the schedule time and any X cost. Wait for the user's explicit approval. Change the draft if they ask.
6. **Upload.** After approval, upload each file:
   `"${CLAUDE_PLUGIN_ROOT}/skills/creasion/scripts/upload_media.sh" "<file_path>"`
   Use the `MEDIA_ID=` value it prints. If it fails or times out, show the error and suggest a compressed MP4.
7. **Post.** Call `schedule_post`, or `publish_post` only if the user confirmed publishing now.
8. **Report.** Call `get_post_status` and tell the user the result. Remind them that scheduled posts are edited or cancelled in the Creasion web dashboard.
