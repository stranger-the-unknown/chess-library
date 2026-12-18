# Chess Library

***English** · [Türkçe](README.tr.md)*

An app for reading chess games, solving puzzles, studying openings and
playing against an opponent that runs **entirely on your device** — the
human-like Maia or Stockfish. No internet connection is needed; no data
ever leaves the device.

Runs on **Android**, **Windows** and **Linux**. The interface adapts to the window
width: a bottom navigation bar on a phone, a rail down the left side on
the desktop. In a wide window the game screen splits into two columns —
the board on the left, the move list and controls on the right. The same
layout is used for solving puzzles and studying openings. On the desktop
the board size is chosen in Settings (small / medium / large); the three
are fractions of the largest board the window can show, so the choice is
visible on any screen.

On Android no size is asked and the board fills the space it has. Phones
run portrait and tablets run landscape. The book reader keeps a fixed orientation.
Select portrait or landscape under **Reading settings** for all books.

Languages: Turkish and English. Change it in Settings; the default is
your system language.

---

## Engine (Stockfish)

- **Analysis, puzzles and the top two levels** → official Stockfish as a separate UCI OS process (no chess engine written in Dart)
- **Expert and Master** → Stockfish with strength limit (`Skill Level` / `UCI_LimitStrength`+`UCI_Elo`). Master = full strength. The levels below are Maia (see below).
- **Puzzles and live analysis** → full-strength Stockfish
- **Cores**: an engine *move* always uses one core, on the phone and on
  the PC alike, so a level means the same thing everywhere. *Analysis*
  uses half of the cores (at most four) and a larger hash on the desktop,
  where the engine is a tool rather than an opponent.
- **Pace**: an engine reply is never shown sooner than 0.70 s after your
  move. At the lower levels the search finishes almost instantly and the
  move used to flash onto the board before you could see what it took.
- Do **not** use `flutter_stockfish`
- Binaries are **gitignored**; download steps:
  - Windows: [`windows/stockfish/README.md`](windows/stockfish/README.md)
  - Android: [`android/stockfish/README.md`](android/stockfish/README.md)
- If Stockfish is missing or crashes: empty result, no hang; UCI process may restart. No Dart fallback.
- Cancelling a search does **not** restart the process: the engine is
  told to `stop` and its own `bestmove` is awaited (with a one-second
  safety net).

## Human-like opponent (Maia)

Stockfish's weakened levels did not play like people: they searched for
the best move and then threw in random big mistakes, seeing a deep
tactic in one position and hanging the queen in the next. For a
lower-rated player this stood out at once.

- **Nine levels from 800 to 2400** (steps of 200) →
  [Maia-3](https://github.com/CSSLab/maia3) (CSSLab, University of
  Toronto; AGPL-3.0). Ratings are Lichess ratings.
- Maia does **not** search for the best move: it predicts which moves
  Lichess players at that rating play in that position, and how often.
  The move is drawn from that distribution (the 5% tail at the far end
  is cut), so its mistakes are the mistakes people at that rating make.
  It does not always play the same move in the same position.
- It looks at the **last eight positions**, so it sees how the game got
  here, not only the board as it stands.
- The model (5 million parameters, ~10 MB) ships inside the app and runs
  **on the device, in the background**, through a network written in
  Dart. No internet needed. A test checks that it gives the same
  probabilities as the original Python model (`test/maia_test.dart`,
  110 positions, largest difference 0.000003).
- The levels separate: in 30-game matches among themselves, the level
  400 points higher scored 83% (800→1200), 82% (1200→1600), 73%
  (1600→2000) and 68% (2000→2400). The gap narrows at the top.
- The weights file is **gitignored**; to generate it see
  [`assets/maia/README.md`](assets/maia/README.md). If it is missing or
  cannot be opened, the game says "Maia could not be started" with the
  reason and opens the board to both sides. It never switches to
  Stockfish behind your back: a bug would go unnoticed that way.

---

## Play

A new session starts on **Play**. Returning to a running session keeps your place.

**Play the engine** — Pick your opponent: the **human-like Maia** at
one of nine ratings from 800 to 2400, or **Stockfish** (Expert, Master).
Each level says briefly how it plays. The level you had chosen in an
earlier version moves to the closest new one. Your colour can be white,
black or **random**; your choice is remembered, like the level. You can also start from a **position you set up
yourself** instead of the standard arrangement. When the game ends, the
result card offers **New game** and **Save to a list**. "Save to a list"
opens with the list you saved to last; a game you played yourself is named
after the date ("Game 2026-11-24 12:30").

