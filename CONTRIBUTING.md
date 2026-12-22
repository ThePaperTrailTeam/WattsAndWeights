# Contributing

Thank you for helping. These are the rules of the repository, in a short form. Read the issues before you add a feature or a new syntax. A few issues are for a person who helps a project for the first time. Leave them for such a person.

## Code

- All code is typed GDScript for Godot 4.7.2. Each variable, parameter, and return has a type. `project.godot` makes an untyped declaration an error.
- No script in `sim/` extends `Node`, and no script in `sim/` names a class from `ui/`. The simulation has no scene.
- The game is 2D in its rules, and 3D in its look. It uses no network and sends no data.
- A real part has the real name and the real specification. Check each value on the page of the maker, and put the address in `source`. Use no logo and no picture of a product.
- A test builds its own parts and texts. It does not read a value from `data/`. A test must fail before the code that makes it pass.
- Run `tools/check.sh` before each commit. It must end with `check: OK`.

## Text

- Write all text in Simplified Technical English (ASD-STE100): short sentences, the active voice, the present tense. Do not use an em-dash. Do not use an emoji. The jokes in the game are the one exception to the style, but a joke never hides a fact.
- About two of three jokes are dry. About one of three is absurd.

## Commits

- Each commit has one change. Split a feature into steps. Put the code and its tests in the same commit. Put the documentation in a different commit.
- If you change a name in many files, put that change alone in one commit.
- Write the subject line in the present tense. It says what the change does. Use a type: `feat:`, `fix:`, `docs:`, `build:`, `test:`, `refactor:`, `perf:`, or `chore:`. Do not put a version number in it.
- A person writes each commit and can answer questions about it. Do not add a co-author line or a footer that names a tool.

## Pull requests

- Keep a pull request small and about one thing. Say what it changes and how you tested it.
- A new asset needs a license that allows it (CC0 or a license that GPL-3.0 can use). Add its source, author, and license to the list in `assets/3d/ASSETS.md` and to `data/text/credits.json`.
- Your work has the license GPL-3.0, like the rest of the game.

## Faults and ideas

Use the forms on the issue page. See the README for what to tell us.
