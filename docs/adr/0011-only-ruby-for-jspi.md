# 11. Only Ruby for JSPI in the Obsidian plugin

- Status: Accepted
- Date: 2026-12-06

## Context

[ADR 6](0006-ruby-without-asyncify.md) put two modules of Ruby in the plugin's `main.js`. The worker runs the one without Asyncify where the engine has JSPI and Asyncify's where it hasn't. Both ADR 6 and [ADR 7](0007-collecting-garbage-between-requests.md) said to revisit this once Safari ships JSPI.

Safari 27 shipped JSPI on September 14, 2026, with iOS 27. Obsidian's desktop app and Android's System WebView are Chromium, which has had it since version 137. Obsidian on iPhone and iPad runs in the system's WebKit, so iOS 27 has it and iOS 26 and older don't.

Asyncify's module is 2.26 MB with gzip and about 2.8 MB in `main.js` as Z85. That's nearly half of Raindown's `main.js` and more than half of each edition's.

## Decision

**`main.js` has only the module without Asyncify.** `scripts/ruby_wasm.rb` always builds it with the JSPI patches. ADR 5's jumps patch is deleted, because only Asyncify's module used it. The smoke test and the jumps suite run once, with Node 26's JSPI.

**Without JSPI the plugin doesn't start.** It shows a notice that stays until it's clicked, saying to update to iOS 27 or later or to update Android System WebView. It logs the same message as an error. The engine refuses to start without JSPI too.

**Phones start Ruby again sooner.** ADR 7 collects garbage only between requests, so Ruby holds about 330 MB after a few notes and more after a heavy one. On mobile the engine starts Ruby again past 384 MB after a pause, or past 640 MB once nothing's waiting for it. Desktop stays at 512 MB and 1 GB.

### Options considered

|             | JSPI only (chosen)                  | Both modules, as ADR 6 left it | Asyncify's module downloaded when needed |
| ----------- | ----------------------------------- | ------------------------------ | ---------------------------------------- |
| `main.js`   | About 2.8 MB smaller                | As it was                      | About 2.8 MB smaller                     |
| iOS 26      | Doesn't run and says why            | Runs slower                    | Runs after one download                  |
| To keep up  | One patch and one toolchain         | Two patches and two toolchains | Two patches and a download to host and verify |

## Consequences

- Every plugin downloads about 2.8 MB less. Raindown's `main.js` drops from 5.9 MB to about 3.1 MB and each edition's to about 2.2 MB.
- iPhones and iPads on iOS 26 or older can't run the plugins until they update.
- Phones run Ruby without Asyncify for the first time. That's 1.5 to 2 times as fast as Asyncify's, but with less memory to spare, so they start it again sooner.
- The build compiles Ruby once and not twice.

## Revisit when

- **Phones run out of memory with a heavy note.** Lower the mobile limits, or spill pointers on mobile as ADR 6 did.
- **Many people ask for iOS 26.** Download Asyncify's module when it's needed.
