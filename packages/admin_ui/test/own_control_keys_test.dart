// The controls the kit builds from values of its own (a lane per language, a
// segment per view, an option per mode) carry keys the kit says: a test
// finds them without reading a label in the app's language, a glyph, or a
// place in a row.

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'readme/kit_keys.dart';

const _languages = AdminLanguages([adminEn]);

Widget _host(Widget child, {double width = 820, double? height}) => MaterialApp(
  theme: buildAppTheme(irisTheme.tokens),
  localizationsDelegates: _languages.delegates,
  supportedLocales: _languages.locales,
  builder: (context, navigator) => ToastScope(child: navigator!),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: width, height: height, child: child),
    ),
  ),
);

const _en = LocaleInfo(code: 'en', status: LocaleStatus.source);
const _fr = LocaleInfo(code: 'fr', status: LocaleStatus.translated);
const _ar = LocaleInfo(code: 'ar', status: LocaleStatus.missing);

/// What is under [language]'s lane key and matches [matching].
Finder _inLane(String language, Finder matching) => find.descendant(
  of: find.byKey(LaneStack.laneKey(language)),
  matching: matching,
);

Widget _lanes(List<LocaleInfo> lanes) => FieldShell(
  label: 'Title',
  mergeSemantics: false,
  child: LaneStack(lanes: lanes, laneBuilder: (l) => Text('body ${l.code}')),
);

/// Two translated fields, in English, French and Arabic: [name] keyed
/// [nameKey], and [title] above it.
class const _Translated(
  final TranslatedCell<String> name,
  final TranslatedCell<String> title,
) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => LangScope(
    locales: const [_en, _fr, _ar],
    visibleLocales: const {'en', 'fr', 'ar'},
    sourceLocale: 'en',
    activeLocale: 'en',
    onVisibleLocalesChanged: (_) {},
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Field(title, label: 'Title'),
        Field(name, key: nameKey, label: 'Name'),
      ],
    ),
  );
}

const _assets = [
  Asset(id: 'a', name: 'hero.jpg', width: 1200, height: 800),
  Asset(id: 'b', name: 'intro.mp4', type: AssetType.video),
];

const _typeFilter = ValueKey('media.type');

/// A library that keeps the view and the type its toolbar picks.
class const _Library({required final List<Object?> picked})
    extends StatefulWidget {
  @override
  State<_Library> createState() => _LibraryState();
}

class _LibraryState extends State<_Library> {
  var _view = AssetView.grid;
  AssetType? _filter;

  @override
  Widget build(BuildContext context) => AssetLibrary(
    assets: _assets,
    view: _view,
    onViewChanged: (view) => setState(() {
      widget.picked.add(view);
      _view = view;
    }),
    filter: _filter,
    typeFilterKey: _typeFilter,
    onFilterChanged: (filter) => setState(() {
      widget.picked.add(filter);
      _filter = filter;
    }),
  );
}

class _Source implements AssetSource {
  @override
  Future<AssetBrowseResult> browse({
    int index = 0,
    int size = 24,
    String? query,
    AssetType? filter,
    List<FilterCondition> where = const [],
  }) async => AssetBrowseResult(_assets, _assets.length);

  @override
  Future<Asset?> resolve(String id) async =>
      _assets.where((a) => a.id == id).firstOrNull;

  @override
  Future<Asset?> upload(
    WebFile file, {
    required String mime,
    void Function(double progress)? onProgress,
    Future<void>? cancelled,
  }) async => null;

  @override
  Future<Asset?> updateAlt(String id, Map<String, String> alt) async => null;
}

/// A picker that takes each change it hands out, recorded in [changes].
class const _Picker(
  final List<AdminAppearance> changes, {
  final List<AdminTheme>? themes,
  final Map<String, Color> accents = adminAccents,
}) extends StatefulWidget {
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  var _value = AdminAppearance(theme: irisTheme);

  @override
  Widget build(BuildContext context) => AppearancePicker(
    value: _value,
    themes: widget.themes,
    accents: widget.accents,
    onChanged: (value) => setState(() {
      widget.changes.add(value);
      _value = value;
    }),
  );
}

