# CLAUDE.md

`packages/admin_ui` is a public package that apps follow from `main`. Its
README, CHANGELOG, code, tests and history name no app that uses it, and no
person or company behind one: describe a need in generic terms ("an app
needs per-language menus") and invent neutral example data.

## Tooling

- Run Dart and Flutter through fvm (`fvm dart …`, `fvm flutter …`); `.fvmrc`
  pins the version CI runs.
- `fvm dart run tool/format.dart [--check] [<paths>]` is the formatter CI
  checks with: `dart format`, sorted imports, relative imports in `lib/`.
- `fvm dart analyze --fatal-infos` must be clean.
- `fvm flutter test --platform chrome test/browser` (from
  `packages/admin_ui`): what only a browser has. `flutter test` skips it.
- `fvm dart run tool/check_constraints.dart`: every dependency constraint
  admits the latest release, or `heldBack` says why not.
- `fvm dart run tool/check_tree_shaking.dart` (from `packages/admin_ui`):
  a web build of an app that lists English alone holds no other language.
- `fvm dart run tool/check_floor.dart --flutter=<a 3.47 SDK>`: the kit
  resolved alone on the oldest Flutter its `environment: flutter:` admits,
  analyzed and tested. An app may build it with that Flutter.
- `.fvmrc` is the only place the Flutter version is written; every workflow
  installs the one it names, except the floor job, which reads the floor
  from the kit's pubspec. Each Monday the Upgrade workflow moves it to the
  latest beta and runs `tool/upgrade.dart` (every dependency to its latest
  release) in one pull request, whose breakage is fixed on its branch.
- `main` takes a change only as a squashed pull request whose checks pass;
  nothing pushes to it directly. `AGENTS.md` is this file, for other agents.
- The Review workflow keeps one comment on a pull request with Gemini's
  review of its latest push against this file. It decides nothing: fix a
  point that holds, and reply to one that does not with why.

## What consumers inherit

Apps follow this repository's default branch by git, with no `ref:`, and the
commit sits in their lockfile. So what is written here reaches them with their
next upgrade, and three things must never need a change on their side:

- **No `dependency_overrides` a consumer would have to copy.** Overrides do not
  propagate: one that a package here needs to resolve or to compile leaves
  every app broken until it copies it. An override for this repository's own
  tooling may sit at the root, with a comment that says when it goes.
- **No `implements` of a third-party interface.** A minor release that adds a
  member to that interface breaks the class, and every app with it. Wrap the
  object and delegate to it, or extend what the package offers for it.
- **One URL.** Apps depend on this repository as
  `https://github.com/xvrh/admin_ui.git`. Every other spelling
  (another owner, no `.git`, ssh) is a second source of the same package to
  pub, and two apps that disagree cannot share a lockfile's view of it.

## Material comes from material_ui

Import `package:material_ui/material_ui.dart` and
`package:cupertino_ui/cupertino_ui.dart`, never `package:flutter/material.dart`
or `cupertino.dart`: they are a second copy of Material whose `Theme` the kit
cannot see. `fvm dart fix --apply --code=migrate_design_widgets` rewrites one,
and `test/material_ui_imports_test.dart` fails on one.

## Code style

- **A constructor that only takes fields is the class's primary
  constructor**, the fields declared in it, each with its doc comment and
  annotations; a mutable field is `var T x`: `class const
  CommentFieldButton({super.key, required final int count, …}) extends
  StatelessWidget {`. One with an initializer list or a body, a private
  named one, a class with several generative constructors, and a demo's
  constructor carrying its `@Preview` (flutterware looks for it there) stay
  as they are. The SDK's `use_primary_constructors` stays off: it also flags
  every class with no constructor.
- **What is written as JSON is json_serializable**, under `@wire`
  (`reference_admin/lib/src/api/wire.dart`: fields by name, dates in UTC),
  its `.g.dart` from `fvm dart run build_runner build` (from
  `reference_admin`), committed; CI fails on a stale one. A model only
  written writes its getters too, unless `@JsonKey(includeToJson: false)`
  (`OrderLine.totalCents`). By hand when the JSON is not the fields:
  `ColumnLayout` leaves out what is empty and reads what is missing as
  empty, `CropValue` writes its rect as a list.

## Snapshots and versions

- `api.txt` is the public surface: `fvm dart run tool/gen_barrels.dart` (from
  `packages/admin_ui`) after adding or removing a public declaration.
- `looks.txt` is every theme's resolved tokens: `fvm dart run
  tool/gen_looks.dart` after changing a token.
- Each language's `date_data.dart` is intl's: `fvm dart run
  tool/gen_date_data.dart` after adding a language or when intl's data moves.
- Below 1.0 a breaking change bumps the minor, anything else the patch; a
  change of look is breaking. Record each change in `CHANGELOG.md` under the
  next version, looks under a heading of their own. A rename, or a widget
  replaced by another, removes the old name in the same change, with no
  deprecated alias, as long as there is a clear replacement: its CHANGELOG
  entry says what to write instead.
- An app follows `main`: a git dependency with no `ref:`, whose commit its
  `pubspec.lock` holds and its `pub upgrade` moves. So `main` is always
  releasable, and nothing is tagged.

## Looking at a widget

Every demo in `packages/admin_ui/example` has a `@Preview` wrapped in
`adminUiPreview`. Render one rather than building a harness
(`alias fw='fvm dart run flutterware'`, from the repository root):

```sh
fw run previews entries --package=packages/admin_ui/example
fw run previews screenshot --entry='lib/src/ui/primitives/button.dart#ButtonDemo.new'
fw run previews audit --package=packages/admin_ui/example
fw compare   # this branch's previews and scenarios against its merge base
```

No pixel goldens: the sweeps in `packages/admin_ui/example/test/sweeps` pump
every demo and fail on an exception or an overflow. The Compare workflow runs
`fw compare` on every pull request and keeps one comment on it with the
pictures that moved, base beside head. Read it once the run is done: the
description says why each finding is meant, and a moved look is recorded in
`CHANGELOG.md`.
