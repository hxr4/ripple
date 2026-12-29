# Release checks for Ripple 3.4.0 • build 10

Reviewed on Apple silicon with macOS 27.2.1. This is an internal engineering review with synthetic inputs. It does not certify a deployment, guarantee secret detection or replace an independent security assessment.

## What changed since the preview

| Area | Observed result |
| --- | --- |
| Repeated private values | Direct secure entry left the private test pasteboard unchanged. Repeating the exact value after relaunch produced zero searchable ordinary rows, even during a filter exception. Unavailable comparison data paused collection. |
| Capture quality | The prior SSH password argument, custom authentication header and verification-message fixtures were skipped. Ordinary commands, hostnames and UUIDs were accepted. An unknown four-word passphrase still looks like ordinary prose. Use secure entry before copying it. |
| App exclusions | An excluded source marker was skipped for automatic and manual capture. The setting persisted and removing the exclusion restored capture. Attribution depends on the foreground app and available metadata. |
| Pin management | The isolated suite exercised direct creation, confirmation and cancellation, stable slots, encrypted storage, a missing key, migration and tamper rejection. A failed or canceled conversion left the example file intact. |
| Hardware | A throwaway Keychain service supported save and reopen in separate processes. The test entry was deleted. The Secure Enclave denied noninteractive access. Successful unlock and migration fixtures in the automated suite use a software test key. |
| Image transfer | Disabled by default. With opt-in simulated on a private pasteboard, markers, timed cleanup, cancellation and preservation of a newer copy passed. Another process can still access the image while present. |
| Screen Shield | The isolated picker closed, the setting persisted, and capture stopped while shielded. The next ordinary copy after returning was accepted. Do not rely on automatic detection for every meeting app. |
| Search | A single synthetic two-term search across 80 clips of about 65 KB each took around 17 ms compared with 186 ms on the preview. This is a local measurement, not a performance guarantee. |
| Developer tools | All nine actions passed on benign inputs with privacy filtering enabled. A decoded credential assignment was rejected. |
| History and UI | The isolated keyboard and offscreen checks covered navigation, pin restrictions, preview, rename, copy, Return, deletion, image filtering and 24 recent screenshots from 27 generated files. Time and sleep transitions were simulated. |
| Distribution | The local PKG and ZIP extracted to the installed app. Checksums, bundled policy and strict ad hoc signature verification passed. Gatekeeper rejected the ad hoc app and unsigned installer. No notarization was attempted. |

## Scope and limitations

The regression suite uses isolated pasteboards. One local post-install run stopped at the initial Unicode/deduplication assertion. An unchanged retry and three consecutive repeats passed. The cause was not established. A foreground app can affect capture tests. Source review found no clipboard upload or analytics client. A point-in-time process socket check cannot establish all network behavior.

The suite does not automate a real fingerprint, change enrollment, test every global shortcut conflict, inspect personal pins or exercise a fleet of different macOS versions. Browser and terminal support depends on the target field. Test the intended environment with disposable data before wider use. Keep a recovery copy in a password manager.

See [privacy and security review](privacy-review.md) for the threat model, source references and reproduction commands.
