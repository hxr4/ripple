# Ripple 3.4 privacy and security review

29 December 2026 · Source review and local regression tests · Baseline v3.0.0

The review covered the app’s capture, retention, output, screenshot, permission and packaging paths. It did not include an independent penetration test, legal certification, traffic monitoring, a review of macOS internals, or an assessment of a particular employer’s deployment.

| Finding in 3.0 | Change in 3.4 | Remaining exposure |
| --- | --- | --- |
| Opening an empty picker could import an earlier or paused copy. | Removed forced reads. Filtered text capture defaults on. Launch, resume and wake establish a new baseline. Manual and paused choices persist. | Explicit save still reads the current clipboard. |
| Unmarked credentials could enter history. | With Privacy Mode on, reject common credential patterns, recognized password-manager sources, concealed types and multiple items before adding a clip. | Unmarked passphrases, unfamiliar formats and misleading source metadata can defeat heuristics. |
| Images and hidden HTML or RTF content could be retained silently. | Require explicit image save or ⇧⌘S for formatting. Check supported raw formatting as text. | Encoded or visual secrets may evade detection. |
| The write path inserted screenshot selections and OCR results into history. | Only capture admits new clips. Screen OCR output before copying. Release screenshot lists on tab change and skip symbolic links during enumeration. | The system clipboard still gets requested output. A file can change after enumeration. |
| Pins and history could last for the entire process lifetime. | Expire ordinary entries after an hour by default and clear them on sleep. Keep temporary pins only until quit. Encrypt explicitly permanent pins with a separate Keychain key. | Timers may be delayed. Clearing references cannot guarantee zeroization. |
| Paste delivery can race with focus changes. | Retain process and clipboard checks. Users can operate in copy-only mode. | A field can change in the same process. |
| Readable clips remained in memory while the picker was closed. | Use CryptoKit AES-GCM with fresh session keys, a separate HMAC index and a temporary picker model. | A live process can access keys. The OS clipboard, visible picker and in-flight buffers remain readable. |
| The debug launch option wrote permission status to preferences. | Removed the diagnostic write. | macOS retains permission and login settings. |
| Installer identity cannot be verified through Developer ID. | Publish checksums and source. Document the limitation. | Developer ID signing and notarization remain outstanding. |

## Permanent pins in 3.4

Each slot uses a fresh Secure Enclave P-256 key restricted to private-key use with [the current biometric set](https://developer.apple.com/documentation/security/secaccesscontrolcreateflags/biometrycurrentset). Ephemeral ECDH and HKDF-SHA256 derive a separate AES-GCM key bound to the slot UUID. The outer encrypted catalog stores the wrapped device handle, ephemeral public point, ciphertext and metadata. The picker never needs the inner key. Replacing the file with an older valid copy can roll back changes. The design provides no recovery from new enrollment or lost keys.

Protected text uses direct Accessibility insertion after checking the destination process and element. A compromised app can lie about focus. Protected images use the clipboard briefly. Screen Shield is a manual control because [Apple’s legacy window flag](https://developer.apple.com/documentation/appkit/nswindow/sharingtype-swift.enum/none) cannot guarantee capture exclusion.

## Release hardening

The catalog contains an HMAC-SHA256 tag for each protected value. Format 3 uses CryptoKit key agreement with a separate Secure Enclave key to derive the comparison key. Only the device-bound handle and public peer are stored with the catalog. The payload keys still require biometric authorization. Older backups, a compromised unlocked Mac and process memory remain risks. Existing collections are verified with Touch ID before replacement. If the comparison data is unavailable, collection waits and macOS copy and paste remain available.

Use secure entry to avoid the original clipboard copy. Exclusions supplement source markers. Direct entry does not establish trust in a destination. Image delivery requires a separate opt-in. Screen Shield also pauses collection. No capture flag prevents all screenshots.

## How to verify

The isolated test binary uses a software key fixture under RIPPLE_TESTS. Distribution builds use only Secure Enclave keys. Run `./scripts/test-hardware.sh` with Touch ID enrolled to verify unauthenticated decryption is denied. On a real Mac verify that canceling authentication sends nothing, a successful text paste leaves the clipboard unchanged, reselection prompts again, focus changes cancel delivery, and slot assignments survive relaunch. Use harmless text only.

Run `./scripts/test.sh`. It uses isolated pasteboards and generated images. Tests cover the default, startup baseline, preference persistence, encrypted storage round trips, overlapping sleep events, pause, resume, ignored markers, password-manager metadata, mixed representations, common synthetic credentials, explicit formatting, retention, pins, clearing, OCR, output isolation and normal clips. Run `./scripts/package.sh` to build and compare both expanded downloads with the signed app. Review [Privacy.swift](../Sources/Ripple/Privacy.swift) for the exact rules. The tests are regression checks, not a measurement of real-world detection accuracy.

For a manual check, use disposable examples. Confirm that opening the picker does not import existing clipboard text, that ⌘S admits an ordinary note and rejects a labeled password, and that enabling automatic collection skips the preceding copy. Check that display sleep clears ordinary history, preserves pins, and restores Privacy Mode. Confirm only permanent pins survive a relaunch. Copy a synthetic labeled password and confirm that ⌘V pastes it normally without a new history row. Check both copy-only and automatic paste paths with a scratch document.

## GDPR considerations

The design applies data minimisation, purpose limitation, limited retention and local controls, informed by [GDPR Articles 5, 25 and 32](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng/) and [EDPB guidance on data protection by design and by default](https://www.edpb.europa.eu/system/files/documents/files/file1/edpb_guidelines_201904_dataprotection_by_design_and_by_default_v2.0_en.pdf). Local processing alone does not establish compliance.

Before organizational deployment, determine which law applies, identify the controller and any processors, establish a lawful basis for each purpose, and document any sensitive-data conditions. Provide appropriate notices and contact details, define access, deletion and incident handling, review recipients and international transfers, and assess whether a data protection impact assessment is required. Consider separate processing for downloads, support, or a future website. Have the responsible organization review these decisions with qualified privacy counsel. No audit badge or compliance certification is claimed.

## Certification scope

Ripple has no GDPR certification. Under [Articles 42 and 43](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng/), voluntary certification applies to specific processing operations of a controller or processor. It does not grant a general license to software or remove legal duties. Identify the responsible entity, jurisdiction and processing in scope before choosing a mechanism from the [EDPB register](https://www.edpb.europa.eu/registers/register-of-consistency-and-of-accountability-tools/certification-mechanisms-and-data_en). A qualified certification body or competent authority assesses eligibility and evidence.

For this project, separate device-local clipboard use from maintainer-controlled support records, distribution and any future website. Inventory data flows, purposes, retention, notices, access controls, rights handling, incident response and third-party agreements. An independent review of these controls is a practical first step. Do not use a seal or describe Ripple as certified without an applicable award.
