import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../preview_shell.dart';
import '../demo_kit.dart';

/// Actions at the foot of a sidebar, under a rule: rows drawn as its items
/// are, their icons alone in the rail.
class SidebarActionsDemo extends StatefulWidget {
  @Preview(name: 'Sidebar actions', wrapper: adminUiPreview)
  const SidebarActionsDemo({super.key});

  @override
  State<SidebarActionsDemo> createState() => _SidebarActionsDemoState();
}

class _SidebarActionsDemoState extends State<SidebarActionsDemo> {
  var _collapsed = false;

  static const _navigation = [
    NavItem('Dashboard', icon: Icons.dashboard_outlined, selected: true),
    NavItem('Pages', icon: Icons.description_outlined),
    NavItem('Media', icon: Icons.perm_media_outlined),
  ];

  Widget _sidebar({required bool collapsed}) => SizedBox(
    height: 360,
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: Sidebar(
        collapsed: collapsed,
        entries: _navigation,
        footer: SidebarActions([
          SidebarAction(
            collapsed ? 'Expand' : 'Collapse',
            icon: collapsed
                ? Icons.keyboard_double_arrow_right_rounded
                : Icons.keyboard_double_arrow_left_rounded,
            onTap: () => setState(() => _collapsed = !_collapsed),
          ),
          SidebarAction('Sign out', icon: Icons.logout_rounded, onTap: () {}),
        ]),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return DemoPage(
      children: [
        const DemoSection('Collapse and Sign out at the foot'),
        _sidebar(collapsed: _collapsed),
        const Gap(AdminSpacing.xxl),
        const DemoSection('In the collapsed rail'),
        _sidebar(collapsed: true),
      ],
    );
  }
}
