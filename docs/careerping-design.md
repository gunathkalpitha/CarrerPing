# CareerPing design — version 1.1

The user's three HTML references informed this native Flutter redesign. The application ID and database path are unchanged, preserving previous installations and saved jobs.

## UI

- Warm ivory, deep indigo (`#382477`) and coral (`#D16A56`), with a matching dark theme and readable system status bars.
- Locally bundled Outfit for branding/headings and Hanken Grotesk for body text. Their Open Font License files are included under `assets/fonts/`.
- A generated offline home photo, a hero that scrolls away, pinned vacancy tabs and cleaner cards with real scores and deadlines.
- Separate Match rules / Schedule sections, quick presets, removable keyword chips, searchable technology groups, editable aliases, a persistent Preview/Save bar and protection against losing unsaved edits.
- Preview explains complete draft rules against 20 downloaded posts without sending alerts. Saving reclassifies current jobs, preserves saved/read flags and does not issue new alerts for old posts.

## Logic

Categories AND roles/keywords AND technologies must pass. Each populated block supports Any (OR) or All (AND). Technology aliases always use OR within their group and score only once. Empty category/technology selections impose no constraint; select at least one role or technology. Matching uses title and the stored excerpt.

Custom background checks support 15–240 minutes, selected days and optional active hours in Sri Lanka time. Overnight windows belong to their starting day. Manual checks bypass days/active hours but retain quiet-hour and source back-off behavior. Android controls actual timing.

Legacy preferences retain their original OR behavior, all days and unrestricted active hours. The rename resets no saved jobs or settings.

## Generated cover

Tool: built-in `image_gen`; no CLI/API key. Final project asset: `assets/images/careerping-cover.png`. The original generation is preserved; the app uses a workspace copy.

Final prompt:

> Use case: photorealistic-natural. Asset type: CareerPing Android app home cover photograph. Create a polished wide editorial photograph of a calm contemporary software professional's workspace, cropped as a mobile banner. A slim open laptop with a softly blurred abstract screen, a tasteful small plant, a coral ceramic cup and a closed ivory notebook sit on a clean desk near daylight. Deep indigo and muted violet tones with warm ivory highlights and a very restrained coral accent. Composition supports white app text over the left half: leave that half quiet, dark and uncluttered; place the photographic desk scene on the right. Wide horizontal composition, about 2.4:1, premium natural photography, realistic materials, soft lighting, quietly optimistic, suitable for a career app. No people, no text, no letters, no logos, no watermarks, no UI mockup, no floating icons or neon effects.

## Verification

72 automated tests pass; static analysis is clean. Release APKs build for ARM64, ARMv7 and x86-64. Emulator checks cover upgrading with saved data, the new branding, category AND controls, technology search/selection and rule previews. The 48-hour real-phone battery/background acceptance test remains outstanding.