**Load PGN** — From a file, or by pasting from the clipboard. A file may
hold any number of games: they are listed, and you save the ones you pick
as a **new list** or **add them to an existing list**. Headers and games
that begin with a `[FEN]` tag are read. Comments, variations and NAG marks
are parsed out so the main line stays intact: the file opens without
trouble, but none of that is stored or shown in the app. Games that carry
a position but no moves are skipped. Long files show a progress bar and
the app stays responsive. If a comment or variation is never closed, the
game is marked, since nothing after that point could be read. Games of
chess variants such as Chess960 are not imported, and the app says how
many were skipped.

**Free board** — An analysis board where you play both sides.

**Set up a position** — A full position editor with a piece palette, side
to move, castling rights and the en passant square. You can type into the
FEN field directly or paste one from the clipboard. Analyse the position
you built or play the engine from it; the menu can save the board as a
PNG.

---

## Interactive books

**Play → Interactive books** starts with an empty library. Choose **Import file**
for a Chess Library JSON or TXT file, or use **Paste JSON**. You can download
and import the [optional example](examples/books/f7_en.json) separately.
To remove a book, tap its trash icon and confirm. This deletes the selected
book and its reading position from the library and keeps the original file.

Tap a move to see its position and commentary. In a paragraph, tap an
example title to open its starting position or a move to jump directly to
that position. Back returns through nested lines one level at a time.

- Move a piece to start a trial. During questions, use **Explore** first.
  The quiz icon jumps to the question. Undo or redo trial moves, turn on
  analysis with the chip icon and tap the engine line to try it.
  **Back to book** restores the original position and reading progress.
- **Reading settings** shares font size, screen orientation and board placement
  (top or bottom in portrait, left or right in landscape) across all books.
- Each book remembers its own perspective. White is the default. Choose Black
  or By chapter to use the author’s suggested orientation.
- **Read from a player’s side** accepts a suggestion or part of a name.
  The selected player’s pieces appear at the bottom throughout that game.
  If both sides or neither match, the book’s base perspective applies.
  The flip button temporarily reverses the current view while following a player.
  Full backups include books, reading positions and settings.

For player studies, use one chapter per game and supply `white` and `black`
player names at chapter level. Examples inherit their main game's players.
Older books without player metadata still open normally.

Give each book a unique lowercase ID. Each step contains a UCI move and its
explanation. Questions precede the move. Both `text` and `intro` accept a
string or a sequence of paragraphs and playable examples. Each example has
a title, intro and steps. Use `"from":"before"` for a substitute move or
`"from":"after"` for a continuation. Examples may nest up to eight levels.
The legacy `variation` and a list of `variations` are also supported.
The reader validates moves. Use analysis to check the commentary.

## The board screen

Move a piece by dragging it, or by tapping the piece and then the target
square. When a pawn promotes you are asked which piece you want.

**Engine analysis** — Opens from the chart icon in the top right. The
line under the board shows the score, the main line and the search depth,
and the best move is drawn on the board as an arrow. The engine runs in a
separate process, so the board stays smooth. In a game against the engine
the arrow is drawn only on your turn.

**Navigation** — Tap any move in the move strip to go to that position;
the buttons below step back and forward, or jump to the start or the end.

**The ⋮ menu** — Save to a list, copy PGN / FEN, save the board as PNG,
paste FEN, edit the position, and **Play the engine from here** (from the
position on the board, with the side to move). In a saved game, recording options
appear at the top on supported devices. Use ⏮ to go back to the start.

**Marks and arrows (mouse)** — **Right-click** a square to mark it;
**hold the right button and drag** to draw an arrow between two squares.
Right-clicking the same place again removes the mark, a left click clears
them all. The colour is derived from the board you chose, so the marks
stay visible on every style.

**Trial moves** — While looking at a saved game you can play any move on
the board to see how the engine's evaluation changes. These moves are not
written into the game: they do not appear in the move list, they are not
exported to PGN, they are not saved, and they disappear when you leave
the screen. The buttons on the strip undo the last trial move or take you
back to the game. On a phone the strip appears in the place of the result
card (which is reserved from the start), so the board and the names do not
move; when the line gets long, the latest trial moves stay visible. A
trial move turns the engine on by itself; if you do
not want that, switch off Settings → Engine → **Turn the engine on for
trial moves**. If you pause playback, try moves and then press play again,
the game's own position comes back first and the next move follows.

