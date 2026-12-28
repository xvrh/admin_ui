import 'package:admin_ui/fields.dart';
import 'package:admin_ui/shell.dart';
import 'package:admin_ui/theme.dart';
import 'package:admin_ui/widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../../api/shop_api.dart';
import '../../../keys/settings_keys.dart';
import '../../../l10n/ref_strings.dart';
import '../../../routing/routes.dart';
import '../../../services.dart';
import '../../../widgets/page_width.dart';

/// The settings pages, in the order their tabs show.
enum SettingsSection {
  appearance(Icons.palette_outlined),
  profile(Icons.person_outline),
  shop(Icons.storefront_outlined);

  final IconData icon;

  const SettingsSection(this.icon);

  /// Its tab's label, and the page's name in the browser's tab.
  String label(SettingsStrings strings) => switch (this) {
    appearance => strings.appearanceTitle,
    profile => strings.profileTitle,
    shop => strings.shopTab,
  };
}

/// A settings page: the shared "Settings" title, the strip of settings pages
/// the role may open, then [body] in a readable column.
///
/// The sidebar has one Settings item; the strip is how its pages reach each
/// other. The shop settings page takes it too, so the three read as one place.
class const SettingsScaffold({
  super.key,
  required final SettingsSection section,
  final String? subtitle,
  required final Widget body,
  final Widget? bottomBar,
}) extends StatelessWidget {
  /// The widest a settings page's content grows: the app's one page width.
  static const maxWidth = pageMaxWidth;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings.settings;
    return PageScaffold(
      title: strings.settingsTitle,
      browserTitle: section.label(strings),
      subtitle: subtitle,
      maxWidth: maxWidth,
      tabs: SettingsTabs(current: section),
      bottomBar: bottomBar,
      body: body,
    );
  }
}

/// The strip of settings pages; the shop's only for a role that manages it.
class const SettingsTabs({super.key, required final SettingsSection current})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final strings = context.strings.settings;
    final session = context.services.session;
    final sections = [
      SettingsSection.appearance,
      SettingsSection.profile,
      if (session.can(Permission.manageShop)) SettingsSection.shop,
    ];
    return Tabs(
      key: SettingsKeys.tabs,
      tabs: [
        for (final section in sections)
          TabItem(section.label(strings), icon: section.icon),
      ],
      selected: sections.indexOf(current),
      onChanged: (i) => context.go(switch (sections[i]) {
        SettingsSection.appearance => const SettingsAppearance(),
        SettingsSection.profile => const SettingsProfile(),
        SettingsSection.shop => const SettingsShop(),
      }),
    );
  }
}

/// One card of a settings page: a titled, bordered group whose [children]
/// stack with the kit's field rhythm.
class const SettingsCard({
  super.key,
  required final String title,
  final String? description,
  required final List<Widget> children,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return FieldGroup(
      title: title,
      description: description,
      boxed: true,
      spacing: AdminSpacing.xl,
      children: children,
    );
  }
}
