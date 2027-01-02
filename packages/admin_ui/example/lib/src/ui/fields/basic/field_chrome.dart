import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../../preview_shell.dart';
import '../../demo_kit.dart';

/// The parts a field's chrome is made of, apart from a control: a label row
/// with its required marker, the description under it, and the message line
/// below.
///
/// The marker follows the theme's `fieldStyle.requiredMark`: a trailing `*`,
/// a leading one, or, where the form marks the optional fields instead, an
/// "(optional)" on a field it validates. A message line says what is wrong,
/// what to watch out for, or that a check is under way; with nothing to say
/// it takes no room. An error outside a [LabeledField] is a [FieldErrorText],
/// 8 below the control.
class FieldChromeDemo extends StatelessWidget {
  @Preview(name: 'Field chrome', wrapper: adminUiPreview)
  const FieldChromeDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return DemoPage(
      maxWidth: 560,
      children: [
        const DemoSection('The label row'),
        DemoVariant(
          'Required: the theme marks it with a * before or after the label, '
          'or leaves it bare where the form marks the optional fields',
          FieldFeedbackScope(
            markOptional: true,
            validated: const {'company'},
            child: const _LabelRow(
              'Company',
              required: true,
              fieldId: 'company',
            ),
          ),
        ),
        DemoVariant(
          'Optional: the same form marks the fields it validates that are not '
          'required',
          FieldFeedbackScope(
            markOptional: true,
            validated: const {'nickname'},
            child: const _LabelRow('Nickname', fieldId: 'nickname'),
          ),
        ),
        const DemoVariant(
          'Not required: nothing marks it',
          _LabelRow('Website'),
        ),
        const Gap(AdminSpacing.xl),

        const DemoSection('The description under the label'),
        const DemoVariant(
          'One line',
          FieldDescription('Shown on invoices and receipts.'),
        ),
        const DemoVariant(
          'Wrapping: it takes as many lines as it needs',
          FieldDescription(
            'A note the reader sees before filling the field in, long enough '
            'to wrap on a narrow form and to be read by a screen reader as '
            'the control’s hint.',
          ),
        ),
        const Gap(AdminSpacing.xl),

        const DemoSection('The message line under the control'),
        const DemoVariant(
          'Error: the danger colour, a glyph, and a live region',
          FieldMessage(error: 'Enter a work email address.'),
        ),
        const DemoVariant(
          'Warning: what to watch out for, with the field still valid',
          FieldMessage(warning: 'This domain is outside the company’s own.'),
        ),
        const DemoVariant(
          'Checking: an async validator is under way',
          FieldMessage(pending: true),
        ),
        const DemoVariant(
          'Nothing to say: the line takes no room',
          FieldMessage(),
        ),
        const Gap(AdminSpacing.xl),

        const DemoSection('An error under a bare control'),
        const DemoVariant(
          'Outside a field, 8 below the control',
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InputField(hint: 'name@example.com'),
              FieldErrorText('Enter a work email address.'),
            ],
          ),
        ),
      ],
    );
  }
}

/// A field's label row as [LabeledField] builds it: the theme's marker, on
/// the side its `requiredMark` puts it, on the label's baseline.
class const _LabelRow(
  final String label, {
  final bool required = false,
  final String? fieldId,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final mark = FieldRequiredMarker(required: required, fieldId: fieldId);
    final leads = FieldRequiredMarker.leadsLabel(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        if (leads) mark,
        Flexible(
          child: Text(
            context.type.fieldLabelText(
              label,
              locale: Localizations.maybeLocaleOf(context),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.fieldLabel,
          ),
        ),
        if (!leads) mark,
      ],
    );
  }
}