**Video recording** — On Android and Linux (X11), open the ⋮ menu on
the game or opening study screen. Both options play the game or line
from the start and save the MP4 automatically.

- **Reels / Shorts** records the centered 9:16 area at 1080 × 1920, even
  in a landscape window. The move strip shows only moves already played.
  With **Show the result at the end** enabled, the result appears after
  the final duel.
- **Record the screen** keeps the screen or window aspect ratio. For a
  landscape video, use this option with a landscape window.

For a sharper vertical video, hold the phone upright or make the Linux
window as tall as possible. Scaling up a small source can soften details.
Keep the window size and screen orientation fixed during recording.
On Android, use **Record the screen** if the device cannot encode
1080 × 1920 H.264. On Linux, vertical recording requires the GStreamer
`videocrop` element.

1. The board goes back to the start. Android asks every time whether the
   screen may be recorded. The video's sound is made from the app's own
   move sounds: every sound complete and in step with the picture; no
   audio recording permission is needed.
2. Recording begins after the dialogs close. The first move starts
   400 ms into the video. Subsequent moves follow your chosen speed,
   allowing time for any capture duels. The last position stays for 2 seconds.
3. The video stops and is saved by itself: on Android in **Movies/Chess
   Library** (it shows up in the gallery), on Linux in **Videos/Chess
   Library**.

While recording, the screen ignores touches, so an accidental tap does not
disturb playback. To finish early on Android, press **Stop** in the
recording notification or leave the app; what was recorded so far is
saved. On Android 13 and later that notification is only shown if
notifications are allowed for the app. The app asks **once, before the
first recording**; if you decline it does not ask again, and you can turn
it on later in the phone's Settings → Apps → Chess Library → Notifications.
With it off, leaving the app is the way to finish early. On Android the whole screen is recorded (as with the phone's own
recorder); turn on Do Not Disturb first if notifications should not show.
While recording, the app is full screen: the phone's status bar (clock,
battery) and navigation bar are hidden, so they are not in the video, and
they come back when the recording ends. The first time an app goes full
screen, Android shows a one-off "Viewing full screen" note that also ends
up in that video; after **Got it** it does not appear again.
The app's own top bar (back, flip, engine, ⋮) and, in a game from a list,
the "Game 3 of 12" row with its arrows are hidden while recording too; an
opening's name moves to the line above the board.
If something goes wrong while the video is being closed, the app no longer
quits: what was recorded is saved and the message says its end may be
missing.
On Linux only the app's window is recorded and the sound comes from the
computer's main output (other sound playing meanwhile is recorded too); it
needs an X11 session and GStreamer, and says what is missing. So that a
shared game does not give the result away, see Settings → **Show the
result at the end**.

**Engine arrows** — While analysis is on, the engine's suggestion is
drawn as an arrow. It uses the board's own highlight colour but is
thinner and fainter than an arrow you draw yourself: yours is a
deliberate note, the engine's is a suggestion that changes with every
move. The arrows can be turned off in Settings.

**The screen stays awake** while you are at the board, so it does not go
dark while you think. It is released after half an hour without a move,
and as soon as the game ends.

The menu also offers: **save the board as an image**, copy PGN, copy and
paste FEN, save to a list, flip the board and **resign**.

