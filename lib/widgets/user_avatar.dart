import 'package:flutter/material.dart';
import '../theme.dart';

/// Universal avatar widget used across the feed, profile, comments, etc.
/// - Shows network image if [avatarUrl] is provided
/// - Falls back to a colored circle with initials
/// - [showBorder]: adds a white inner border (used for story rings — the
///   orange ring itself is applied by the parent)
class UserAvatar extends StatelessWidget {
  final String? avatarUrl;
  final String username;
  final double size;
  final bool showBorder;
  final VoidCallback? onTap;

  const UserAvatar({
    super.key,
    this.avatarUrl,
    required this.username,
    this.size = 40,
    this.showBorder = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Widget avatar = _buildAvatar();

    return GestureDetector(
      onTap: onTap,
      child: showBorder
          ? Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: DairaTheme.bg, width: 2),
              ),
              child: ClipOval(child: avatar),
            )
          : ClipOval(
              child: SizedBox(width: size, height: size, child: avatar),
            ),
    );
  }

  Widget _buildAvatar() {
    // Use avatarUrl if provided, otherwise fall back to DiceBear free API.
    // DiceBear generates consistent avatars per username — no storage needed.
    final url = (avatarUrl != null && avatarUrl!.isNotEmpty)
        ? avatarUrl!
        : 'https://api.dicebear.com/7.x/avataaars/png?seed=${Uri.encodeComponent(username)}&backgroundColor=b6e3f4,c0aede,d1d4f9,ffd5dc,ffdfbf&size=128';

    return Image.network(
      url,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _Initials(username: username, size: size),
      loadingBuilder: (_, child, progress) {
        if (progress == null) return child;
        return _Initials(username: username, size: size);
      },
    );
  }
}

class _Initials extends StatelessWidget {
  final String username;
  final double size;
  const _Initials({required this.username, required this.size});

  // Deterministic color from username — same user always gets same color
  Color _colorFor(String name) {
    const palette = [
      Color(0xFF7F77DD), // purple
      Color(0xFF1D9E75), // teal
      Color(0xFFD85A30), // coral
      Color(0xFFD4537E), // pink
      Color(0xFF378ADD), // blue
      Color(0xFF639922), // green
      Color(0xFFBA7517), // amber
      Color(0xFFE24B4A), // red
    ];
    final idx = name.isEmpty ? 0 : name.codeUnitAt(0) % palette.length;
    return palette[idx];
  }

  String get _initials {
    if (username.isEmpty) return '?';
    final parts = username.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return username[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final color = _colorFor(username);
    return Container(
      width: size,
      height: size,
      color: color.withValues(alpha: 0.15),
      alignment: Alignment.center,
      child: Text(
        _initials,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.38,
          height: 1.0,
        ),
      ),
    );
  }
}
