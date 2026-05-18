import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../theme.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/services.dart';
import '../../widgets/widgets.dart';

const _allTags = [
  'Fitness', 'Learning', 'Mental Health', 'Creativity',
  'Career', 'Lifestyle', 'Finance', 'Nutrition', 'Mindfulness',
];

class EditProfileScreen extends ConsumerStatefulWidget {
  final UserModel user;
  const EditProfileScreen({super.key, required this.user});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _bioCtrl;
  late List<String> _selectedTags;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.user.displayName);
    _bioCtrl  = TextEditingController(text: widget.user.bio ?? '');
    _selectedTags = List.from(widget.user.interestTags);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() => _saving = true);
    try {
      await ref.read(profileServiceProvider).updateProfile(
        uid: widget.user.uid,
        displayName: name,
        bio: _bioCtrl.text.trim(),
        interestTags: _selectedTags,
      );
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Profile updated.'),
          backgroundColor: DairaTheme.successGreen,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not save. Please try again.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showCustomUrlDialog(BuildContext context) {
    final ctrl = TextEditingController(text: widget.user.avatarUrl ?? '');
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: DairaTheme.surface,
        title: const Text('Custom avatar URL',
            style: TextStyle(color: DairaTheme.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Paste a direct image URL (Gravatar, Imgur, etc).\n'
              'Leave blank to use your auto-generated avatar.',
              style: TextStyle(color: DairaTheme.textSecondary,
                  fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              style: const TextStyle(
                  color: DairaTheme.textPrimary, fontSize: 14),
              decoration: const InputDecoration(
                  hintText: 'https://...'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel',
                style: TextStyle(color: DairaTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final url = ctrl.text.trim();
              await ref.read(profileServiceProvider).updateProfile(
                uid: widget.user.uid,
                avatarUrl: url.isEmpty
                    ? ProfileService.diceBearUrl(widget.user.username)
                    : url,
              );
            },
            child: const Text('Save',
                style: TextStyle(color: DairaTheme.accent,
                    fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DairaTheme.bg,
      appBar: AppBar(
        backgroundColor: DairaTheme.bg,
        leading: const BackButton(color: DairaTheme.textPrimary),
        title: const Text('Edit profile'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(
                        color: DairaTheme.accent, strokeWidth: 2))
                : const Text('Save', style: TextStyle(
                    color: DairaTheme.accent,
                    fontWeight: FontWeight.w700, fontSize: 15)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Avatar — DiceBear auto-generated, no storage cost
            Center(
              child: Column(
                children: [
                  UserAvatar(
                    avatarUrl: widget.user.avatarUrl,
                    username: widget.user.username,
                    size: 88,
                  ),
                  const SizedBox(height: 8),
                  Text('Auto-generated avatar · free, no upload needed',
                      style: DairaText.timestamp),
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: () => _showCustomUrlDialog(context),
                    child: Text('Use a custom image URL',
                        style: DairaText.taskLabel.copyWith(fontSize: 12)),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),

            _Label('Display name'),
            const SizedBox(height: 8),
            TextField(
              controller: _nameCtrl,
              style: const TextStyle(
                  color: DairaTheme.textPrimary, fontSize: 15),
              decoration: const InputDecoration(hintText: 'Your name'),
            ),

            const SizedBox(height: 20),

            _Label('Bio'),
            const SizedBox(height: 8),
            TextField(
              controller: _bioCtrl,
              maxLines: 3,
              style: const TextStyle(
                  color: DairaTheme.textPrimary, fontSize: 15),
              decoration: const InputDecoration(
                  hintText: 'Tell people what you\'re working on…'),
            ),

            const SizedBox(height: 24),

            _Label('Interests'),
            const SizedBox(height: 4),
            Text('These shape your Discover feed.',
                style: DairaText.username.copyWith(fontSize: 12)),
            const SizedBox(height: 12),

            Wrap(
              spacing: 8, runSpacing: 8,
              children: _allTags.map((tag) {
                final selected = _selectedTags.contains(tag);
                return GestureDetector(
                  onTap: () => setState(() {
                    if (selected) _selectedTags.remove(tag);
                    else _selectedTags.add(tag);
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: selected
                          ? DairaTheme.accentSoft
                          : DairaTheme.surfaceAlt,
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(
                        color: selected
                            ? DairaTheme.accent.withValues(alpha: 0.4)
                            : DairaTheme.border,
                        width: 0.5,
                      ),
                    ),
                    child: Text(tag, style: TextStyle(
                      color: selected
                          ? DairaTheme.accent
                          : DairaTheme.textSecondary,
                      fontWeight: selected
                          ? FontWeight.w600
                          : FontWeight.w400,
                      fontSize: 13,
                    )),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Text(text,
      style: DairaText.displayName.copyWith(fontSize: 13));
}
