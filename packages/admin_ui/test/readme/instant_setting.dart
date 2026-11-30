// The setting sample under "A setting that applies at once" in README.md,
// verbatim below the imports. docs_barrels_readme_test.dart fails when the
// two differ, and fields_instant_setting_test.dart runs it.

import 'package:admin_ui/admin_ui.dart';
import 'package:material_ui/material_ui.dart';

class const LanguageSetting({
  super.key,

  /// A language code.
  required final String language,
  required final ValueChanged<String> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return LabeledField(
      label: 'Language',
      description: 'The language the admin is shown in.',
      child: Select(
        value: language,
        onChanged: onChanged,
        options: const [
          SelectOption(value: 'en', label: 'English'),
          SelectOption(value: 'fr', label: 'Français'),
          SelectOption(value: 'ar', label: 'العربية'),
        ],
      ),
    );
  }
}
