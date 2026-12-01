import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../preview_shell.dart';
import '../demo_kit.dart';

/// Sidebar items led by a widget in their icon's place: a record's avatar,
/// and a mark the app draws, which takes the row's colour as an icon does.
/// Every sidebar is live: an item becomes the current one.
class SidebarLeadingDemo extends StatelessWidget {
  @Preview(name: 'Sidebar item leading', wrapper: adminUiPreview)
  const SidebarLeadingDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return const DemoPage(
      maxWidth: 1180,
      children: [
        DemoSection('An item is led by its icon, or by a widget in its place'),
        Wrap(
          spacing: AdminSpacing.xxl,
          children: [
            _Variant('Records and an app\'s own mark', page: 'North Store'),
            _Variant('The rail', page: 'North Store', collapsed: true),
          ],
        ),
      ],
    );
  }
}

class _Variant extends StatefulWidget {
  final String caption;
  final String page;
  final bool collapsed;

  const _Variant(this.caption, {required this.page, this.collapsed = false});

  @override
  State<_Variant> createState() => _VariantState();
}

class _VariantState extends State<_Variant> {
  late var _page = widget.page;

  NavItem _workspace(String name) => NavItem(
    name,
    leading: Avatar(name: name, size: 20, shape: AvatarShape.rounded),
    value: name,
    onTap: () => setState(() => _page = name),
  );

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: Sidebar.widthOf(context),
      child: DemoVariant(
        widget.caption,
        SizedBox(
          height: 360,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Sidebar(
              collapsed: widget.collapsed,
              selected: _page,
              entries: [
                NavItem(
                  'Dashboard',
                  icon: Icons.dashboard_outlined,
                  value: 'Dashboard',
                  onTap: () => setState(() => _page = 'Dashboard'),
                ),
                NavItem(
                  'Studio',
                  leading: const _Mark(),
                  value: 'Studio',
                  onTap: () => setState(() => _page = 'Studio'),
                ),
                const NavSection('Workspaces'),
                _workspace('North Store'),
                _workspace('Harbor Studio'),
                _workspace('Atlas Partners'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A mark of the app's own, as an SVG icon would be: drawn in the colour
/// and at the size the row gives an icon.
class _Mark extends StatelessWidget {
  const _Mark();

  @override
  Widget build(BuildContext context) {
    final icon = IconTheme.of(context);
    final size = icon.size ?? 16;
    return CustomPaint(
      size: Size.square(size),
      painter: _MarkPainter(icon.color ?? context.colors.foreground),
    );
  }
}

class _MarkPainter extends CustomPainter {
  final Color color;

  const _MarkPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w / 8;
    final diamond = Path()
      ..moveTo(w / 2, w / 8)
      ..lineTo(w * 7 / 8, w / 2)
      ..lineTo(w / 2, w * 7 / 8)
      ..lineTo(w / 8, w / 2)
      ..close();
    canvas
      ..drawPath(diamond, stroke)
      ..drawCircle(Offset(w / 2, w / 2), w / 10, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.color != color;
}