**Sounds** — Different sounds for different kinds of move (your move, the
opponent's move, a capture, castling, promotion, check). The illegal-move
warning is heard only when you are **in check**, where it means "this
move does not get you out of check". Tapping an invalid square at any
other time is silent.

---

## Puzzles

The app ships with no puzzles; you build the lists yourself.

**Creating a list** — The **+** in the top right opens a new list. While
naming it you can also mark it as an **endgame list**, which turns on the
outcome filters described below; this can be changed later from the list
menu. There are three ways to fill a list:

1. **One at a time** — "Add puzzle" in the menu, then set the position up
   on the board.
2. **Paste a FEN list** — "Add a FEN list" in the menu, one FEN per line.
3. **Import from a text file** — "Import from text file" in the menu,
   then pick a `.txt`.

**File format** — One FEN per line. All three spellings are recognised:

```
7k/8/5K2/8/8/8/8/6Q1 w - - 0 1
12	7k/8/5K2/8/8/8/8/6Q1 w - - 0 1
7k/8/5K2/8/8/8/8/6Q1 w - - 0 1|mate-1,few-pieces|g1g7|12
```

That is: the FEN on its own, or `number<TAB>FEN`, or
`FEN|tags|solution|number`. Lines starting with `#` and blank lines are
skipped. Positions that break the rules of chess are dropped quietly.
Files with thousands of lines show a progress bar.

**Exporting** — "Export as text file" in the menu. The list is written as
`FEN|tags|solution|order` and reads back into the same app exactly as it
was. Use it as a backup or to move a list to another device.

**Solving** — Play the winning move on the board. Where a puzzle has a
recorded solution that line is used; where it does not, the engine judges
your move: if it does not drop the evaluation noticeably compared with
the best move it counts as correct, so an equally good alternative is
accepted. After a correct move the engine plays the reply.

You can ask for a hint, watch the solution, start over, add the puzzle to
favorites, mark it solved and write a note.

- **Hint** draws an arrow for the move to play in the position on the
  board, on every move of the puzzle and whether or not engine arrows are
  turned on in the settings.
- **Solution** continues from where you are while the puzzle is still
  going; once it is over (solved or shown) it plays the whole solution
  from the start, showing the puzzle's starting position for one step
  first.
- Tap a move in the move list to look at that position; tap the last move
  to come back.
- If the engine cannot judge a move (it gave no answer), the move is not
  played and the app says so, rather than counting it as right or wrong.
- The right/wrong card fades away after a few seconds; the card with the
  flag that appears when the puzzle is over stays.

**Numbers** — A puzzle's number is its **real place in the list** (or the
number given in the source file). The same number is shown whatever
filter is active and whichever way the list is sorted; in the row, in the
puzzle title and in the information line above it.

**Sorting** — The list is in list order, the same as in the book it came
from. The arrow in the title bar reverses it and brings the newest to the
top. Changing a filter puts the order back: a reversed order is usually
wanted for one quick look, and that look is over once the filter changes.

**Search and filters** — All / unsolved / solved / favorites. If the list
is marked as an endgame list you also get **white wins / draw / black
wins** filters; an outcome is set from the row menu or comes from a tag
in an imported file (`white-wins`, `draw`, `black-wins`; the Turkish
spellings are recognised too). The two groups combine: **unsolved** and
**white wins** can be selected together. Tapping the selected outcome
again clears it.

The search box works on the number (`#128`), the tags, the name, the note
and the FEN, and ignores Turkish accents.

**Marking a range** — "Mark a range" in the menu sets every puzzle
between two numbers to solved or unsolved at once. The numbers are
independent of the filter: you type the number you see on screen.

**Daily count** — How many puzzles you have solved since midnight is
shown on the list cards on the puzzle lists screen. It can be turned off
in Settings.

The menu can also **save the board as a PNG**; the file is named
`board-<list name>-<number>.png`. Every puzzle can be renamed, its
position edited, its note deleted, or the puzzle removed entirely.

---

## Openings

The list starts empty; you add the lines you want to study.

**Adding a line** — A family name (for example "Ruy Lopez"), a variation
name (for example "Breyer Variation") and the moves, which can be pasted
as SAN or PGN. Every move is checked against the rules; reading stops at
an illegal move and you are told how many lines were cut there. Lines are
grouped by family: type the same family name again and the new line joins
that title. The family box suggests existing titles as you type ("ruy"
offers "Ruy Lopez"); picking a suggestion avoids opening a second title
through a spelling difference. Leave the variation name empty and it
takes the next number in that family.

You can type **several lines one under another** in the moves box, each
on a new row starting from move 1. To name a row, put the name and `|`
in front (`Breyer | 1. e4 e5 …`); rows without a name take the name from
the form plus a number. A long PGN wrapped over several rows (a row
starting `12. Re1 …`) stays one game.

**Title menu** — The ⋮ menu next to each title offers:
- **Add line**: the form opens with that title filled in; add one line or
  several one under another.
- **Study from Black’s side** (check mark): the lines of that title open
  from Black’s point of view; in practice you play Black, and "open in the
  analysis board" opens from Black’s side too. A checked title shows
  **Black** on its card. The default is White’s side.
- **Mark all as learned** / **Mark all as not learned**: marks every line
  of the title at once. It applies to the whole title even while a search
  or "favorites only" is on, and asks how many lines will change.
- **Reorder lines** and **Move to top** (below, "Ordering").
- **Rename title**: every line under it moves to the new name; progress
  and notes stay. If the new name is an existing title, you are asked
  before the two are merged.
