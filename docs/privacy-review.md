# Ripple 3.1 privacy and security review

28 December 2026 · Source review and local regression tests · Baseline v3.0.0

The review covered the app’s capture, retention, output, screenshot, permission and packaging paths. It did not include an independent penetration test, legal certification, traffic monitoring, a review of macOS internals, or an assessment of a particular employer’s deployment.

| Finding in 3.0 | Change in 3.1 | Remaining exposure |
| --- | --- | --- |
| Opening an empty picker could import an earlier or paused copy. | Removed forced reads. Session-only automatic text capture requires confirmation and starts at the current change counter. | Explicit save still reads the current clipboard. |
| Unmarked credentials could enter history. | Reject common credential patterns, recognized password-manager sources, concealed types and multiple items before adding a clip. | Unmarked passphrases, unfamiliar formats and misleading source metadata can defeat heuristics. |
| Images and hidden HTML or RTF content could be retained silently. | Require explicit image save or ⇧⌘S for formatting. Check supported raw formatting as text. | Encoded or visual secrets may evade detection. |
| The write path inserted screenshot selections and OCR results into history. | Only capture admits new clips. Screen OCR output before copying. Release screenshot lists on tab change and skip symbolic links during enumeration. | The system clipboard still gets requested output. A file can change after enumeration. |
| Pins and history could last for the entire process lifetime. | Expire entries after an hour. Reset on sleep or session deactivation and discard pending screenshot results. | Timers may be delayed. Clearing references cannot guarantee zeroization. |
| Paste delivery can race with focus changes. | Retain process and clipboard checks. Users can operate in copy-only mode. | A field can change in the same process. |
| The debug launch option wrote permission status to preferences. | Removed the diagnostic write. | macOS retains permission and login settings. |
| Installer identity cannot be verified through Developer ID. | Publish checksums and source. Document the limitation. | Developer ID signing and notarization remain outstanding. |

## How to verify

Run `./scripts/test.sh`. It uses isolated pasteboards and generated images. Tests cover the default, opt-in baseline, pause, resume, ignored markers, password-manager metadata, mixed representations, common synthetic credentials, explicit formatting, retention, pins, clearing, OCR, output isolation and normal clips. Run `./scripts/package.sh` to build and compare both expanded downloads with the signed app. Review [Privacy.swift](../Sources/Ripple/Privacy.swift) for the exact rules. The tests are regression checks, not a measurement of real-world detection accuracy.

For a manual check, use disposable examples. Confirm that opening the picker does not import existing clipboard text, that ⌘S admits an ordinary note and rejects a labeled password, and that enabling automatic collection skips the preceding copy. Check that display sleep clears pins and resets automatic capture. Check both copy-only and automatic paste paths with a scratch document.

## GDPR considerations

The design applies data minimisation, purpose limitation, limited retention and local controls, informed by [GDPR Articles 5, 25 and 32](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng/) and [EDPB guidance on data protection by design and by default](https://www.edpb.europa.eu/system/files/documents/files/file1/edpb_guidelines_201904_dataprotection_by_design_and_by_default_v2.0_en.pdf). Local processing alone does not establish compliance.

Before organizational deployment, determine which law applies, identify the controller and any processors, establish a lawful basis for each purpose, and document any sensitive-data conditions. Provide appropriate notices and contact details, define access, deletion and incident handling, review recipients and international transfers, and assess whether a data protection impact assessment is required. Consider separate processing for downloads, support, or a future website. Have the responsible organization review these decisions with qualified privacy counsel. No audit badge or compliance certification is claimed.