void main() {
  group('a lane', () {
    testWidgets('is under its language\'s key, wherever it stands', (
      tester,
    ) async {
      await tester.pumpWidget(_host(_lanes(const [_en, _fr, _ar])));
      for (final code in ['en', 'fr', 'ar']) {
        expect(find.byKey(LaneStack.laneKey(code)), findsOneWidget);
        expect(_inLane(code, find.text('body $code')), findsOneWidget);
      }
      expect(_inLane('fr', find.text('body en')), findsNothing);

      await tester.pumpWidget(_host(_lanes(const [_ar, _en])));
      expect(_inLane('ar', find.text('body ar')), findsOneWidget);
      expect(_inLane('en', find.text('body en')), findsOneWidget);
      expect(find.byKey(LaneStack.laneKey('fr')), findsNothing);
    });

    testWidgets('shown alone has its key too', (tester) async {
      await tester.pumpWidget(_host(_lanes(const [_fr])));
      expect(_inLane('fr', find.text('body fr')), findsOneWidget);
    });

    testWidgets('of a translated field takes what is typed under its key', (
      tester,
    ) async {
      final scope = LocalScope();
      addTearDown(scope.dispose);
      final name = scope.translated('name');
      final title = scope.translated('title');
      name.lane('en').set('Gloves');
      await tester.pumpWidget(_host(_Translated(name, title)));

      // Two fields have a lane each per language: the README's sample
      // looks under the key of the one it means.
      expect(find.byKey(LaneStack.laneKey('fr')), findsNWidgets(2));
      await typeFrenchName(tester, 'Gants');
      await tester.pump();
      expect(name.lane('fr').value, 'Gants');
      expect(name.lane('en').value, 'Gloves');
      expect(name.lane('ar').value, isEmpty);
      expect(title.lane('fr').value, isEmpty);

      await tester.enterText(
        find.descendant(
          of: find.byKey(nameKey),
          matching: _inLane('ar', find.byType(EditableText)),
        ),
        'قفازات',
      );
      await tester.pump();
      expect(name.lane('ar').value, 'قفازات');
      expect(title.lane('ar').value, isEmpty);
    });

    testWidgets('of a TranslatableField is keyed as a Field\'s is', (
      tester,
    ) async {
      final edits = <String, String>{};
      await tester.pumpWidget(
        _host(
          TranslatableField(
            label: 'Title',
            locales: const [_en, _fr],
            visibleLocales: const {'en', 'fr'},
            sourceLocale: 'en',
            activeLocale: 'en',
            values: const {'en': 'Summer', 'fr': 'Été'},
            onVisibleLocalesChanged: (_) {},
            onChanged: (code, text) => edits[code] = text,
          ),
        ),
      );
      await tester.enterText(_inLane('fr', find.byType(EditableText)), 'Hiver');
      expect(edits, {'fr': 'Hiver'});
    });
  });

  group('an asset library', () {
    testWidgets('has a key on each view\'s segment', (tester) async {
      final picked = <Object?>[];
      await tester.pumpWidget(_host(_Library(picked: picked), height: 600));
      for (final view in AssetView.values) {
        expect(find.byKey(AssetLibrary.viewKey(view)), findsOneWidget);
      }

      await showLibraryAsList(tester);
      await tester.pumpAndSettle();
      expect(picked, [AssetView.list]);

      await tester.tap(find.byKey(AssetLibrary.viewKey(AssetView.grid)));
      await tester.pumpAndSettle();
      expect(picked, [AssetView.list, AssetView.grid]);
    });

    testWidgets('has a key on its type filter and on each of its types', (
      tester,
    ) async {
      final picked = <Object?>[];
      await tester.pumpWidget(_host(_Library(picked: picked), height: 600));
      expect(find.byKey(_typeFilter), findsOneWidget);
      expect(find.byKey(AssetLibrary.typeKey(AssetType.video)), findsNothing);

      await tester.tap(find.byKey(_typeFilter));
      await tester.pumpAndSettle();
      for (final type in [null, ...AssetType.values]) {
        expect(find.byKey(AssetLibrary.typeKey(type)), findsOneWidget);
      }
      await tester.tap(find.byKey(AssetLibrary.typeKey(AssetType.video)));
      await tester.pumpAndSettle();
      expect(picked, [AssetType.video]);

      await tester.tap(find.byKey(_typeFilter));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(AssetLibrary.typeKey(null)));
      await tester.pumpAndSettle();
      expect(picked, [AssetType.video, null]);
    });

    testWidgets('over a controller has them too', (tester) async {
      final library = AssetLibraryController(source: _Source());
      addTearDown(library.dispose);
      await tester.pumpWidget(
        _host(
          AssetLibrary.connected(
            controller: library,
            typeFilterKey: _typeFilter,
          ),
          height: 600,
        ),
      );
      await tester.pumpAndSettle();

      await showLibraryAsList(tester);
      await tester.pumpAndSettle();
      expect(library.view, AssetView.list);

      await tester.tap(find.byKey(_typeFilter));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(AssetLibrary.typeKey(AssetType.video)));
      await tester.pumpAndSettle();
      expect(library.filter, AssetType.video);
    });

    testWidgets('has the same keys in a picker\'s dialog', (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _host(
          ModalAnchor(
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () => showAssetPicker(context, source: _Source()),
                child: const Text('open'),
              ),
            ),
          ),
          width: 1200,
          height: 900,
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      AssetView view() => tester
          .widget<Segmented<AssetView>>(find.byType(Segmented<AssetView>))
          .value;
      expect(view(), AssetView.grid);
      await tester.tap(find.byKey(AssetLibrary.viewKey(AssetView.list)));
      await tester.pumpAndSettle();
      expect(view(), AssetView.list);

      await tester.tap(find.byType(FilterMenuButton<AssetType?>));
      await tester.pumpAndSettle();
      expect(find.byKey(AssetLibrary.typeKey(AssetType.video)), findsOneWidget);
    });
  });

  testWidgets('a filter menu\'s option is found by the key it was given', (
    tester,
  ) async {
    const all = ValueKey('usage.all');
    const unused = ValueKey('usage.unused');
    final picked = <String>[];
    await tester.pumpWidget(
      _host(
        FilterMenuButton<String>(
          key: const ValueKey('usage'),
          value: 'all',
          tooltip: 'Usage',
          onChanged: picked.add,
          options: const [
            FilterMenuOption('all', 'All', key: all),
            FilterMenuOption('unused', 'Unused', key: unused),
          ],
        ),
      ),
    );
    expect(find.byKey(unused), findsNothing);

    await tester.tap(find.byKey(const ValueKey('usage')));
    await tester.pumpAndSettle();
    expect(find.byKey(all), findsOneWidget);
    await tester.tap(find.byKey(unused));
    await tester.pumpAndSettle();
    expect(picked, ['unused']);
  });

  group('an appearance picker', () {
    testWidgets('has a key on each option, of what the option picks', (
      tester,
    ) async {
      final changes = <AdminAppearance>[];
      await tester.pumpWidget(_host(_Picker(changes), width: 480));
      await tester.pump();

      for (final theme in adminThemes) {
        expect(find.byKey(AppearancePicker.themeKey(theme)), findsOneWidget);
      }
      for (final mode in ThemeMode.values) {
        expect(find.byKey(AppearancePicker.modeKey(mode)), findsOneWidget);
      }
      for (final accent in [null, ...adminAccents.values]) {
        expect(find.byKey(AppearancePicker.accentKey(accent)), findsOneWidget);
      }
      for (final density in TableDensity.values) {
        expect(
          find.byKey(AppearancePicker.densityKey(density)),
          findsOneWidget,
        );
      }

      await tester.tap(find.byKey(AppearancePicker.themeKey(carbonTheme)));
      await tester.pump();
      expect(changes.last.theme, carbonTheme);

      await pickDarkMode(tester);
      await tester.pump();
      expect(changes.last.mode, ThemeMode.dark);

      final teal = adminAccents['Teal'];
      await tester.tap(find.byKey(AppearancePicker.accentKey(teal)));
      await tester.pump();
      expect(changes.last.accent, teal);

      await tester.tap(find.byKey(AppearancePicker.accentKey(null)));
      await tester.pump();
      expect(changes.last.accent, isNull);

      await tester.tap(
        find.byKey(AppearancePicker.densityKey(TableDensity.compact)),
      );
      await tester.pump();
      expect(changes.last.density, TableDensity.compact);
      expect(changes, hasLength(5));
    });

    testWidgets('keys the radio where the segments do not fit', (tester) async {
      final changes = <AdminAppearance>[];
      await tester.pumpWidget(_host(_Picker(changes), width: 480));
      await tester.pump();
      final dark = find.byKey(AppearancePicker.modeKey(ThemeMode.dark));
      final comfortable = find.byKey(
        AppearancePicker.densityKey(TableDensity.comfortable),
      );
      Finder within<T>(Finder of) =>
          find.ancestor(of: of, matching: find.byType(T));
      expect(within<Segmented<ThemeMode>>(dark), findsOneWidget);
      expect(within<Segmented<TableDensity>>(comfortable), findsOneWidget);

      await tester.pumpWidget(_host(_Picker(changes), width: 200));
      await tester.pump();
      expect(dark, findsOneWidget);
      expect(comfortable, findsOneWidget);
      expect(within<Choice<ThemeMode>>(dark), findsOneWidget);
      expect(within<Choice<TableDensity>>(comfortable), findsOneWidget);

      await tester.tap(dark);
      await tester.pump();
      expect(changes.last.mode, ThemeMode.dark);
      await tester.tap(comfortable);
      await tester.pump();
      expect(changes.last.density, TableDensity.comfortable);
    });

    testWidgets('keys an app\'s own themes and accents', (tester) async {
      const brand = Color(0xFF14532D);
      final changes = <AdminAppearance>[];
      await tester.pumpWidget(
        _host(
          _Picker(
            changes,
            themes: [irisTheme, carbonTheme],
            accents: const {'Brand': brand},
          ),
          width: 480,
        ),
      );
      await tester.pump();
      expect(
        find.byKey(AppearancePicker.themeKey(carbonTheme)),
        findsOneWidget,
      );
      expect(
        find.byKey(AppearancePicker.accentKey(adminAccents['Teal'])),
        findsNothing,
      );

      await tester.tap(find.byKey(AppearancePicker.accentKey(brand)));
      await tester.pump();
      expect(changes.last.accent, brand);
    });
  });
}
