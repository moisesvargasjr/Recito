# Handoff: Listening mode, new home, Live Activity, Duo layouts

Written 2026-12-26 for whoever continues `feat/listening-mode`. Read this, then
the README (features, privacy, architecture) and `RELEASING.md`.

## Where things stand

- Branch `feat/listening-mode`, in the `Recito-listening` worktree next to the
  main checkout. Not merged to `main`; no pull request yet.
- **In TestFlight (Alpha, just Moises):** `alpha/1.1-4`. What changed since
  `alpha/1.1-3` is under "After the first real talk".

## Ground rules

- **Ask before pushing, tagging or merging.** A tag starts a TestFlight build.
- **This repository is public.** Never commit recordings, transcripts of real
  talks, people's names, or Bible text. Tests use invented text.
- The Bible EPUB is never bundled; each person downloads it from jw.org.
- Audio is never saved. Transcripts, verses and notes stay on the device unless
  the person shares them. Anything that sends them elsewhere must be opt-in.
- Keep the home screen's wording neutral. Listening mode is Spanish only for now.
- Deployment target is iOS 16; the widget extension is iOS 17.

## What was built on this branch

| Area | What it does | Start here |
|---|---|---|
| Listening mode | Hears a talk in Spanish and opens verses as they're mentioned | `Listening/ListeningViewModel`, `SpokenReferenceDetector`, `LiveReferenceTracker` |
| Bible text | Reads verses from the person's own `nwt_S.epub`; setup sheet with download link | `Bible/`, `Views/Bible/` |
| Home | Listen and Speak, one Recent list, filter All / Heard / Mine | `Views/Library/HomeDoors`, `HomeList` |
| Saved talks | Verses, marks, notes and transcript, one JSON file per talk, saved as it goes | `Models/HeardTalk`, `Persistence/HeardTalkStore`, `Views/Listening/HeardTalkView` |
| Mark This Moment | Bookmarks what was just said, with an optional note | `ListeningViewModel.mark()` |
| Live Activity | Current verse and a Mark button outside the app | `RecitoShared/`, `RecitoWidgets/`, `Listening/ListeningActivityController` |
| iPhone Duo | Layouts for closed, flat and half folded | `ListeningLayoutPlan`, `TwoPanePlan`, `TabletopSplit`, `FoldPanes` |
| Scriptures while speaking | JW Library app, Bible text, or jw.org page | `ScriptureDestination`, `Views/Bible/PassagePane` |

## After the first real talk (alpha/1.1-4)

- **Spoken references.** "Primera de Juan cinco siete" opened Juan 5:7. The
  recognizer can write the ordinal as "1ª", "1ra" or "1era", and spelled-out
  numbers were mostly ignored. Both are handled in `SpokenReferenceDetector`.
  `VerseCounts` catches impossible verses (4:46 becomes 4:6).
- **Change Verse** (`PassagePicker`): the pencil on an open verse, or a long
  press in the list; the same places remove a verse. Later "versículo 9" follows the corrected passage.
- **Chapter around the verse** (`ChapterScroll`), when the Bible file is installed.
- **Live transcript** beside or under the verse (`LiveTranscriptView`).
- **Talk Details**: title, speaker, congregation, notes (`TalkDetailsSheet`).
- **Live Activity updates missed while locked.** Developers report that iOS
  refuses updates from apps kept alive by background audio, without an error
  (forum thread 748569). Updates used to queue behind each other, so a stalled
  one blocked the rest. `LatestValueSender` now sends each one independently and
  retries until it shows. **Unproven on a locked phone.** If verses still go
  missing, look for `liveactivitiesd` "forbidden to update activity" in Console,
  and for our own `liveActivity` log category. The fallback is a silent local
  notification per verse; push updates would need a server and send data out.

Careful with `ChapterScroll`: after a turn the system moves the text again more
than a second later, and doesn't always report it. That's why the place is
reapplied for 3 seconds unless the person drags.

## Reader UI fixes (alpha/1.1-3)

