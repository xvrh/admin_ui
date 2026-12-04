// The setting sample under "A setting that applies at once" in README.md,
// verbatim below the imports. docs_barrels_readme_test.dart fails when the
// two differ, and fields_instant_setting_test.dart runs it.

import 'package:admin_ui/admin_ui.dart';
import 'package:material_ui/material_ui.dart';

class LanguageSetting extends StatelessWidget {
  /// A language code.
  final String language;
  final ValueChanged<String> onChanged;

  const LanguageSetting({
    super.key,
    required this.language,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return LabeledField(
      label: 'Language',
      description: 'The language the admin is shown in.',
      child: SelectBody(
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
