# Kebloop usage guide

For build and installation instructions, see the [macOS guide](build-macos.md) or [Linux guide](build-linux.md).

## Using Kebloop

- **Option-Space** opens or closes the launcher by default (your saved shortcut is retained).
- Type an app name, alias, quicklink, or filename. Apps and commands appear immediately; indexed files appear underneath. **Up/Down** selects a result; **Return** opens it or brings it forward. The launcher hides as soon as an external action is accepted, without waiting for the destination app to finish launching. Failed launches restore the query with an error unless you have already opened a new launcher session.
- Type math in the same field. Results appear immediately; **Return** copies the answer and closes the launcher.
- **Command-K**, the **Actions** button, or right-clicking a result opens its custom action panel. **Up/Down** selects an action and **Return** runs it; **Escape** closes the panel while keeping your search and selected result.
- **Escape** or an outside click closes the launcher.
- **Command-comma** opens settings. The menu-bar icon also opens the launcher, settings, and a manual app refresh.
- Settings offer Option-Space, Control-Space, Command-Shift-Space, Command-Space, or a recorded launcher shortcut, plus optional launch at login. System shortcuts may need to be reassigned before using the same combination.

## Commands and settings

Type a command name in the launcher, then press Return:

| Command | Behavior |
| --- | --- |
| Clipboard History | Search recent text, images, and rich text; Return pastes into the previous app, Command-Return copies, and Command-Shift-Return pastes plain text. Trash removes an item; Clear… removes all after confirmation. |
| Quicklinks | Browse saved links. Links also appear directly in root search by name. |
| Web Search | Search the web using a configured template; the destination opens only after you choose the result. |
| Apple Shortcuts | Browse the shortcuts selected in Settings → Apple Shortcuts. |
| Profiles | View and switch saved settings profiles. |
| Emoji & Symbols | Open the searchable emoji grid with categories and recents; click or Return pastes an emoji; Command-Return or the Copy button copies it. Arrow keys navigate. |
| Browse Commands / Help | Search built-in commands, saved quicklinks, selected Apple Shortcuts, current shortcut assignments, and feature availability. |
| Welcome to Kebloop | Replay the skippable first-run choices for login startup, clipboard history, and optional Siri access. |
| Open Settings | Configure Kebloop without using its menu-bar icon. |
| Shut Down… | Type `shutdown`, `power off`, or `turn off`, then Return to open the macOS shutdown confirmation. Confirm there to turn off your Mac, or cancel. |

Within clipboard and quicklink search, Escape or the back button returns to root search. Lists scroll; arrow navigation keeps the selected row visible.

**Quicklinks:** Settings → Quicklinks creates, edits, and removes named `https://` or `http://` URLs and absolute or `~/` file/folder paths. An optional one-word keyword accepts a query after it; templates substitute percent-encoded text for `{query}`. Unsupported schemes, invalid templates, duplicate keywords, and empty names are rejected.

**Aliases:** Settings → Aliases assigns an alternate search name to an app. Exact aliases outrank exact app names: Ghostty with alias `terminal` appears above Terminal. Aliases persist and duplicate aliases are rejected.

**App shortcuts:** An app shortcut focuses or launches its app; pressing it while the app is frontmost hides the app. Settings → App Shortcuts lets you search an installed app and record a physical key combination containing Command, Option, or Control. Assignments persist across restarts. Duplicate assignments, launcher conflicts, and unavailable system shortcuts produce feedback. Recording temporarily releases global shortcuts and restores them when finished or cancelled.

**Command shortcuts:** Settings → Command Shortcuts assigns global shortcuts to built-in commands, saved quicklinks, and selected Apple Shortcuts. These use the same conflict checks as app shortcuts. Removing a quicklink or deselecting an Apple Shortcut removes its command binding. Settings → Help shows the current assignments; its shortcut-hints choice controls the hints shown beside launcher actions.

**Search and appearance:** Settings → Search enables or disables app, file, link, and built-in-command results; chooses searchable folders; excludes folders by path; hides selected apps; and manages pinned favorites. The blank launcher shows up to four recently used apps and updates as you switch between apps. Folder exclusions respect path boundaries, so excluding `~/Documents/Private` does not hide `~/Documents/Privateer`. Reset Search Settings restores search defaults and removes pinned favorites. Settings → Appearance selects system, light, or dark appearance; text size; panel width; row density; transparency; and pointer, active-window, or selected-display placement. Reduced transparency follows the macOS accessibility preference, and an unavailable selected display falls back to the pointer display.

