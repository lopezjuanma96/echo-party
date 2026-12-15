---
name: playtest-footage-review
description: Use when reviewing a recorded human play session of Echo Party (video with game and voice audio) to turn it into timestamped, actionable findings.
---

# Playtest Footage Review

A human records themselves playing, optionally thinking aloud, and a model
that accepts video and audio (currently `codex` / `gpt-6.3-astra`) reviews
the recording. The goal is evidence a headless test or an MCP playtest cannot
give: where a real player hesitates, misreads, or stops enjoying the game.

Status: not yet trialled. The first session should also record how Codex
receives the video (file path or attachment), what length it accepts, and
roughly what one review costs. Update this skill with what is learned.

## Recording

- Use `gpu-screen-recorder` or OBS (both installed). Record the game window
  at 1280x720 and 30 fps, with the microphone on a separate track if
  possible. Thinking aloud is the most valuable input.
- Keep clips to 5–15 minutes. Split long sessions at run boundaries rather
  than sending one long file; credits run out on long inputs.
- Name the file `YYYY-MM-DD-<commit>-<topic>.mp4`, for example
  `2026-12-20-a1b2c3d-first-look.mp4`, and keep recordings outside the
  repository. They are large and personal.
- If the clip is long, it can be downscaled first:
  `ffmpeg -i in.mp4 -vf scale=960:-2 -r 24 -c:a copy out.mp4`.

## Brief For The Reviewer

The coordinator's prompt must include:

1. The recording path, the commit played, and what changed in that build.
2. The questions this session should answer, for example "Can the player
   tell their hero from the echoes during the Bell Court?"
3. Files to read for vocabulary: `docs/game-design.md` (glossary, intents,
   telegraph colour rule) and `README.md` (controls).
4. That the review is read-only: no code edits.

## What To Look For

- **Readability:** misread telegraphs, damage taken from an attack the player
  never saw, confusion between the hero, echoes, and enemies.
- **Comprehension:** hesitation on modals, the roster screen, or Trial
  panels. Note what the player said, and how long they spent before choosing.
- **Feel:** dead time, repetitive stretches, moments of visible or audible
  excitement or frustration.
- **Bugs:** anything that looks wrong, with the exact timestamp.
- **Interface:** text too small, overlapping panels, information the player
  looked for and did not find.

## Report Format

Return a list of findings, most important first. Each finding has:

- timestamp range (`mm:ss–mm:ss`);
- what happened on screen, and what the player said, quoted;
- a category (readability, comprehension, feel, bug, interface);
- severity (blocks play, causes confusion, minor polish); and
- a suggested change, marked as a suggestion, not a decision.

End with three short sections: what worked, open questions for the designer,
and any moment worth capturing as a regression scenario under
`tests/scenarios/`. Do not make balance claims from one session. Note them as
hypotheses for the bot matrix or more sessions.
