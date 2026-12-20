# Contributing to VeltroxUI

Thanks for helping. Bug reports, ideas, translations and pull requests are all welcome.

## Reporting a bug or asking for a feature

Use the [issue forms](https://github.com/haktocan/VeltroxUI/issues/new/choose). For a bug, the most useful
thing is the smallest script that shows the problem, plus any `[VeltroxUI]` lines from the developer console (F9).

## Setting up

You need [Node.js](https://nodejs.org) (for the build) and an executor (for testing in game).

```
git clone https://github.com/haktocan/VeltroxUI
cd VeltroxUI
npm install
node build.js
```

`node build.js` bundles `src/` into `dist/main.lua` and `dist/main.min.lua`, checks the syntax of both and of
`Example.lua`, lists any text that has no translation yet, and writes `docs/data.js` for the theme builder.
Never edit the files in `dist/` by hand: they are rebuilt from `src/`.

## Where things are

| Folder | What is in it |
| --- | --- |
| `src/init.lua` | the library entry: `CreateWindow`, `Notify`, themes, fonts, cleanup |
| `src/Core/` | shared parts: utilities, themes, icons, assets and GIFs, sounds, configs, the key system, languages |
| `src/Window/` | the window, the sidebar and search, the settings page, screen buttons |
| `src/Elements/` | every element (`Button.lua`, `Toggle.lua`, `Table.lua`, ...) and `Container.lua`, which adds them to tabs |
| `locales/` | the library's own text in each language, one JSON file per language |
| `tests/smoke.lua` | the smoke test, run in an executor |
| `docs/` | the theme builder: open `docs/index.html` in a browser |

New modules in `src/` are picked up by the build on their own.

## Rules for code

- **Luau that also parses as Lua 5.1.** The build checks the syntax with a Lua 5.1 parser, so use
  `x = x + 1`, not `x += 1`, and `math.floor(a / b)`, not `a // b`.
- **Old scripts must keep working.** Add options; don't rename or remove them. A new option should have a
  default that keeps the old behaviour, unless the old behaviour was a bug.
- **Text players see goes through `T()`.** Write `T("No results")`, then add the phrase to every file in
  `locales/`. The build warns about anything missing.
- **Clean up after yourself.** Connections, loops and instances an element makes must stop when the
  element is destroyed and when the library unloads (`VeltroxUI:Unload()`).
- **Think about phones.** Anything you hover on PC needs a tap or long press on touch screens, and
  buttons should be big enough to hit with a thumb.
- **Original art only.** Images, icons and sounds must be your own work or under a license that allows it.
  Don't copy them from other hubs or libraries.
- Use tabs for indentation, like the rest of the code.

## Testing

Run the smoke test in an executor, on both builds, before opening a pull request:

```lua
getgenv().VeltroxSmoke = { Source = "dist/main.min.lua" }  -- a file in the workspace, or a link
loadstring(readfile("tests/smoke.lua"))()
```

It prints `PASS` or `FAIL` for every check and a total at the end. It uses its own folder, so your saved
keys and settings stay as they are. If you add a feature, add checks for it to `tests/smoke.lua`.

Then try your change by hand, on PC and (if it affects touch players) on a phone or tablet.

## Translations

Each file in `locales/` maps the English text to one language. To fix a translation, edit the file. To add
a language, copy an existing file to `locales/<code>.json` (the Roblox language code, like `ja` or `pt-br`),
set `_name` to the language's own name, and translate every value. The build picks it up on its own.
Keep every `%s` and `%d` in place: the build checks that they match.

## Pull requests

- Keep one change per pull request, and say what it does and why.
- Add screenshots for anything people can see (hide names and avatars).
- Update the README for new options and add a line to `CHANGELOG.md`.
- Commit messages follow the style in the history: `feat: ...` for new things, `fix: ...` for fixes.

By contributing, you agree that your work is released under the [MIT License](LICENSE).
