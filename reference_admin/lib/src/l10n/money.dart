import 'package:admin_ui/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// [cents] as euros in [context]'s locale: `€84.50`, `84,50 €`.
String formatMoney(BuildContext context, int cents) =>
    context.adminFormats.moneyMinor(cents, 'EUR');

/// A date in [context]'s locale, through the kit's formats so digits and
/// bidi marks match the rest of the page.
String formatDate(BuildContext context, DateTime date) {
  final locale = Localizations.localeOf(context).toLanguageTag();
  return context.adminFormats.dateFormat(DateFormat.yMMMd(locale)).format(date);
}

/// A date and time in [context]'s locale.
String formatDateTime(BuildContext context, DateTime date) {
  final locale = Localizations.localeOf(context).toLanguageTag();
  return context.adminFormats
      .dateFormat(DateFormat.yMMMd(locale).add_Hm())
      .format(date);
}