- **Delete title** (below).

**Ordering** — The order of titles is changed on the **Reorder titles**
screen in the top menu, the order of lines inside a title on **Reorder
lines** in that title’s menu: drag a row by the handle on the left; the
button on the right moves it to the top. With thousands of titles you can
also find one with the search and choose **Move to top** from its menu.
Every change is saved at once; the order is kept in the text file and in
backups.

**Line menu** — The ⋮ menu at the end of every line has **Add to
favorites** / **Remove from favorites** and **Mark as learned** / **Mark
as not learned**: you mark a line without opening it.

**Editing** — The name, family and moves of a line you added can be
changed from the row menu, its note deleted, or the line removed.

**Deleting a title** — The menu next to an opening title deletes every
line under it at once and tells you how many will go. When you have
imported hundreds of lines from a file, deleting them one by one is no
use. The progress and notes of the deleted lines are cleared too.

**Hiding** — The **hidden openings** screen in the title menu takes
titles you are not working on out of the list; only what you study stays
on the main screen, and nothing is deleted. The eye at the end of a row
hides that one title. The checkboxes are for selecting: pick a few titles
and **hide all but the selected** leaves only those, while **show all but
the selected** does the opposite. With nothing selected the same two
commands become *hide all* and *show all*. Hiding is tied to the family
name, not to an internal id, so it survives re-importing the same file.

**Expand and collapse** — **Expand all titles** and **collapse all
titles** in the title menu open or close every family at once. Searching
does not open titles by itself.

**Deleting everything** — **Delete all openings** in the title menu
removes the lines along with your progress and your notes. It cannot be
undone and asks how many lines will go.

**Reset all data** — Under Settings → Data, written in red. It deletes
every list, puzzle, opening, all progress and all settings, and asks for
confirmation; it cannot be undone. Android brings old data back from
Drive when you uninstall and reinstall the app, so this is the way to
start from scratch.

**Text file** — The opening list is exported and imported from the title
menu. Importing the same file a second time skips move sequences that are
already in the list, so nothing is duplicated; you are told how many were
skipped. Two lines that reach the same position by a different move order
count as different lines. One line per row:

```
C95|Ruy Lopez|Breyer Variation|1. e4 e5 2. Nf3 Nc6 3. Bb5 a6
Ruy Lopez|Breyer Variation|1. e4 e5 2. Nf3 Nc6 3. Bb5 a6
```

That is `ECO|family|variation|moves`, or the same three fields without
the ECO code.

**Watch** — Step through the line by hand or let it play itself. Going
back does not replay the move; only a single step forward is animated.
The speed of playback is set with the speed button at the right of the
navigation row (it applies at once, even while playing) or in Settings →
**Playback speed**; both are the same setting. At the end of the line the
play button becomes **Watch from the start**. Stepping by hand or tapping
a move stops playback. While it plays the engine pauses and its button is
locked; when playback ends or stops, the engine comes back on if it was
on before (switch this off in Settings → Engine → **Turn the engine back
on after watching**).

**Practice** — You play the moves and are warned when one is wrong. Two
clean runs mark the line as learned. **Restart** sets the line up again;
when you study Black, the board plays White’s first move.

**Previous / next line** — The ↑ ↓ arrows on the right of the title row
above the board go to the line above and below in the list. After the
last line of a card comes the first line of the next card; at the end of
the list they stop. The order is the one you see in the list: hidden
titles are left out, and with a search or "favorites only" on you move
within it. Watch or practice mode and a running engine carry over to the
new line; if its title is studied from Black’s side, the board turns. At
the end of a line the "go to end" button in the navigation row ("Show" in
practice) becomes **Next line**.

The name of the line is not in the top bar (it did not fit on a phone);
the row under the bar shows the title in small type and the full name of
the line below it. The screen opens in the mode you used last: if you are
practising, the next line opens in practice too.

Every line also offers a note, a favorite mark, "play the engine from
here" and "open in the analysis board". The chart icon at the top turns
the **engine** on: score and main line under the board, and the best-move
arrow if that setting is on (same as on the game screen).

---

## My lists

Your games are kept in folders: rename them, move games between them,
delete them.

- **Import a PGN file** adds many games to a list at once.
- **Export as a PGN file** writes the whole list out.
- **Reorder lists** (the ⇅ button at the top): the order of the list
  cards. Drag a row by the handle on the left; the button on the right
  moves it to the top. The card’s ⋮ menu has **Move to top** as well. The
  order of the games inside a list (and their numbers) does not change.
