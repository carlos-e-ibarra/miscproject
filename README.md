# Claude Usage Pet

A small Windows widget that shows how much of your Claude plan you have used, with a pixel pet whose mood follows the number.

| Usage | Pet |
|---|---|
| Under 70% | Happy |
| 70% or more | Sweating, number turns yellow |
| 90% or more | Panicking, number turns red |
| No update for 35 minutes | Asleep, marked STALE |

## How it works

1. A Claude Code mod (`mod/usage-meter`) reads the usage numbers Claude Code already receives with each reply. It shows them above the prompt and saves them to `usage.json`.
2. The widget (`widget.ps1`) reads that file and draws the pet, the numbers and a tray icon.

It needs no login and makes no network requests.

## Files

- `widget.ps1`: the window and tray icon
- `lib.ps1`: reads the numbers and decides what to show
- `pet.ps1`: the pet's moods and pixels
- `test.ps1`: the tests
- `startup.ps1`: adds the widget to Windows startup, or removes it with `-Remove`

## Credit

Inspired by [claude-usage-tray](https://github.com/dilloncain/claude-usage-tray) by dilloncain. This is a separate program and contains none of its code.
