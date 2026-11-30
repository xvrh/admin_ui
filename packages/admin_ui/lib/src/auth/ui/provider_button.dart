/// @docImport 'sign_in_form.dart';
library;

import 'package:material_ui/material_ui.dart';

import '../../common/ui/button.dart';
import '../../l10n/admin_ui_localizations.dart';
import '../../theme/sizes.dart';
import '../../theme/tokens.dart';

/// A button that signs in through an identity provider, for
/// [SignInForm.providerButtons]: the provider's mark before the label, as
/// its branding guidelines ask.
///
/// [ProviderButton.google] draws Google's four-colour "G" from the paths of
/// Google's own button assets, with no image to ship or fetch, and reads
/// "Continue with Google" in the app's language unless [label] replaces it
/// (Google's guidelines also allow "Sign in with Google" and "Sign up with
/// Google").
///
/// It is the kit's secondary button, in the theme's height, corner, outline,
/// hover and focus ring: the mark sits on the surface, which is light in a
/// light theme and dark in a dark one, as the guidelines' light and dark
/// buttons are, and never on the accent, which they forbid. The mark is half
/// the control height (20 in a 40 button, as Google draws it), leads the
/// label in every theme, and keeps its colours: disabled, it fades with the
/// label rather than turning grey, and while [loading] the spinner stands in
/// its place.
class ProviderButton extends StatelessWidget {
  /// The provider's name, as the default label says it.
  final String _brand;

  /// Draws the provider's mark in the square it is given.
  final CustomPainter _mark;

  final VoidCallback? onPressed;

  /// The label in place of the kit's "Continue with …".
  final String? label;

  final ControlSize size;

  /// Shows a spinner in the mark's place and blocks the tap, while the
  /// provider's page opens.
  final bool loading;

  /// Stretches to the full width of a bounded parent.
  final bool expand;

  final FocusNode? focusNode;
  final bool autofocus;

  /// Signs in with Google.
  const ProviderButton.google({
    super.key,
    required this.onPressed,
    this.label,
    this.size = ControlSize.medium,
    this.loading = false,
    this.expand = false,
    this.focusNode,
    this.autofocus = false,
  }) : _brand = 'Google',
       _mark = const _GoogleG();

  @override
  Widget build(BuildContext context) => Button.marked(
    label ?? context.adminL10n.shell.continueWith(_brand),
    mark: CustomPaint(
      painter: _mark,
      size: Size.square(context.sizes.height(size) / 2),
    ),
    onPressed: onPressed,
    size: size,
    loading: loading,
    expand: expand,
    focusNode: focusNode,
    autofocus: autofocus,
  );
}

const _googleBlue = Color(0xFF4285F4);
const _googleGreen = Color(0xFF34A853);
const _googleYellow = Color(0xFFFBBC04);
const _googleRed = Color(0xFFE94235);

/// Google's "G", in the 20 × 20 box and the four colours of Google's sign-in
/// button assets, whatever the theme's.
class _GoogleG extends CustomPainter {
  const _GoogleG();

  static const _box = 20.0;

  static final _parts = [
    (
      _googleBlue,
      Path()
        ..moveTo(19.6, 10.2273)
        ..cubicTo(19.6, 9.5182, 19.5364, 8.8364, 19.4182, 8.1818)
        ..lineTo(10, 8.1818)
        ..lineTo(10, 12.05)
        ..lineTo(15.3818, 12.05)
        ..cubicTo(15.15, 13.3, 14.4455, 14.3591, 13.3864, 15.0682)
        ..lineTo(13.3864, 17.5773)
        ..lineTo(16.6182, 17.5773)
        ..cubicTo(18.5091, 15.8364, 19.6, 13.2727, 19.6, 10.2273)
        ..close(),
    ),
    (
      _googleGreen,
      Path()
        ..moveTo(10, 20)
        ..cubicTo(12.7, 20, 14.9636, 19.1045, 16.6181, 17.5773)
        ..lineTo(13.3863, 15.0682)
        ..cubicTo(12.4909, 15.6682, 11.3454, 16.0227, 10, 16.0227)
        ..cubicTo(7.3954, 16.0227, 5.1909, 14.2636, 4.4045, 11.9)
        ..lineTo(1.0636, 11.9)
        ..lineTo(1.0636, 14.4909)
        ..cubicTo(2.7091, 17.7591, 6.0909, 20, 10, 20)
        ..close(),
    ),
    (
      _googleYellow,
      Path()
        ..moveTo(4.4045, 11.9)
        ..cubicTo(4.2045, 11.3, 4.0909, 10.6591, 4.0909, 10)
        ..cubicTo(4.0909, 9.3409, 4.2045, 8.7, 4.4045, 8.1)
        ..lineTo(4.4045, 5.5091)
        ..lineTo(1.0636, 5.5091)
        ..cubicTo(0.3864, 6.8591, 0, 8.3864, 0, 10)
        ..cubicTo(0, 11.6136, 0.3864, 13.1409, 1.0636, 14.4909)
        ..lineTo(4.4045, 11.9)
        ..close(),
    ),
    (
      _googleRed,
      Path()
        ..moveTo(10, 3.9773)
        ..cubicTo(11.4681, 3.9773, 12.7863, 4.4818, 13.8227, 5.4727)
        ..lineTo(16.6909, 2.6045)
        ..cubicTo(14.9591, 0.9909, 12.6954, 0, 10, 0)
        ..cubicTo(6.0909, 0, 2.7091, 2.2409, 1.0636, 5.5091)
        ..lineTo(4.4045, 8.1)
        ..cubicTo(5.1909, 5.7364, 7.3954, 3.9773, 10, 3.9773)
        ..close(),
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _box, size.height / _box);
    for (final (color, path) in _parts) {
      canvas.drawPath(path, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_GoogleG oldDelegate) => false;
}
