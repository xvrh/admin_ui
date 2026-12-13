// The locale a set of strings is written in, as a `Locale`: what code handed
// the kit's strings and no context looks an app's own strings up by.

import 'package:admin_ui/admin_ui.dart';
import 'package:admin_ui/l10n/ar.dart';
import 'package:admin_ui/l10n/de.dart';
import 'package:admin_ui/l10n/es.dart';
import 'package:admin_ui/l10n/fr.dart';
import 'package:admin_ui/l10n/it.dart';
import 'package:admin_ui/l10n/ja.dart';
import 'package:admin_ui/l10n/ko.dart';
import 'package:admin_ui/l10n/nl.dart';
import 'package:admin_ui/l10n/pl.dart';
import 'package:admin_ui/l10n/pt.dart';
import 'package:admin_ui/l10n/tr.dart';
import 'package:admin_ui/l10n/zh.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _kit = [
  adminEn,
  adminFr,
  adminDe,
  adminEs,
  adminIt,
  adminPt,
  adminNl,
  adminPl,
  adminTr,
  adminJa,
  adminKo,
  adminZh,
  adminAr,
];

void main() {
  group('the locale of a set of strings', () {
    test('is its language', () {
      expect(const AdminLocalizationsEn().locale, const Locale('en'));
      expect(const AdminLocalizationsFr().locale, const Locale('fr'));
    });

    test('has the country of a regional name', () {
      expect(
        const AdminLocalizationsEn('pt_BR').locale,
        const Locale('pt', 'BR'),
      );
      expect(
        const AdminLocalizationsEn('en_GB').locale,
        const Locale('en', 'GB'),
      );
      expect(
        const AdminLocalizationsEn('es_419').locale,
        const Locale('es', '419'),
        reason: 'a region is a country to Locale',
      );
    });

    test('has the script of a name that says one', () {
      expect(
        const AdminLocalizationsEn('zh_Hant').locale,
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      );
      expect(
        const AdminLocalizationsEn('zh_Hant_TW').locale,
        const Locale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hant',
          countryCode: 'TW',
        ),
      );
    });

    test('reads a name written with dashes', () {
      expect(
        const AdminLocalizationsEn('pt-BR').locale,
        const Locale('pt', 'BR'),
      );
      expect(
        const AdminLocalizationsEn('sr-Latn-RS').locale,
        const Locale.fromSubtags(
          languageCode: 'sr',
          scriptCode: 'Latn',
          countryCode: 'RS',
        ),
      );
    });

    test("is the language's own, for each of the kit's", () {
      for (final language in _kit) {
        expect(
          language.strings.locale,
          language.locale,
          reason: '${language.locale}',
        );
      }
    });

    test("is the one a section's strings have too", () {
      expect(const AdminLocalizationsFr().fields.locale, const Locale('fr'));
    });
  });
}
