import 'package:flutter/cupertino.dart';

/// Small circular profile photo, falling back to a generic person glyph
/// when the user has none set or the image fails to load.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.url, this.size = 36});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final placeholder = Icon(
      CupertinoIcons.person_crop_circle_fill,
      size: size,
      color: CupertinoColors.systemGrey2.resolveFrom(context),
    );
    if (url == null || url!.isEmpty) return placeholder;
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: Image.network(
          url!,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stack) => placeholder,
        ),
      ),
    );
  }
}