- **Read from a player’s side** (in the ⋮ menu of the list card or in the
  menu inside the list): you type a player’s name ("fischer"); in every
  game of the list that player played, the board opens from their side,
  with their pieces at the bottom. The name is matched loosely, as in the
  filter. In a game without that player (or where the name fits both
  sides) the list’s own orientation applies. The card shows the name; the
  same dialog removes it.
- **Read from Black’s side** (check mark, in the ⋮ menu of the list card
  or in the menu inside the list): the games of that list open with the
  board seen from Black — like "Study from Black’s side" for openings.
  A marked list shows **Black** on its card. White’s side is the
  default; the board can still be flipped on the game screen any time.
- Games in a list are numbered; search works on the number (`#42`), the
  game name, the players, the result and your note.
- **Read marks**: one at a time, all at once, or by giving a **range of
  numbers**; there is an unread / read filter. The number you have read
  is shown on the card without opening the list. **Mark all as read /
  unread** asks first (and says how many games it will change): the
  previous marks cannot be brought back.
- **Favorites**: set with the star on a row, with a filter of their own.
- The read mark and the favourite star are **inside the game too**: in a
  game opened from a list they sit on the "Game 3 of 12" row, to the left
  of the arrows, so you do not have to go back to the list to mark a game
  you have finished.
- **Filter games** — in the title menu. White player, black player, or
  both; either can be left blank. **Ignore colour** finds a named
  player with either colour, or — with two names — every game those
  two played against each other. A year field looks at the PGN date.
  The result can be white wins, a draw, black wins, or the games a
  named player won with either colour. Names are matched loosely:
  upper and lower case, Turkish letters and the order of the words
  make no difference, and a part of the name is enough ("carl" finds
  "Magnus Carlsen"). While it is on, a banner says what is filtered
  and how many games are left. Each list remembers these filters, its
  read or favorite selection and number range until you clear them, even
  after restarting the app. Text search and sorting are temporary.
- **Sorting** is reversed with the arrow in the title bar and goes back
  to the default when the filter changes.
- **Show a range** narrows the list to a stretch of numbers and is closed
  again from the banner at the top.
- **Previous / next game**: a game opened from a list shows "Game 3 of
  12" and ↑ ↓ arrows above the board (at the top of the right column in
  a wide window). The order is the one you see in the list — search,
  filter, range and reversed order apply — and it is fixed when you open
  the game (marking a game read does not shift it). It stops at the end
  of the list and does not move on to the next list. The board’s
  orientation and a running engine carry over to the new game. The number
  shown is the game's **number in the list**: with a filter or reversed
  order it still reads "Game 62 of 211". On the last move of a game the
  "go to end" button in the navigation row becomes **Next game**.
- **Continue**: the button at the bottom right of a list opens the first
  unread game in the order shown (the first game if all are read).
- A game opened from a list or a PGN does not repeat its name in the top
  bar: on a phone it never fitted, and both players' full names are
  already beside the board.
- **Watch**: the play button on the game screen plays the moves at the
  playback speed (the speed button in the navigation row, or Settings →
  **Playback speed**); at the end it becomes **Watch from the start**.
  Stepping by hand, tapping a move or trying a move on the board stops
  playback. The engine pauses while it plays and comes back on afterwards
  if it was on.
- The card shows the players’ full names, as written in the PGN. The
  font size follows the screen width: smaller on a small phone. On a
  phone in portrait the two buttons on the left are tighter, leaving
  more room for the names. On the game screen the name is laid out
  first and the captured pieces fit into what is left: a name that
  does not fit gets a smaller font first, three dots only as a last
  resort. White is on top, black
  underneath. It also shows the number of moves White
  played, and the date from the PGN if there is one (the year alone if
  the date is incomplete, nothing if there is no year).
- **Game details** in the row menu shows the PGN tags: event, site,
  round, ECO code, ratings.
- Games can carry a note, which can be deleted later.

## Backups and moving to a new device

**Settings → Data → Back up all data** writes everything the app keeps
into a single `.json` file: your game lists and the games in them (read
marks, favorites, notes), your puzzle lists and progress (solved,
favorite, attempts, the date solved), the openings you added and your
progress through them, and all of your settings.

The file is plain text and contains nothing platform-specific; a backup
taken on a phone opens on a PC and the other way round.