**Parameterized quicklinks and web search:** Settings → Quicklinks accepts an optional one-word keyword. Type the keyword followed by text to pass an argument, such as `gh kebloop`; `{query}` in a URL template is replaced with percent-encoded text. Web search templates require an HTTP or HTTPS URL containing `{query}` and show a preview in settings. Unmatched text offers a web-search result only when a valid template is configured; opening the destination requires selecting that result.

**Apple Shortcuts:** Settings → Apple Shortcuts refreshes the shortcuts available on this Mac and lets you choose which appear in Kebloop. You can run a selected shortcut with optional text input; a shortcut can be cancelled from settings. Kebloop uses macOS's `shortcuts` command-line tool. macOS may request permission on first use, and shortcuts missing on another Mac are reported as unavailable.

**Profiles and portable configuration:** Settings → Profiles creates, duplicates, renames, switches, exports, and deletes profiles. Each profile contains links, aliases, command bindings, pins, and search and appearance preferences; at least one profile is always kept. Login startup and clipboard privacy remain global. Settings → Configuration exports configuration as JSON, or imports it with a preview and explicit merge or replace choice. Replace saves a backup first. Clipboard contents, credentials, caches, and usage history are excluded. The preview reports malformed or unsupported files, conflicts, unavailable paths or apps, and Apple Shortcut names that may be missing on another Mac.

**First run and help:** The short welcome screen lets you choose login startup and clipboard recording, and offers Accessibility access for direct Siri text submission as an optional choice. Skip or finish the walkthrough to dismiss it; type `welcome` or open Settings → Help to replay it or browse commands. Help searches current shortcut assignments and selected links, and reflects disabled clipboard recording or an empty Apple Shortcuts selection. You can hide shortcut hints there without removing your assignments.

**Clipboard:** Text copied after Kebloop starts is recorded locally; the existing clipboard is not ingested on startup. Duplicate text moves to the front, and entries larger than 100 KB are skipped. Concealed, transient, autogenerated, and password-marked clipboard content is excluded. Settings → Clipboard pauses recording or clears saved history. Use a row’s trash button or Command-Backspace to remove an item. Clear… or Command-Shift-Backspace opens a confirmation to clear all saved history. Image and rich-text history, pins, and retention settings are described below.

**Files:** Filename search runs directly from root search, with apps above files and no separate command to open. A 35 ms debounce starts Spotlight searches; cached query snapshots appear immediately while narrowing or revisiting a query, and new results stream during gathering. Hidden paths, app package contents, `~/Library`, and `node_modules` are excluded. Temporary directories, editor backup/swap files, and partial downloads are also excluded. Git repositories are checked against their `.gitignore` rules before either cached or fresh results appear, including nested rules, negations, worktrees, and configured excludes. This uses local `/usr/bin/git` (provided by Xcode or Command Line Tools); tracked files follow Git’s own ignore semantics. Checks run on a worker queue and rule changes apply on the next search. Exact names and prefixes rank before substring matches, with a boost for Documents/Desktop/Downloads/Public. Results depend on Spotlight indexing and macOS access restrictions. This is filename search, not full-content search; the service keeps up to 40 results per query and root search displays up to 12.

## New files in Finder (macOS)

Opening **New File** or its settings while the Finder extension is disabled shows an alert with **Open Extension Settings** and **Not Now**. Kebloop rechecks when you return from System Settings, so enabling the extension clears the warning without repeated prompts.

Search for **New File** to create a file in a chosen folder. Settings → **New File** manages file types, menu labels, default filenames, and starter templates. Text files are enabled initially; Markdown, JSON, shell, environment, YAML, gitignore, HTML, and valid rich-text presets are also included. Add any custom extension, such as `tsx` or `toml`. Drag rows or use the arrows to reorder them. The first enabled type is the toolbar’s first action. All types can be disabled, and right-click actions can be grouped under a **New File** submenu.

Build and install the app with `scripts/install-app.sh`, then launch it once. Enable **Kebloop New File** in **System Settings → General → Login Items & Extensions**. On macOS 27 it may appear under **File Providers**; on earlier versions look under Finder or Added Extensions. Settings → New File also has an **Open Extension Settings** button. In Finder, choose **View → Customize Toolbar…** and add **New File**. Finder right-click menus create files in the targeted folder; the toolbar dropdown lists enabled types and opens customization. macOS may hide third-party context menus in iCloud Drive; use the toolbar there.