1. The script ran underneath the NEXT chip, play controls and pace bar. It now
   fades out before them (`ReaderOverlays`).
2. NEXT is hidden while that same verse is open.
3. After turning or unfolding, the old layout's side margin stayed
   (`ReaderStage.trackInsets`).
4. When it's wide, the chip and Resume share a row with the play controls.
5. **Turning the phone lost the reader's place** (paragraph 5 became 2, then 1).
   This was an older bug. iOS animates the turn and reports in-between
   paragraph positions; the place was restored from the first one. Layout no
   longer animates, and the place is held until frames stop changing.

Careful with number 5: `applyPendingAnchor` ignores moves under half a point and
gives up after 1.5 s. Without both, restoring the place reports new frames and
loops forever, which froze the app in an earlier attempt.

## Tested, and not tested

All unit and UI tests pass on an iPhone 18 Pro simulator, and the fold, reader,
position and Listening suites on the Duo.

Not tested:

- **Listening with the phone locked, on a real phone.** The simulator can't
  show this. If verses stop after locking, start here.
- StandBy, battery over a full talk, and a long talk's autosave.
- Bible text beside the script with the real Bible file; only invented text.

Known weak spot: on one real recording, 4 of 6 spoken references were caught,
1 to 2 seconds after they were said. Hall audio transcribes roughly.

## Running the tests

```sh
scripts/make-test-bible.py /tmp/test-bible.epub
TEST_RUNNER_RECITO_BIBLE_EPUB=/tmp/test-bible.epub xcodebuild test \
  -project Recito.xcodeproj -scheme Recito -parallel-testing-enabled NO \
  -destination 'platform=iOS Simulator,name=Recito 18 Pro,OS=27.2'
scripts/check-axid-parity.sh   # after touching accessibility identifiers
```

- Without that variable, the plain-text verse tests skip themselves.
- `Recito 18 Pro` (iOS 27.2) and `Duo 27.3` are simulators made for this
  project. The stock `iPhone 18 Pro` is also used by GolfCaddie test runs, and
  sharing it makes both fail at random.
- With the iOS 27.3 runtime installed, a device on 27.2 needs `OS=27.2`.
- Folding the Duo from a test (`XCUIHinge`) needs iOS 27.3. `DuoPostureUITests`
  and `ReaderSurveyUITests` move the hinge. The survey attaches a screenshot of
  every reader state in every position: look at them, not only at the result.
- On a sideways iPhone, XCUITest's `tap()` misses controls beside the floating
  bar, though real touches land. `ReaderSurveyUITests.press` taps by coordinate.

## Things that cost time

- A new app extension needs its bundle ID registered in the Apple Developer
  account before Xcode Cloud can sign it. The build fails at export with only
  "exit code 70". `com.moisesvargas.Recito.Widgets` is already registered.
- The `audio` background mode covers the whole app. Only Listening mode may use
  the microphone in the background; voice-follow stops on leaving and resumes on
  return (`suspendVoice`, `resumeVoiceAfterReturn`).
- `DictationTranscriber` was tried for Listening mode and drops text. Stay with
  `SpeechTranscriber`.
- Opening the Duo dismisses sheets just before the layout changes. That must not
  count as the person closing the verse (`ReaderPaneLayout.settleDismissal`).
- A Home Screen widget can't refresh fast enough for live verses. That's why
  this is a Live Activity.

## What's next

Agreed with Moises, in this order:

1. **Look up later:** when a speaker says "look at this article" or "read this
   later", add it to a checklist on the saved talk.
2. **Optional AI summary:** main points, verses, follow-ups. Off by default,
   because the transcript would leave the phone. Undecided: summarize Recito's
   rough on-device transcript, or record and upload audio for a cleaner one,
   which would change the promise that audio is never saved.

Verse detection still has room to improve; a saved transcript of a real talk is
the best source of test cases (reword it first: no real talks in this repository).

Later ideas: a mode for following student assignments with points to commend, a
mode for conducting a study, loading the week's scriptures ahead of time,
highlighting a verse as it's read aloud, and use beyond congregation talks.
