// AssetDetailView's sections: the app's own blocks in the body, after the
// details and the URL, in order, each after the body's gap. showAssetDetail
// passes them through.

import 'package:admin_ui/src/assets/ui/asset_library.dart';
import 'package:admin_ui/src/common/ui/modal_anchor.dart';
import 'package:admin_ui/src/forms/asset_detail.dart';
import 'package:admin_ui/src/theme/spacing.dart';
import 'package:admin_ui/src/theme/theme.dart';
import 'package:admin_ui/src/theme/tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _asset = Asset(
  id: '42',
  name: 'harbour.jpg',
  width: 2400,
  height: 1600,
  url: 'https://cdn.example.com/harbour.jpg',
);

Widget _section(String key) =>
    SizedBox(key: ValueKey(key), height: 40, child: Text(key));

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double width = 420,
}) async {
  tester.view.physicalSize = const Size(900, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Scaffold(
        body: Align(
          alignment: AlignmentDirectional.topStart,
          child: SizedBox(width: width, height: 1300, child: child),
        ),
      ),
    ),
  );
}

Rect _rect(WidgetTester tester, String key) =>
    tester.getRect(find.byKey(ValueKey(key)));

void main() {
  testWidgets('sections follow the details and the URL, in order', (
    tester,
  ) async {
    await _pump(
      tester,
      AssetDetailView(
        asset: _asset,
        onDismiss: () {},
        sections: [_section('used-in'), _section('history')],
      ),
    );
    final id = tester.getRect(find.text('42'));
    final url = tester.getRect(find.text(_asset.url!));
    final usedIn = _rect(tester, 'used-in');
    final history = _rect(tester, 'history');

    expect(usedIn.top, greaterThan(id.bottom));
    expect(usedIn.top, greaterThan(url.bottom));
    expect(history.top - usedIn.bottom, AdminSpacing.xl);
    expect(
      usedIn.left,
      tester.getRect(find.text(_asset.name)).left,
      reason: 'in the body’s padding',
    );
  });

  testWidgets('no sections leave the body as it was', (tester) async {
    await _pump(tester, AssetDetailView(asset: _asset, onDismiss: () {}));
    final before = tester.getRect(find.text(_asset.url!));

    await _pump(
      tester,
      AssetDetailView(
        asset: _asset,
        onDismiss: () {},
        sections: [_section('used-in')],
      ),
    );
    expect(tester.getRect(find.text(_asset.url!)), before);
  });

  testWidgets('showAssetDetail passes the sections through', (tester) async {
    final modals = ModalAnchorController();
    await _pump(
      tester,
      ModalAnchor(controller: modals, child: const SizedBox.expand()),
      width: 900,
    );

    showAssetDetail(modals, asset: _asset, sections: [_section('used-in')]);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('used-in')), findsOneWidget);
    expect(
      _rect(tester, 'used-in').top,
      greaterThan(tester.getRect(find.text(_asset.url!)).bottom),
    );
  });
}