Files are created with the configured UTF-8 template and revealed in Finder. Existing items are preserved: `New Text File.txt`, `New Text File 2.txt`, and so on. Leave the default filename blank for `.env` or `.gitignore`; subsequent copies use `.env 2`, etc. Typing `data.json` as the default filename does not double the extension.

New File preferences are global and stored in `~/Library/Application Support/Kebloop/new-file.json`, outside profiles and portable configuration exports. The sandboxed Finder extension reads that file for each menu, so saved changes apply immediately. Like [NewFile](https://github.com/mariusgm/newfile), which inspired this feature, the locally distributed extension uses filesystem sandbox exceptions for user folders, mounted volumes, and temporary folders; macOS privacy permissions still apply.

Searching **settings** or **preferences** (also **ustawienia** or **preferencje**) places the macOS System Settings app above Kebloop’s settings command. Use **kebloop settings** or **open settings** to go directly to Kebloop settings. Hidden apps and disabled app search remain respected.

## AI handoff

Settings → General → AI provider selects **OpenAI (ChatGPT)**, **Claude**, or **Local (Siri)**. Type a query in root search and press **Tab**, or click the compact Ask button. Your selection persists across restarts.

ChatGPT opens with your query filled in using a prompt-bearing URL. Claude also receives the query in its URL; signing in may be required. Siri opens a new conversation, fills the native query field, and submits it directly. Enable Siri and Type to Siri, then allow Kebloop under System Settings → Privacy & Security → Device Control and Data Access (Accessibility on older macOS) once. Development builds use an available Apple Development signing identity to preserve grants across rebuilds; set `KEBLOOP_SIGNING_IDENTITY` to choose one. Without a signing identity, the ad-hoc fallback requires renewing the grant after each rebuild. No API keys are required.

Finder is indexed explicitly from CoreServices, alongside the user-facing CoreServices applications, so it appears in app search.

AI handoff text is marked transient so Kebloop does not add it to clipboard history. Blank queries and modified Tab shortcuts keep their normal behavior. If a destination fails to open, the launcher restores the query and shows an error.

## Calculator

Examples: `2*(3+4)`, `2^10`, `sqrt(81)`, `abs(-2)`, `round(2.6)`, `15% of 200`, `20% off 80`.

Supports `+ - * / ^`, parentheses, unary signs, scientific notation, `pi`, `e`, and decimal commas or dots. Powers associate right to left; `-2^2` is `-4`. `%` is a fraction: `200 + 10%` is `200.1`; use `10% of 200` for `20`. Functions take one argument. Unit/date calculations and cached currency conversions are described in the conversion guide.

Calculations use Double and display up to 16 significant digits with insignificant floating-point noise suppressed. Clipboard output uses the same ungrouped decimal-dot representation. Expression/token/depth limits bound evaluation; unfinished expressions stay quiet.

The panel uses native Liquid Glass on macOS 26+, with interactive glass on macOS 27. Older supported releases use a native popover material. The launcher has no branding or keybinding footer.

**Background lifecycle:** Command-Q hides Kebloop’s interface without quitting. Closing all windows leaves it running in the menu bar. The welcome screen asks whether to launch at login; macOS may require approval in System Settings → General → Login Items. An explicit menu-bar Quit command remains available, and system shutdown/logout can terminate the app normally.

## App discovery and storage

Scans `/Applications`, `/System/Applications`, `~/Applications`, and the system Cryptex application directory (Safari), including organizational subfolders. App bundles are not traversed for embedded helpers; hidden and background-only apps are excluded. Settings can hide chosen applications from launcher results. Cached results appear immediately; scans run in the background on startup, each launcher opening, every five minutes, and manual refresh. Native workspace icons are cached directly and prewarmed in small yielded batches; visible icons take priority.

Search matches exact names, prefixes, word prefixes, and fuzzy subsequences, with a small usage boost. File results are limited to the folders selected in Settings → Search, then filtered by user exclusions and built-in temporary and package rules. App metadata is cached in `~/Library/Caches/Kebloop/application-index.json`; shortcut preferences, profiles, app bindings, aliases, quicklinks, emoji recents, and launch counts use UserDefaults. Clipboard text history is stored in `~/Library/Application Support/Kebloop/clipboard-history.json` with owner-only permissions. No Accessibility permission is needed for local search, clipboard, links, or app shortcuts; direct Siri text submission requests it only if chosen.

## Verification

Release XCTest coverage checks matching/ranking, duplicate names, calculator grammar, invalid input, precision, emoji search, quicklink validation/persistence, clipboard limits/deduplication/privacy/persistence, file-query cancellation/caching/ranking, alias priority/persistence, clipboard removal, Carbon shortcut event routing, and AI provider persistence/clipboard handoff/target selection. A synthetic 1,000-app ranking benchmark averaged approximately 9 ms on the development Mac. This measures ranking, not full input-to-render latency or parity with Raycast.

Native UI smoke checks covered app/calculator workflows, Settings search, creating and opening a quicklink, recording/copying clipboard entries, finding an indexed file, emoji search/copy, and the app shortcut recorder. App-scoped UI automation does not deliver system-wide Carbon hotkey events, so physical keyboard invocation of global shortcuts needs a manual check; native registration and Carbon event-routing tests pass. Multiple displays, full-screen Spaces, VoiceOver, login startup, and the under-100-ms open target still need broader device testing.

## Everyday utilities (milestone 3)

### Clipboard retention, pins, and formats

Settings → Clipboard contains a 1–200 unpinned item limit, retention in days (0 keeps entries indefinitely), source app exclusions by bundle identifier, and 15-minute/one-hour recording pauses. A pause deadline survives relaunch. Privacy controls remain global across profiles. The source is approximated using the foreground app when polling; background writers and rapid app switching cannot be attributed reliably. Sensitive pasteboard markers are checked for text, images, and rich text.

In Clipboard History, select an entry and press ⌘K to copy, pin/unpin, or remove the selected item. Removing an item keeps the current search query and selects a remaining result. Up to 50 pins are exempt from count/age retention. Clear History removes **all entries, including pins and attachment files**. Old text-only history migrates without losing text. Image previews load on demand; copying restores saved image/RTF/HTML formats plus plain text when available. Attachments have a 5 MiB per-entry and 50 MiB aggregate budget; unsupported or oversized payloads are omitted, with plain text retained where possible. Missing/corrupt attachments are discarded and orphan files are cleaned up.

### Snippets

Settings → Snippets manages named text. Use explicit placeholders such as `Hello {name}, your order {order_id} is ready.` Names start with an ASCII letter and contain letters, digits, or underscores; repeated placeholders share a value. Search the snippet title or open the Snippets command. Return prompts for each value, then shows a selectable preview. Cancel leaves the pasteboard unchanged. Copy needs no permission. Insert copies first and pastes into the previous application when Accessibility is already allowed; otherwise it explains how to enable it and retains the copy fallback. Optional keyword expansion uses an explicitly enabled local typing monitor; it is off by default. Snippets are included in configuration/profile export, merge, replace, and switching.

### Conversions and dates

See [supported conversion/date syntax](conversions.md). Results appear alongside calculations and Return copies the answer. Units, dates, durations, and time zones work offline. Currency conversions use cached rates and refresh over the network when needed.

### Language and keyboard layouts

English and Polish UI resources ship with the app and follow macOS preferred languages (including the per-app language setting). Stable English command names remain searchable alongside Polish aliases, for example `settings` / `ustawienia`, `clipboard` / `schowek`, and `help` / `pomoc`. Conversion numbers and dates use locale formatting. Input composition bypasses launcher action keys while marked text is active. Shortcut recording uses the current event’s characters with stable hardware key codes, preserving assignments across layout changes. Native VoiceOver, Polish/non-US layout, IME, and longer-text checks are recorded separately from unit coverage; not all combinations have been verified.

For community translations, add `<language>.lproj/Localizable.strings` beside the English catalog in `Sources/Kebloop/Resources`, retain every English key, translate only values, and preserve placeholder syntax and shortcut symbols. Wrap new static UI strings with `L(...)`, add matching keys to both current catalogs, build with `scripts/build-app.sh` (which packages the resource bundle), and review the UI at large text sizes. User-defined names, stable IDs, paths, executable arguments, and extension protocol fields must never be translated. Runtime diagnostics and user/extension-provided text may retain their original language. Right-to-left languages require a native layout audit before release.

## User automation (milestone 4)

Settings → Script Commands lets you select a local executable/runtime, add literal arguments (one per line), set a timeout, and explicitly enable a reviewed command. Search its title to run it; a separate output window offers cancellation and copyable output. Settings → Extensions imports versioned manifests, lets you review executable/arguments, enable/disable/remove extensions, and edit nonsecret preferences. Enabled extensions appear in root search; opening one presents its native search/list/detail/action interface.

See [automation API, trust model, templates, and examples](automation.md). Imported configuration disables scripts and extensions in every profile until reviewed. Import never executes code. Metadata and literal arguments are portable, so never store secrets there. Credential fields are unsupported; extension preferences remain local and are excluded from exports. Local subprocesses run with your account’s privileges, including filesystem/network access. Process isolation keeps the UI responsive; it is not a sandbox. Core launcher workflows remain offline and usable when an extension fails.


## Direct paste, app controls, and system commands

In Clipboard History, Return pastes the saved formats into the application active before opening Kebloop. Command-Return or Actions → Copy retains the copy-only workflow. Command-Shift-Return or Actions → Paste as Plain Text removes formatting when a text representation exists. Emoji Return/click pastes; Command-Return or the Copy button copies. Direct insertion needs Accessibility permission and skips secure input. If permission, foreground focus, or the clipboard changes, insertion is cancelled with feedback; a successful copy remains available for manual paste. Snippet Insert uses the same focus checks.

Running apps show a Running label. Their action menu offers Hide, Quit, Force Quit, and Restart. Force Quit asks first; normal quit/restart lets the application handle unsaved documents, and restart stops if the application has not terminated within ten seconds. App hotkeys toggle focus/hide; launching from search continues to open the app normally.

Type Lock Screen, Sleep, Restart, Log Out, Toggle Mute, or Toggle Appearance. Restart and log out use macOS confirmation; shutdown keeps its existing confirmation. Lock requires Accessibility. Sleep and system appearance may require macOS Automation access to System Events. Command shortcuts can be assigned to each action. Actions report failures rather than claiming success.

## Window management

Use launcher commands for left/right/top/bottom halves, four corner quarters, left/center/right thirds, left/right two thirds, maximize, center, restore, and previous/next display. Launcher commands arrange the focused window of the app active before Kebloop opened; global window shortcuts act directly on the active app.

Open **Settings → Window Management** to record or remove each global keybinding. **Use Suggested Shortcuts** fills unassigned actions with Control–Option shortcuts: arrows for halves, U/I/J/K for quarters, D/F/G for thirds, E/T for two thirds, Return to maximize, C to center, Delete to restore, and Shift–Left/Right for displays. Existing bindings are preserved and conflicts with the launcher, apps, other commands, or macOS are skipped and reported. These bindings also appear in Command Shortcuts and are saved with your configuration.

Accessibility permission is required on use; the settings page shows its status and links to System Settings. Full-screen, minimized, modal-sheet, and fixed-size windows are skipped. Positions use the display's usable bounds, excluding the Dock/menu bar. Restore returns to the frame saved before the first arrangement; moving between displays clamps the window to the destination. Display switching requires at least two displays.

## Calculator history and snippet defaults

Copying a calculator result adds it to Calculator History. Typing alone never records a calculation. Open Calculator History to search expressions/results, copy a saved answer, or use Actions → Clear Calculator History. History is local and excluded from portable profiles/configuration.

Snippets accept `{name:friend}` as a default value and `{date}`, `{time}`, or `{clipboard}` as values resolved locally when invoked. Repeated prompted values are shared; dynamic values cannot have defaults. In Settings → Snippets, assign an optional keyword such as `;addr` and explicitly enable keyword expansion. Typing the keyword followed by a space replaces it only when all prompted values have defaults. Otherwise the typed text stays untouched. The monitor uses a bounded in-memory tail, clears it on focus/navigation/app changes, ignores its own generated events, and skips secure input. Its opt-in remains global and is excluded from configuration/profile export.

## Additional macOS workflows

The empty launcher shows a bounded set of everyday command suggestions alongside your configured apps and favorites. Every command remains available through search and Browse Commands. Search for these command names in the launcher, Browse Commands, or the command shortcut settings:

| Command | Behavior |
| --- | --- |
| Search Windows | Search accessible window titles across running apps and raise a selected document. |
| Search Menu Commands | Search enabled commands in the app you used before opening Kebloop. |
| Calendar and Meetings | Opt into calendar access, choose calendars, and see the next eligible meeting. |
| Join Next Meeting | Open the next meeting's conferencing link explicitly; calendar setup is available if needed. |
| Selected Text Actions | Correct grammar, rewrite, translate, or summarize the selection, then review the result before copying or replacing. |
| Floating Markdown Notes | Browse, preview, and edit notes inside the floating launcher. |
| New Note | Start editing a new note immediately; also available with ⌘N in the launcher. |
| Dictionary Lookup | Look up a word inside the launcher, with native Dictionary fallback. Type `define word` for direct access. |
| Dictation | Record, review, copy, and insert inside the launcher using keyboard shortcuts. |
| Import Raycast Export | Preview JSON snippets/quicklinks, choose categories and items, and preserve conflicting existing settings. |
| Raycast Compatible Commands | Review supported scripts and standalone no-view JavaScript extensions; imports remain disabled pending review. |
| Saved Window Layouts | Capture movable windows across running apps and restore an arrangement with a partial-failure report. |

Window/menu search, layouts, and selected-text reading use Accessibility only when invoked. Disappearing or unsupported windows produce feedback. Layouts match application bundle identifiers and exact window titles, including an ordinal for duplicate titles. Missing applications and documents are skipped; restoring never launches applications or opens documents. Frames are relative to the original display's usable area, with a fallback to an available display when the original one disappears.

Calendar access is off until you choose Allow Calendar Access. Calendar choices are local to this Mac. Declined, canceled, all-day, and finished events are excluded. Meeting links are read from event URL, location, and notes. No event is created and no meeting opens automatically.

Selected-text reading uses Accessibility directly and preserves the clipboard. Secure fields and secure input are excluded. Choose a provider before processing: local Ollama requires an installed, running service and model; OpenAI and Anthropic require your own API key. Cloud options send the selected text to that provider only when you invoke an action. API keys live in macOS Keychain and are excluded from configuration exports. Instructions and selected content are sent separately. Replacement is explicit and rechecks the original application and selection; a copy remains available when insertion fails.

Notes are UTF-8 `.md` files under `~/Library/Application Support/Kebloop/Notes`. Edits save automatically with atomic file replacement and recovery drafts. Recovery is offered on reopening when a draft differs from the saved file; choose Restore or Discard. Export writes a standalone Markdown file. Notes are local content and are separate from portable configuration and profiles.

Dictation requests microphone and Speech Recognition permission only when you start recording, requires on-device recognition support for the chosen language, and shows its recording state. Audio is not sent to a cloud fallback. Stop recording and review the transcript before inserting into the previous app; Copy remains available if insertion cannot proceed.

Raycast compatibility has deliberate format and API limits. See [supported exports, scripts, and exclusions](raycast.md). Imported typing triggers are omitted, and scripts are disabled until reviewed. Kebloop's own export/import format remains supported.

### Keyboard-first notes, dictionary, and dictation

Notes, Dictionary, and Dictation appear in the empty launcher and the menu-bar menu. Their stable commands can also receive global shortcuts in Settings.

- **Notes:** `⌘⇧N` opens the launcher note list. Search or navigate with Up/Down to update the preview beside the list automatically. Scrolling the list previews the next visible note; clicking a note selects its preview. Press Return to edit. `notes search text` filters the list directly. `⌘N` creates a note and starts editing immediately.
- **Floating notes:** notes stay in the same floating Kebloop window. Editing shows the Markdown source beside a live rendered preview, with an Edit/Preview toggle. `⌘K` opens actions for the selected note: Edit, Copy Markdown, Export, and Delete. Return or `⌘E` enters the editor; new notes start blank with the cursor ready to type. Normal typing, selection, copy/paste, and Undo use the native macOS text editor. `⌘Return`, `⌘S`, or Escape saves and returns to preview; Escape from preview closes. `⌘W` saves and closes, `⌘N` saves and creates another blank note, and `⌘P` saves and returns to the launcher note list. `⌘F` finds text within the current note using the native find bar, `⌘G` / `⌘⇧G` move between matches, and Escape dismisses the find bar first. `⌘⇧E` exports; `⌘Backspace` deletes the selected note immediately in the note list or preview and retains normal line deletion while editing. Choosing Delete Note from the actions menu also deletes immediately. Recovery uses `⌘⇧R` to restore and `⌘⇧D` to discard. Failed saves retain the draft and prevent switching or closing.
- **Dictionary:** select Dictionary, type a word, and press Return, or type `define word` in root search. `⌘C` copies the definition when no text is selected; existing selections retain normal copy behavior. `⌘O` opens native Dictionary. Escape returns to root search.
- **Dictation:** select Dictation, then `⌘Return` starts or stops recording. `⌘E` focuses the transcript editor, `⌘⇧C` copies, and `⌘⇧Return` inserts into the previous app. Escape cancels active recording; a second Escape returns to root search. Closing the launcher cancels recording. Audio capture still requires explicit Start and system consent.