**Settings → Data → Restore from backup** asks for the file. What is
inside it is summarised first — how many lists, games, puzzles and
openings — so you notice a wrong file before any data is deleted. Then
you are offered two modes:

- **Merge** — The backup is added on top of what is here. Where the same
  game list or puzzle list exists on both sides, the backup's copy
  replaces it **as a whole**: games added to that list after the backup
  are lost. The settings on this device are left alone.
- **Replace** — The data on this device is deleted and the backup takes
  its place. It is for making two devices identical, and asks for an
  extra confirmation.

A checksum is written into the file, so a backup that downloaded
half-way or was damaged is caught before it is loaded. If something goes
wrong while writing, the old data is put back. Before a restore starts, a
copy of the data on the device is kept: if the restore is cut short (the
window was closed, the phone turned off), the next start puts the data
back the way it was before the restore and says so.

**Uninstalling the app removes its data.** Android is not asked to keep a
copy in the cloud and the data is not carried over to a new phone, so a
reinstall starts empty. On Windows the uninstaller asks whether your
saved games, lists and settings should go as well. This file is the way
to keep them: take a backup before you uninstall.

---

## Board and study

- Tap **2D / 3D** in the game toolbar to switch views. On the cinematic board,
  infantry march and knights ride. Pick one of 44 surfaces in the
  **3D board gallery** independently of your 2D choice, or keep the current
  board to follow it. **Show square names** applies to both 2D and 3D.
  **Simple** keeps files at the bottom and ranks on the right. From Black’s
  side, files run h–a from left to right and ranks run 1–8 from top to bottom.
  **Real board** labels all four sides, with the top and right facing the opponent.
- Choose **Full-screen board** in the game, opening or puzzle menu. In 3D,
  use **Camera angle** to switch between Steep, Normal and Cinematic. Back
  returns to the same position. On touchscreens, the piece floats above your
  finger during a drag. Settings let you highlight the selection and the drag
  target independently.
- Choose **Castle Guard**, **Elephant Corps**,
  **Dragon Realm**, **Modern Army** or **Miniatures** under **Living army**.
  The first four use pre-rendered Blender poses. The elephant rider,
  elven archer and scout drone all follow standard bishop rules.
  Switch off **Living army** in settings
  to restore the sculpted 3D pieces. **Capture duels** adds a different scene
  for each attacker. Switch it off to keep just the board movement, or turn
  off move animations to stop both. Openings, puzzles and recordings follow
  the same settings.
- Choose **Play → Free board → ⋮ → Blindfold chess** to hide the pieces
  and play both sides. Hold the eye control to check the position.
  The same menu is available when playing against the engine.
- On an analysis board, in a saved game or during opening study, tap the
  engine line to try a variation up to a selected move or play the entire
  line. The original game and exercise stay unchanged.
- If both names are available, **Copy player names** in the game menu
  produces a title such as “Robert James Fischer - Boris Spassky”.
- Copying FEN or opening analysis from a puzzle uses the displayed
  position, including a move selected in the history.

## Settings

- **Theme** offers light, dark, system and eight intermediate palettes.
  A palette sets the background, card and text colours together.
- **Colour and icon** offers 20 accent and logo combinations.
  Pick one independently of the surface palette. **On Android
  the app's icon changes too**: when it does, the app closes and reopens
  itself once (Android closes an app that was opened from the old icon),
  the icon on the home screen may take a few seconds to refresh, and a
  shortcut you placed on the home screen by hand may disappear (add it
  again from the app drawer). On Linux and Windows only the colours
  change; the icon stays the same.
- **Language** — system, Turkish, English.
- **Board style** offers 44 choices.
  - **24 flat colour schemes** are drawn directly, including Eclipse,
    Fjord, Malachite and Saffron.
  - **3 wood boards** (dark wood, walnut, oak) — made for this project.
  - **17 textures**: four woods, two maples, marble, blue marble, stone,
    metal, leather, canvas, olive, green plastic, pink pyramid, purple
    stripe and horsey.
- **Piece set** — 16 choices: Cburnett (default), Chessnut, RhosGFX,
  Fantasy, Spatial, Celtic, Kiwen Suwi, Firi, Totoy, Papercut, Merida,
  Mono, Letter, Pirouetti, Pixel, MPChess.
- **Show square names** uses board-specific colours and adds a contrasting
  outline on low-contrast boards.
