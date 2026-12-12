import 'dart:typed_data';

import 'package:admin_ui/files.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

WebFile _png(String name) =>
    WebFile.fromBytes(name, Uint8List.fromList([1, 2, 3]), type: 'image/png');

/// A region recording what reaches it.
class _Log {
  final events = <String>[];
  final drops = <FileDrop>[];

  FileDropRegion region(
    String name, {
    required Widget child,
    bool Function(FileDrag)? accepts,
    bool enabled = true,
  }) => FileDropRegion(
    accepts: accepts,
    enabled: enabled,
    onOver: (drag) => events.add('$name over ${drag.position}'),
    onLeave: () => events.add('$name leave'),
    onDrop: (drop) {
      events.add('$name drop ${drop.files.map((f) => f.name).join(',')}');
      drops.add(drop);
    },
    child: child,
  );
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(400, 400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(alignment: Alignment.topLeft, child: child),
    ),
  );
}

void main() {
  testWidgets('a drop belongs to the innermost region under the pointer, in '
      'its own coordinates', (tester) async {
    final log = _Log();
    await _pump(
      tester,
      log.region(
        'outer',
        child: SizedBox(
          width: 300,
          height: 300,
          child: Padding(
            padding: const EdgeInsets.all(100),
            child: log.region('inner', child: const SizedBox.expand()),
          ),
        ),
      ),
    );

    expect(
      FileDrops.instance.over(const Offset(150, 150), ['image/png']),
      isTrue,
    );
    expect(log.events, ['inner over Offset(50.0, 50.0)']);

    expect(
      FileDrops.instance.over(const Offset(20, 20), ['image/png']),
      isTrue,
    );
    expect(log.events.skip(1), [
      'inner leave',
      'outer over Offset(20.0, 20.0)',
    ]);

    expect(
      FileDrops.instance.drop(const Offset(150, 150), [_png('a.png')]),
      isTrue,
    );
    expect(log.events.skip(3), ['outer leave', 'inner drop a.png']);
    expect(log.drops.single.position, const Offset(50, 50));
  });

  testWidgets('a region that refuses what is dragged leaves it to the one '
      'around it', (tester) async {
    final log = _Log();
    await _pump(
      tester,
      log.region(
        'outer',
        child: SizedBox.square(
          dimension: 200,
          child: log.region(
            'images',
            accepts: (drag) => drag.types.every((t) => t.startsWith('image/')),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );

    FileDrops.instance.drop(const Offset(10, 10), [
      WebFile.fromBytes('notes.pdf', Uint8List(0), type: 'application/pdf'),
    ]);
    expect(log.events.last, 'outer drop notes.pdf');

    FileDrops.instance.drop(const Offset(10, 10), [_png('b.png')]);
    expect(log.events.last, 'images drop b.png');
  });

  testWidgets('a region covered by another widget, or disabled, is not '
      'asked', (tester) async {
    final log = _Log();
    await _pump(
      tester,
      SizedBox.square(
        dimension: 200,
        child: Stack(
          children: [
            log.region('under', child: const SizedBox.expand()),
            const Positioned(
              left: 0,
              top: 0,
              width: 100,
              height: 100,
              child: ColoredBox(color: Color(0xFF000000)),
            ),
            Positioned(
              left: 100,
              top: 100,
              width: 100,
              height: 100,
              child: log.region(
                'off',
                enabled: false,
                child: const SizedBox.expand(),
              ),
            ),
          ],
        ),
      ),
    );

    expect(FileDrops.instance.over(const Offset(50, 50), const []), isFalse);
    expect(FileDrops.instance.over(const Offset(150, 150), const []), isTrue);
    expect(log.events, ['under over Offset(150.0, 150.0)']);
    FileDrops.instance.leave();
    expect(log.events.last, 'under leave');
  });

  testWidgets('a region taken out of the tree is no longer asked', (
    tester,
  ) async {
    final log = _Log();
    await _pump(
      tester,
      log.region('gone', child: const SizedBox.square(dimension: 100)),
    );
    await _pump(tester, const SizedBox.square(dimension: 100));
    expect(
      FileDrops.instance.drop(const Offset(10, 10), [_png('c.png')]),
      isFalse,
    );
    expect(log.events, isEmpty);
  });

  test('a file reads its bytes when asked', () async {
    final file = _png('d.png');
    expect(file.size, 3);
    expect(await file.readAsBytes(), [1, 2, 3]);
  });

  test('picking answers none outside a browser and a macOS app, and what a '
      'test sets', () async {
    expect(filesSupported, isFalse);
    expect(await pickFiles(), isEmpty);
    expect(await pickFolder(), isNull);

    String? openedAt;
    debugPickFolderOverride = ({initialDirectory}) async {
      openedAt = initialDirectory;
      return '/photos/2026';
    };
    addTearDown(() => debugPickFolderOverride = null);
    expect(await pickFolder(initialDirectory: '/photos'), '/photos/2026');
    expect(openedAt, '/photos');

    List<String>? asked;
    debugPickFilesOverride = ({required multiple, required accept}) async {
      asked = accept;
      return [_png('e.png')];
    };
    addTearDown(() => debugPickFilesOverride = null);
    final picked = await pickFiles(accept: ['image/*', '.heic']);
    expect(picked.single.name, 'e.png');
    expect(asked, ['image/*', '.heic']);
  });

  test('saving does nothing outside a browser and a macOS app, and what a '
      'test sets', () async {
    await saveFile('a.csv', Uint8List.fromList([1]));

    final saved = <String>[];
    debugSaveFileOverride = (name, bytes, type) async =>
        saved.add('$name $type');
    addTearDown(() => debugSaveFileOverride = null);
    await saveFile('a.csv', Uint8List.fromList([1]), type: 'text/csv');
    expect(saved, ['a.csv text/csv']);
  });
}
