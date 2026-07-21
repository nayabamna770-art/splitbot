import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

/// "Continue with Google" button following Google's sign-in branding
/// guidelines (light: white pill with #747775 stroke and #1F1F1F label;
/// dark: #131314 fill with #8E918F stroke and #E3E3E3 label; the multicolor
/// "G" mark at the leading edge, medium-weight label).
///
/// Colors, stroke widths, and proportions here follow Google's official
/// branding spec and are intentionally NOT tied to AppTheme tokens — do not
/// restyle to match app theming.
///
/// The "G" is drawn with a [CustomPainter] so no image asset is needed.
class GoogleSignInButton extends StatefulWidget {
  const GoogleSignInButton({
    super.key,
    required this.onPressed,
    this.isLoading = false,
  });

  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  State<GoogleSignInButton> createState() => _GoogleSignInButtonState();
}

class _GoogleSignInButtonState extends State<GoogleSignInButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final brightness =
        CupertinoTheme.of(context).brightness ??
        MediaQuery.platformBrightnessOf(context);
    final isDark = brightness == Brightness.dark;
    final background = isDark ? const Color(0xFF131314) : CupertinoColors.white;
    final border = isDark ? const Color(0xFF8E918F) : const Color(0xFF747775);
    final label = isDark ? const Color(0xFFE3E3E3) : const Color(0xFF1F1F1F);

    return Semantics(
      button: true,
      label: 'Continue with Google',
      enabled: !widget.isLoading && widget.onPressed != null,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: widget.isLoading ? null : widget.onPressed,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 120),
            opacity: _pressed ? 0.75 : 1.0,
            child: Container(
              height: 50,
              width: double.infinity,
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(25),
                border: Border.all(color: border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.isLoading)
                    const CupertinoActivityIndicator()
                  else ...[
                    const _GoogleLogo(size: 20),
                    const SizedBox(width: 10),
                    Text(
                      'Continue with Google',
                      style: TextStyle(
                        color: label,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GoogleLogo extends StatelessWidget {
  const _GoogleLogo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: const _GoogleLogoPainter(),
    );
  }
}

/// Draws the four-color Google "G" mark.
class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  static const _blue = Color(0xFF4285F4);
  static const _green = Color(0xFF34A853);
  static const _yellow = Color(0xFFFBBC05);
  static const _red = Color(0xFFEA4335);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.22;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    double deg(double d) => d * math.pi / 180;

    canvas.drawArc(arcRect, deg(0), deg(50), false, paint..color = _blue);
    canvas.drawArc(arcRect, deg(45), deg(95), false, paint..color = _green);
    canvas.drawArc(arcRect, deg(135), deg(85), false, paint..color = _yellow);
    canvas.drawArc(arcRect, deg(215), deg(100), false, paint..color = _red);

    final center = size.center(Offset.zero);
    canvas.drawRect(
      Rect.fromLTRB(
        center.dx,
        center.dy - stroke / 2,
        size.width,
        center.dy + stroke / 2,
      ),
      Paint()..color = _blue,
    );
  }

  @override
  bool shouldRepaint(covariant _GoogleLogoPainter oldDelegate) => false;
}
