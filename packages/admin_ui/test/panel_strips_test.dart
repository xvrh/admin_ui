import 'dart:ui' as ui;

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child, {double width = 400, AdminTokens? tokens}) =>
    MaterialApp(
      theme: buildAppTheme(tokens ?? defaultTokens),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: width, child: child),
        ),
      ),
    );

/// Every pixel inside the [RepaintBoundary] keyed [key], rendered at a
/// device pixel ratio of 1, by its offset.
Future<Color Function(int x, int y)> _pixels(
  WidgetTester tester,
  Key key,
) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final width = image.width;
    image.dispose();
    return (data!, width);
  });
  final (data, width) = bytes!;
  return (x, y) {
    final i = (y * width + x) * 4;
    return Color.fromARGB(
      data.getUint8(i + 3),
      data.getUint8(i),
      data.getUint8(i + 1),
      data.getUint8(i + 2),
    );
  };
}

final _palette = defaultTokens.palette;
final _radius = defaultTokens.radii.radiusLarge.round();
final _hairline = defaultTokens.stroke.hairline;

/// A strip's height: a small control and its padding.
final _strip = defaultTokens.sizes.small + 2 * AdminSpacing.md;

void main() {
  testWidgets('the strips are muted bands, each split from the body by a '
      'rule', (tester) async {
    const key = Key('panel');
    await tester.pumpWidget(
      _host(
        const RepaintBoundary(
          key: key,
          child: Panel(
            title: 'Notes',
            footer: Text('Saved an hour ago'),
            child: SizedBox(height: 60),
          ),
        ),
      ),
    );
    final pixel = await _pixels(tester, key);
    final headerRule = _strip.round();
    final footerRule = headerRule + _hairline.round() + 60;
    final height = footerRule + _hairline + _strip;
    expect(tester.getSize(find.byType(Panel)), Size(400, height));

    // Away from the text and the border: the band, the rule, the body.
    expect(pixel(300, headerRule ~/ 2), _palette.surfaceMuted);
    expect(pixel(300, headerRule), _palette.border);
    expect(pixel(300, headerRule + 30), _palette.surface);
    expect(pixel(300, footerRule), _palette.border);
    expect(pixel(300, footerRule + headerRule ~/ 2), _palette.surfaceMuted);

    // Each text in its band, at the strip's inset.
    final title = tester.getRect(find.text('Notes'));
    expect(title.left, AdminSpacing.xl);
    expect(title.center.dy, _strip / 2);
    expect(
      tester.getRect(find.text('Saved an hour ago')).center.dy,
      height - _strip / 2,
    );
  });

  testWidgets('the border stays over a strip at the corners', (tester) async {
    // A blue border and red strips, so a pixel says which shows.
    const border = Color(0xFF0000FF);
    final tokens = AdminTokens.from(
      palette: _palette.copyWith(
        border: border,
        surfaceMuted: const Color(0xFFFF0000),
      ),
    );
    const key = Key('panel');
    final height = 2 * (_strip + _hairline) + 60;
    final r = _radius.toDouble();
    for (final clip in [true, false]) {
      await tester.pumpWidget(
        _host(
          tokens: tokens,
          RepaintBoundary(
            key: key,
            child: Panel(
              title: 'Notes',
              footer: const SizedBox.shrink(),
              clip: clip,
              child: const SizedBox(height: 60),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(Panel)).height, height);
      final pixel = await _pixels(tester, key);
      const right = 399;
      final bottom = height.round() - 1;
      // Wholly outside the curve, nothing: no square corner of a band. The
      // arc's centre is at (r, r) in the top left corner, as in the others.
      for (var x = 0; x < r; x++) {
        for (var y = 0; y < r; y++) {
          if (Offset(r - x - 0.5, r - y - 0.5).distance < r + 1) continue;
          for (final (px, py) in [
            (x, y),
            (right - x, y),
            (x, bottom - y),
            (right - x, bottom - y),
          ]) {
            expect(pixel(px, py).a, 0, reason: 'clip: $clip, ($px, $py)');
          }
        }
      }
      // Over each strip, and beside it below the curve: the border, not
      // the band.
      expect(pixel(200, 0), border, reason: 'clip: $clip');
      expect(pixel(200, bottom), border, reason: 'clip: $clip');
      for (final y in [_strip ~/ 2, bottom - _strip ~/ 2]) {
        expect(pixel(0, y), border, reason: 'clip: $clip');
        expect(pixel(right, y), border, reason: 'clip: $clip');
      }
    }
  });

  testWidgets('a panel without strips lays out as before', (tester) async {
    const child = Key('child');
    await tester.pumpWidget(
      _host(
        const Panel(
          padding: EdgeInsets.all(AdminSpacing.xl),
          child: SizedBox(key: child, height: 40),
        ),
        width: 300,
      ),
    );
    expect(tester.getSize(find.byType(Panel)), const Size(300, 72));
    expect(
      tester.getRect(find.byKey(child)),
      const Rect.fromLTWH(16, 16, 268, 40),
    );

    // Its child takes the panel's constraints as they come: its own width
    // in a row, the whole height of a stretched panel.
    await tester.pumpWidget(
      _host(
        const Row(
          children: [
            Panel(child: SizedBox(key: child, width: 120, height: 40)),
          ],
        ),
      ),
    );
    expect(tester.getSize(find.byType(Panel)), const Size(120, 40));
    await tester.pumpWidget(
      _host(
        const SizedBox(
          height: 200,
          child: Panel(child: SizedBox(key: child, height: 40)),
        ),
      ),
    );
    expect(tester.getSize(find.byKey(child)), const Size(400, 200));

    // And nothing of a strip is built.
    for (final type in [Row, ColoredBox, Semantics]) {
      expect(
        find.descendant(of: find.byType(Panel), matching: find.byType(type)),
        findsNothing,
      );
    }
  });

  testWidgets('padding measures from the rules, and a stretched panel keeps '
      'its footer on its bottom edge', (tester) async {
    const child = Key('child');
    const end = Key('end');
    await tester.pumpWidget(
      _host(
        const SizedBox(
          height: 300,
          child: Panel(
            title: 'Notes',
            padding: EdgeInsets.all(AdminSpacing.xl),
            footer: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: SizedBox(key: end, width: 80, height: 28),
            ),
            child: SizedBox(key: child, height: 40),
          ),
        ),
      ),
    );
    final body = tester.getRect(find.byKey(child));
    expect(body.topLeft, Offset(AdminSpacing.xl, _strip + _hairline + 16));
    // The body takes the height the strips leave.
    expect(body.bottom, 300 - _strip - _hairline - AdminSpacing.xl);
    final footer = tester.getRect(find.byKey(end));
    expect(footer.right, 400 - AdminSpacing.xl);
    expect(footer.bottom, 300 - AdminSpacing.md);
  });

  testWidgets('a title alone and a title beside a small control make strips '
      'of one height', (tester) async {
    await tester.pumpWidget(
      _host(
        Column(
          children: [
            const Panel(title: 'Notes', child: SizedBox(height: 40)),
            Panel(
              title: 'Report',
              actions: [
                const Tag('Scheduled'),
                Button('Edit', size: ControlSize.small, onPressed: () {}),
              ],
              child: const SizedBox(height: 40),
            ),
          ],
        ),
      ),
    );
    final panels = find.byType(Panel);
    expect(tester.getSize(panels.first), tester.getSize(panels.last));
    expect(tester.getSize(panels.first).height, _strip + _hairline + 40);
    // The actions sit at the strip's end, after the title.
    expect(tester.getRect(find.text('Edit')).right, lessThan(400 - 16));
    expect(tester.getRect(find.byType(Button)).right, 400 - AdminSpacing.xl);
    expect(
      tester.getRect(find.byType(Tag)).right,
      tester.getRect(find.byType(Button)).left - AdminSpacing.md,
    );
  });

  testWidgets('the title is a heading, and what stands on a strip reads on '
      'its fill', (tester) async {
    late AdminPalette footerPalette;
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        Panel(
          title: 'Notes',
          footer: Builder(
            builder: (context) {
              footerPalette = context.colors;
              return const SizedBox(height: 20);
            },
          ),
          child: const SizedBox(height: 40),
        ),
      ),
    );
    expect(
      tester.getSemantics(find.text('Notes')),
      isSemantics(label: 'Notes', isHeader: true),
    );
    expect(footerPalette.surface, _palette.surfaceMuted);
    expect(
      footerPalette.foregroundMuted,
      _palette.withSurface(_palette.surfaceMuted).foregroundMuted,
    );
    semantics.dispose();
  });

  testWidgets('a strip mirrors right to left', (tester) async {
    await tester.pumpWidget(
      _host(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Panel(
            title: 'Notes',
            actions: [
              Button('Edit', size: ControlSize.small, onPressed: () {}),
            ],
            child: const SizedBox(height: 40),
          ),
        ),
      ),
    );
    expect(tester.getRect(find.text('Notes')).right, 400 - AdminSpacing.xl);
    expect(tester.getRect(find.byType(Button)).left, AdminSpacing.xl);
  });
}