- Legal move hints, last move highlight, move animation, engine arrows.
- **Daily solved count** — shows the daily counter on puzzle list cards.
- **Show the result at the end** — in saved games the result card appears
  at the last move, so a screen recording does not give the result away.
  Its space is always reserved, so the board does not move when it
  appears. On by default.
- **Engine** — **Turn the engine back on after watching**: an engine that
  was on before watching comes back on when playback stops or ends.
  **Turn the engine on for trial moves**: trying a move on the board in a
  saved game turns the engine on by itself. Both are on by default.
- **Playback speed** — how fast "Watch" plays, separately for openings
  and for game lists: Very slow (2.5 s a move), Slow (1.5 s), Normal
  (0.9 s, the default), Fast (0.7 s), Very fast (0.5 s). The speed button
  inside the screens changes the same setting.
- **Confirmation prompts** — when turned off, the app no longer asks
  before leaving a game with unsaved moves, closing the window, resigning
  or restarting a game. Anything that deletes saved data (a list, a
  puzzle list, progress, all data) always asks.
- **Move sounds** and **vibration** — vibration exists only on the phone;
  turning sounds off turns vibration off too, and it cannot be turned on
  again until sounds are back on.
- **Data** — backup and restore (see above).

The board and piece set you choose are used not only on the game board
but also in the small previews in puzzle and game lists.

---

## Installing

**Android** — Copy the APK to the phone and open it. You may need to
allow installation from unknown sources.

**Windows** — Run `Chess Library <version> Kurulum.exe`. It does not ask
for administrator rights and installs into your own user folder; it adds
a Start menu shortcut and can be removed from the Control Panel.

If you would rather not install anything, use the portable version: copy
**the whole** folder you were given and run `ChessLibrary.exe` inside it.
The app will not start without the DLLs and the `data` folder next to it.

Your data lives under `%APPDATA%`, in `io.github.strangertheunknown` /
`Chess Library`: settings in `shared_preferences.json`, game lists, puzzles
and openings in the `veri` folder, each in its own file. Files are never
rewritten in place (the new version is written next to the old one and
swapped in), so a write cut short by a power cut leaves the previous
version intact. Versions before 10.2.0 do not know this layout and open
empty; to go back to one, take a backup first and restore it there.

The app runs in a single window: starting it again while it is open
brings that window to the front. Closing the window while a game with
unsaved moves is open asks first, like the back button does.

> Windows may show a "Windows protected your PC" warning the first time:
> the app is not signed with a code signing certificate. Get past it with
> **More info → Run anyway**.

**Linux** (x86-64) — Extract `Chess Library <version> Linux.tar.gz` and
run `chess_library` in the folder. Nothing to install. To get it into the
application menu, run `./desktop-entry.sh` in the same folder (remove with
`./desktop-entry.sh --remove`).

- Needs GTK 3 (preinstalled on desktop distributions).
- Sounds are played by a system command: `paplay`, `pw-play` or `aplay`.
  If none is installed there is no sound, and Settings says so under the
  sound option.
- File dialogs need `zenity` or `kdialog`.
- Stockfish ships in the package (next to the executable).
- Data lives in `~/.local/share/io.github.strangertheunknown.ChessLibrary`,
  with the same layout as on Windows (the `veri` folder).

On Linux too the app runs in a single window, and closing the window
while a game with unsaved moves is open asks first. The window opens
maximized, as on Windows.

The size of the interface follows the system text scaling (Cinnamon /
GNOME "Text scaling factor", e.g. 1.2): cards, icons, the board and the
text all grow by that factor. Windows applies its display scale (such
as 125%) itself; most Linux desktops leave the display at 100% and only
enlarge text, so the app applies that factor itself. It is kept between
1 and 2.

---

## Licence

The project is licensed under [AGPLv3](LICENSE): it is free software,
anyone may sell it and anyone may modify it — but everyone who receives
the app must also be able to get the source code, and modified versions
must be distributed under the same licence. The reasoning and the details
are in [COPYRIGHT.md](COPYRIGHT.md).

The piece sets come from elsewhere; see [ASSETS.md](ASSETS.md) for the
artists and their licences.

---

To build from source see [BUILD.md](BUILD.md); for how the sounds and
images were produced see [ASSETS.md](ASSETS.md). Those two documents, and
`COPYRIGHT.md`, are written in Turkish.

The latest user manual (PDF, English and Turkish) was published with
version 10.2.0; it will be brought up to date once the app is finished.
