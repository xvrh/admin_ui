import 'package:material_ui/material_ui.dart';

import '../../../appearance/appearance_controller.dart';
import '../../../keys/settings_keys.dart';
import '../../../l10n/ref_strings.dart';
import '../../../routing/routes.dart';
import '../../../services.dart';
import 'appearance_view.dart';
import 'settings_tabs.dart';

Widget appearancePage(BuildContext context, SettingsAppearance route) =>
    const AppearanceScreen(key: SettingsKeys.appearancePage);

/// Theme, mode, accent, density, language and motion, each applied as it is
/// picked and saved to the staff member's prefs by the appearance
/// controller, so it follows them to any device.
class AppearanceScreen extends StatefulWidget {
  const AppearanceScreen({super.key});

  @override
  State<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends State<AppearanceScreen> {
  late final AppearanceController _appearance = context.services.appearance;

  @override
  void initState() {
    super.initState();
    _appearance.addListener(_onAppearance);
  }

  @override
  void dispose() {
    _appearance.removeListener(_onAppearance);
    super.dispose();
  }

  // The user menu changes the same settings while this page shows.
  void _onAppearance() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final appearance = _appearance;
    return SettingsScaffold(
      section: SettingsSection.appearance,
      subtitle: context.strings.settings.appearanceSubtitle,
      body: AppearanceView(
        appearance: appearance.look,
        onChanged: appearance.setLook,
        language: appearance.locale?.languageCode ?? deviceLanguage,
        onLanguage: (code) =>
            appearance.setLocale(code == deviceLanguage ? null : Locale(code)),
        reduceMotion: appearance.reduceMotion,
        onReduceMotion: appearance.setReduceMotion,
      ),
    );
  }
}
