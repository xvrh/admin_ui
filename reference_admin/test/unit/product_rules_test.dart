// A product's rules word their own messages in the form's language: a
// validator is handed the kit's strings, and the app looks its own up by
// their locale.

import 'package:admin_ui/admin_ui.dart';
import 'package:admin_ui/l10n/ar.dart';
import 'package:admin_ui/l10n/fr.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reference_admin/src/l10n/ref_strings.dart';
import 'package:reference_admin/src/screens/products/product_form.dart';

const _kit = <String, AdminLocalizations>{
  'en': AdminLocalizationsEn(),
  'fr': AdminLocalizationsFr(),
  'ar': AdminLocalizationsAr(),
};

void main() {
  test("a badly formed SKU is said in the form's language", () {
    final said = <String>{};
    for (final MapEntry(key: language, value: l10n) in _kit.entries) {
      final strings = RefStrings.lookup(Locale(language)).catalogue;
      expect(checkSkuFormat('1234', l10n), strings.skuFormat);
      expect(checkSkuFormat('PS-0142', l10n), isNull);
      said.add(checkSkuFormat('1234', l10n)!);
    }
    expect(said, hasLength(3), reason: 'one wording per language');
  });

  test("a SKU another product has is said in the form's language", () async {
    final said = <String>{};
    for (final MapEntry(key: language, value: l10n) in _kit.entries) {
      final strings = RefStrings.lookup(Locale(language)).catalogue;
      final taken = await checkSkuFree((_) async => false)('PS-0142', l10n);
      expect(taken, strings.skuTaken);
      expect(await checkSkuFree((_) async => true)('PS-0142', l10n), isNull);
      said.add(taken!);
    }
    expect(said, hasLength(3), reason: 'one wording per language');
  });

  test('the shop is asked about a SKU without the spaces around it', () async {
    final asked = <String>[];
    await checkSkuFree((sku) async {
      asked.add(sku);
      return true;
    })(' PS-0142 ', const AdminLocalizationsEn());
    expect(asked, ['PS-0142']);
  });
}
