<p align="center">
  <img src="logo-512.png" alt="Who Broke It? logo" width="128" height="128">
</p>

<h1 align="center">Who Broke It?</h1>

<p align="center"><b>Addon Conflict, Error &amp; Crash Finder for WoW Forever</b></p>

<p align="center">English and French · v0.1.3</p>

<p align="center"><a href="https://www.curseforge.com/wow/addons/who-broke-it-addon-conflict-error-crash-finder">Download on CurseForge</a> · <a href="https://github.com/Blaeste/WhoBrokeIt/releases/latest">Latest release</a></p>

---

**Who Broke It?** finds which addon broke your interface in World of Warcraft (WoW Forever, 1.60.1).

- **Find the culprit**: turns part of your addons off, asks one question, and starts again until one suspect is left. Your choice of addons is put back at the end.
- **A plain answer for each addon**: fine, broken, blocked by Blizzard, not loaded, slow, with what to do.
- **After a session that ended badly**: the addons that changed since the last good one. Suspects, not a proof.
- **A short report** to copy for the author of an addon, without the name of your character.

## Install

Put these **three** folders, together, in `Interface/AddOns`, then start the game.

- `!WhoBrokeIt`: the addon.
- `!WhoBrokeIt_Flag`: empty. On while you play, off when you leave: still on at the next login means that the session ended badly.
- `!WhoBrokeIt_Check`: empty, always off. If it is on, somebody used "Enable all", and the mark above proves nothing.

Without the two empty ones all works, except the notice after a session that ended badly.

## Commands

- `/wbi` opens or closes the window.
- `/wbi find` opens the search for the culprit.
- `/wbi report` makes the report, `/wbi report Name` for one addon only.
- `/wbi restore` puts your addons back after a search.
- `/wbi options` opens the options.

## Limits

- "Fine" means that nothing was seen, not that an addon has no bug. An addon named by an error is where it was seen, not always its cause.
- The search ("Find the culprit") turns addons off for a while. If Who Broke It? itself stops working in the middle of it, it can't
  turn them on again: this happens if a game patch makes it out of date, or if its saved data is damaged.
  Your addons are not lost: turn them on again in the list of addons, on the character screen.

- The notice after a session that ended badly can't tell a crash of the game from a power cut or an ended task. It lists suspects, never more.

## Reading the errors outside the game

`WTF/Account/<account>/SavedVariables/!WhoBrokeIt.lua`, written when you leave the game or reload. `WhoBrokeItDB.errors` is a list of:

| Field | |
|---|---|
| `kind` | `"error"`, `"blocked"` or `"forbidden"` |
| `msg`, `stack` | the message and the calls, as the game gives them |
| `addon` | the folder named, `"?"` unknown, `"-"` typed by the player |
| `sort` | `"broken"`, `"library"`, `"blocked"`, `"blizzard"` or `"typed"` |
| `sure` | `true` when the addon is certain, else absent |
| `count`, `first`, `time`, `last` | times seen, first and last date, last date as a number |
| `session`, `version` | start of the last session where it was seen, version of the addon then |
| `func` | the refused action |
| `old` | `true` when it comes from `!ErrorLog` and was not seen since |
| `who` | the character (GUID) that saw it last: don't share the file as it is |
| `quiet` | sessions of 10 minutes or more of this character since, with the addon loaded |

`WhoBrokeItDB.imported.ErrorLog` is the date when the entries of `!ErrorLog` were taken.

## Tests

`python tests/run.py` runs the addon in a fake game (needs `pip install lupa`).

## License

GPL v2, see `LICENSE`.
