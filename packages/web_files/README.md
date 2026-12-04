# web_files

Files the person drops on, picks for, or saves from a Flutter web app,
through the browser's own drag events, a file input and a download link. No plugin and no native code, so
there is no platform plugin API to keep up with.

```dart
FileDropRegion(
  accepts: (drag) => drag.types.every((t) => t.startsWith('image/')),
  onOver: (drag) => setState(() => _over = true),
  onLeave: () => setState(() => _over = false),
  onDrop: (drop) async {
    for (final file in drop.files) {
      upload(file.name, await file.readAsBytes());
    }
  },
  child: const DropHere(),
);

final files = await pickFiles(accept: ['image/*', '.heic']);
await saveFile('texts.csv', bytes, type: 'text/csv');
```

- A drag belongs to the innermost region under the pointer that takes it.
  A region a tap would not reach there, such as one under a dialog, is not
  asked.
- While files are dragged, a browser tells their types but not their names.
  `accepts` decides on those types; anything checked by name or size is
  checked once dropped.
- Over the app, a dropped file is never left to the browser, which would
  open it in the app's place.
- Off the web, nothing is ever dropped, `pickFiles` answers none and
  `saveFile` does nothing: `webFilesSupported` says so.
- A test drives drops through `FileDrops.instance` (`over`, `leave`, `drop`),
  the file dialog through `debugPickFilesOverride` and downloads through
  `debugSaveFileOverride`.
