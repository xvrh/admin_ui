import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../preview_shell.dart';
import '../demo_kit.dart';

/// Text to select beside controls to click, under the kit's selection area
/// and under Flutter's: slide the pointer a few pixels while clicking a
/// button in each.
class TextSelectionAreaDemo extends StatelessWidget {
  @Preview(name: 'Text selection area', wrapper: adminUiPreview)
  const TextSelectionAreaDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return DemoPage(
      children: [
        const DemoSection('TextSelectionArea'),
        DemoVariant(
          'a click that slides up to 18 pixels is a click',
          TextSelectionArea(child: _Order()),
        ),
        const DemoSection('Flutter’s SelectionArea, for comparison'),
        DemoVariant(
          'a click that slides 3 pixels starts a selection instead',
          SelectionArea(child: _Order()),
        ),
      ],
    );
  }
}

class _Order extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(AdminSpacing.lg),
    child: LiveValue<(int, bool)>(
      initial: (0, false),
      builder: (value, onChanged) {
        final (approvals, notify) = value;
        return Column(
          crossAxisAlignment: .start,
          mainAxisSize: .min,
          children: [
            Text('Order #1042, three ceramic planters, shipped on Monday.'),
            const Gap(AdminSpacing.md),
            Check(
              value: notify,
              label: 'Notify the customer',
              onChanged: (checked) => onChanged((approvals, checked)),
            ),
            const Gap(AdminSpacing.md),
            Row(
              children: [
                Button(
                  'Approve',
                  onPressed: () => onChanged((approvals + 1, notify)),
                ),
                const Gap(AdminSpacing.md),
                Text('Approved $approvals times'),
              ],
            ),
          ],
        );
      },
    ),
  );
}
