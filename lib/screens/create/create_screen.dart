import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../theme.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';

class CreateScreen extends ConsumerStatefulWidget {
  const CreateScreen({super.key});

  @override
  ConsumerState<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends ConsumerState<CreateScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _nameCtrl = TextEditingController();
  final _goalCtrl = TextEditingController();
  int _days = 30;
  bool _isPublic = false;
  String? _category;
  bool _generating = false;
  bool _saving = false;
  String? _error;
  List<DailyTask> _generatedTasks = [];

  final _durations = [7, 14, 21, 30, 60, 90];
  final _categories = [
    'Fitness', 'Learning', 'Mental Health',
    'Creativity', 'Career', 'Lifestyle',
  ];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _nameCtrl.dispose();
    _goalCtrl.dispose();
    super.dispose();
  }

  // ── AI generation ──────────────────────────────────────────────────────────
  // Calls the Anthropic API to break down a goal into daily tasks.
  // NOTE: In production this call should go through YOUR backend
  // (Cloud Function) to keep the API key off the device.
  Future<void> _generate() async {
    final goal = _goalCtrl.text.trim();
    if (goal.isEmpty) return;

    setState(() {
      _generating = true;
      _error = null;
      _generatedTasks = [];
    });

    try {
      final prompt = '''
You are a challenge designer. The user wants to: "$goal" in $_days days.

Return ONLY a valid JSON array (no markdown, no preamble) of exactly $_days task objects.
Each object must have:
- "day": integer (1 to $_days)
- "title": string (max 60 chars, action-oriented, starts with a verb)
- "description": string (1 sentence, practical tip, max 100 chars)

Example format:
[{"day":1,"title":"Walk 10 minutes after dinner","description":"Start small — consistency beats intensity on day 1."},...]
''';

      final response = await http.post(
        Uri.parse('https://api.anthropic.com/v1/messages'),
        headers: {
          'Content-Type': 'application/json',
          'anthropic-version': '2023-06-01',
        },
        body: jsonEncode({
          'model': 'claude-sonnet-4-20250514',
          'max_tokens': 4000,
          'messages': [
            {'role': 'user', 'content': prompt}
          ],
        }),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data   = jsonDecode(response.body);
        final text   = (data['content'] as List).first['text'] as String;
        final clean  = text.trim().replaceAll(RegExp(r'^```json|```$', multiLine: true), '');
        final rawList= jsonDecode(clean) as List;
        setState(() {
          _generatedTasks = rawList
              .asMap()
              .entries
              .map((e) => DailyTask.fromMap(
                    Map<String, dynamic>.from(e.value as Map),
                    day: e.key + 1,
                  ))
              .toList();
          _nameCtrl.text = _nameCtrl.text.isEmpty ? goal : _nameCtrl.text;
        });
      } else if (response.statusCode == 429) {
        setState(() => _error = 'Too many requests. Please wait a moment.');
      } else {
        setState(() => _error = 'Generation failed. Please try again.');
      }
    } on Exception catch (e) {
      setState(() =>
          _error = e.toString().contains('timeout')
              ? 'Request timed out. Check your connection.'
              : 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  // ── Save challenge ─────────────────────────────────────────────────────────
  Future<void> _save(List<DailyTask> tasks) async {
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Please enter a challenge name.');
      return;
    }
    if (tasks.isEmpty) {
      setState(() => _error = 'No tasks to save.');
      return;
    }

    setState(() { _saving = true; _error = null; });

    try {
      final user = ref.read(currentUserProvider).asData?.value;
      final id = await ref.read(challengeServiceProvider).createChallenge(
        name: _nameCtrl.text.trim(),
        totalDays: _days,
        tasks: tasks,
        isPublic: _isPublic,
        category: _category,
        creatorUsername: user?.username,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Challenge created! 🎉'),
          backgroundColor: DairaTheme.successGreen,
          behavior: SnackBarBehavior.floating,
        ));
        // Reset state
        _nameCtrl.clear();
        _goalCtrl.clear();
        setState(() {
          _generatedTasks = [];
          _days = 30;
          _isPublic = false;
          _category = null;
        });
        // Switch to Challenges tab — MainShell exposes this via key
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    } catch (e) {
      setState(() => _error = 'Could not create challenge. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DairaTheme.bg,
      body: NestedScrollView(
        physics: const BouncingScrollPhysics(),
        headerSliverBuilder: (_, __) => [
          SliverAppBar(
            pinned: true,
            backgroundColor: DairaTheme.bg,
            elevation: 0,
            scrolledUnderElevation: 0,
            automaticallyImplyLeading: false,
            title: Text('New challenge',
                style: Theme.of(context).appBarTheme.titleTextStyle),
            bottom: TabBar(
              controller: _tabs,
              indicatorColor: DairaTheme.accent,
              indicatorSize: TabBarIndicatorSize.label,
              indicatorWeight: 2,
              labelColor: DairaTheme.accent,
              unselectedLabelColor: DairaTheme.textSecondary,
              labelStyle: const TextStyle(
                  fontWeight: FontWeight.w600, fontSize: 14),
              tabs: const [
                Tab(text: '✨  AI Generate'),
                Tab(text: '✏️  Manual'),
              ],
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabs,
          children: [
            _AiTab(
              nameCtrl: _nameCtrl,
              goalCtrl: _goalCtrl,
              days: _days,
              isPublic: _isPublic,
              category: _category,
              generating: _generating,
              saving: _saving,
              error: _error,
              generatedTasks: _generatedTasks,
              categories: _categories,
              durations: _durations,
              onDaysChanged: (v) => setState(() => _days = v),
              onPublicChanged: (v) => setState(() => _isPublic = v),
              onCategoryChanged: (v) => setState(() => _category = v),
              onGenerate: _generate,
              onSave: () => _save(_generatedTasks),
            ),
            _ManualTab(
              nameCtrl: _nameCtrl,
              days: _days,
              isPublic: _isPublic,
              category: _category,
              saving: _saving,
              error: _error,
              categories: _categories,
              durations: _durations,
              onDaysChanged: (v) => setState(() => _days = v),
              onPublicChanged: (v) => setState(() => _isPublic = v),
              onCategoryChanged: (v) => setState(() => _category = v),
              onSave: _save,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── AI tab ───────────────────────────────────────────────────────────────────
class _AiTab extends StatelessWidget {
  final TextEditingController nameCtrl;
  final TextEditingController goalCtrl;
  final int days;
  final bool isPublic;
  final String? category;
  final bool generating;
  final bool saving;
  final String? error;
  final List<DailyTask> generatedTasks;
  final List<String> categories;
  final List<int> durations;
  final ValueChanged<int> onDaysChanged;
  final ValueChanged<bool> onPublicChanged;
  final ValueChanged<String?> onCategoryChanged;
  final VoidCallback onGenerate;
  final VoidCallback onSave;

  const _AiTab({
    required this.nameCtrl,
    required this.goalCtrl,
    required this.days,
    required this.isPublic,
    required this.category,
    required this.generating,
    required this.saving,
    required this.error,
    required this.generatedTasks,
    required this.categories,
    required this.durations,
    required this.onDaysChanged,
    required this.onPublicChanged,
    required this.onCategoryChanged,
    required this.onGenerate,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Goal input
          _SectionLabel('What do you want to achieve?'),
          const SizedBox(height: 8),
          TextField(
            controller: goalCtrl,
            maxLines: 2,
            style: const TextStyle(
                color: DairaTheme.textPrimary, fontSize: 15),
            decoration: const InputDecoration(
              hintText:
                  'e.g. Learn Spanish, Run a 5K, Read 12 books this year…',
            ),
          ),

          const SizedBox(height: 20),

          // Duration
          _SectionLabel('Duration'),
          const SizedBox(height: 10),
          _DurationPicker(
              selected: days,
              options: durations,
              onChanged: onDaysChanged),

          const SizedBox(height: 20),

          // Category
          _SectionLabel('Category (optional)'),
          const SizedBox(height: 10),
          _CategoryPicker(
              selected: category,
              options: categories,
              onChanged: onCategoryChanged),

          const SizedBox(height: 20),

          // Make public toggle
          _PublicToggle(isPublic: isPublic, onChanged: onPublicChanged),

          const SizedBox(height: 24),

          // Error
          if (error != null) ...[
            _ErrorBanner(error!),
            const SizedBox(height: 12),
          ],

          // Generate button
          if (generatedTasks.isEmpty)
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: DairaTheme.accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                onPressed: generating ? null : onGenerate,
                child: generating
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2)),
                          SizedBox(width: 12),
                          Text('Generating…',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15)),
                        ],
                      )
                    : const Text('Generate challenge',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 16)),
              ),
            )
          else ...[
            // Name override
            _SectionLabel('Challenge name'),
            const SizedBox(height: 8),
            TextField(
              controller: nameCtrl,
              style: const TextStyle(
                  color: DairaTheme.textPrimary, fontSize: 15),
              decoration:
                  const InputDecoration(hintText: 'Give it a name'),
            ),

            const SizedBox(height: 20),

            // Preview tasks
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('${generatedTasks.length} daily tasks',
                    style: DairaText.displayName),
                GestureDetector(
                  onTap: onGenerate,
                  child: Text('Regenerate',
                      style: DairaText.taskLabel
                          .copyWith(fontSize: 13)),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Show first 5 tasks as preview
            ...generatedTasks.take(5).map((t) => _TaskPreviewRow(task: t)),

            if (generatedTasks.length > 5)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                    '+ ${generatedTasks.length - 5} more tasks',
                    style: DairaText.username.copyWith(fontSize: 13)),
              ),

            const SizedBox(height: 24),

            // Start challenge button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: DairaTheme.successGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                onPressed: saving ? null : onSave,
                child: saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : const Text('Start challenge',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 16)),
              ),
            ),
          ],

          const SizedBox(height: 40),
        ],
      ),
    );
  }
}

// ─── Manual tab ───────────────────────────────────────────────────────────────
class _ManualTab extends StatefulWidget {
  final TextEditingController nameCtrl;
  final int days;
  final bool isPublic;
  final String? category;
  final bool saving;
  final String? error;
  final List<String> categories;
  final List<int> durations;
  final ValueChanged<int> onDaysChanged;
  final ValueChanged<bool> onPublicChanged;
  final ValueChanged<String?> onCategoryChanged;
  final Future<void> Function(List<DailyTask>) onSave;

  const _ManualTab({
    required this.nameCtrl,
    required this.days,
    required this.isPublic,
    required this.category,
    required this.saving,
    required this.error,
    required this.categories,
    required this.durations,
    required this.onDaysChanged,
    required this.onPublicChanged,
    required this.onCategoryChanged,
    required this.onSave,
  });

  @override
  State<_ManualTab> createState() => _ManualTabState();
}

class _ManualTabState extends State<_ManualTab> {
  final List<TextEditingController> _taskCtrls = [];

  @override
  void initState() {
    super.initState();
    _syncControllers();
  }

  void _syncControllers() {
    final needed = widget.days;
    while (_taskCtrls.length < needed) {
      _taskCtrls.add(TextEditingController());
    }
    while (_taskCtrls.length > needed) {
      _taskCtrls.removeLast().dispose();
    }
  }

  @override
  void didUpdateWidget(covariant _ManualTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.days != widget.days) {
      setState(_syncControllers);
    }
  }

  @override
  void dispose() {
    for (final c in _taskCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  List<DailyTask> _buildTasks() {
    return _taskCtrls.asMap().entries
        .where((e) => e.value.text.trim().isNotEmpty)
        .map((e) => DailyTask(day: e.key + 1, title: e.value.text.trim()))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel('Challenge name'),
          const SizedBox(height: 8),
          TextField(
            controller: widget.nameCtrl,
            style: const TextStyle(
                color: DairaTheme.textPrimary, fontSize: 15),
            decoration:
                const InputDecoration(hintText: 'e.g. 30-day morning run'),
          ),

          const SizedBox(height: 20),

          _SectionLabel('Duration'),
          const SizedBox(height: 10),
          _DurationPicker(
              selected: widget.days,
              options: widget.durations,
              onChanged: (v) {
                widget.onDaysChanged(v);
                setState(_syncControllers);
              }),

          const SizedBox(height: 20),

          _SectionLabel('Category (optional)'),
          const SizedBox(height: 10),
          _CategoryPicker(
              selected: widget.category,
              options: widget.categories,
              onChanged: widget.onCategoryChanged),

          const SizedBox(height: 20),

          _PublicToggle(
              isPublic: widget.isPublic,
              onChanged: widget.onPublicChanged),

          const SizedBox(height: 24),

          _SectionLabel('Daily tasks (${widget.days} days)'),
          const SizedBox(height: 4),
          Text('You can add tasks for all days, or just the first few.',
              style: DairaText.username.copyWith(fontSize: 12)),
          const SizedBox(height: 12),

          ...List.generate(widget.days, (i) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 32,
                  child: Text('${i + 1}',
                      style: DairaText.username.copyWith(fontSize: 13),
                      textAlign: TextAlign.right),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _taskCtrls[i],
                    style: const TextStyle(
                        color: DairaTheme.textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Day ${i + 1} task…',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          )),

          const SizedBox(height: 12),

          if (widget.error != null) ...[
            _ErrorBanner(widget.error!),
            const SizedBox(height: 12),
          ],

          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: DairaTheme.accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              onPressed: widget.saving
                  ? null
                  : () => widget.onSave(_buildTasks()),
              child: widget.saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                  : const Text('Start challenge',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 16)),
            ),
          ),

          const SizedBox(height: 40),
        ],
      ),
    );
  }
}

// ─── Shared sub-widgets ───────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(text,
      style: DairaText.displayName.copyWith(fontSize: 14));
}

class _DurationPicker extends StatelessWidget {
  final int selected;
  final List<int> options;
  final ValueChanged<int> onChanged;
  const _DurationPicker(
      {required this.selected,
      required this.options,
      required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((d) {
        final sel = selected == d;
        return GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onChanged(d);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: sel ? DairaTheme.accent : DairaTheme.surfaceAlt,
              borderRadius: BorderRadius.circular(100),
              border: Border.all(
                color: sel ? DairaTheme.accent : DairaTheme.border,
                width: 0.5,
              ),
            ),
            child: Text('$d days',
                style: TextStyle(
                  color: sel ? Colors.white : DairaTheme.textSecondary,
                  fontWeight: sel ? FontWeight.w700 : FontWeight.w400,
                  fontSize: 13,
                )),
          ),
        );
      }).toList(),
    );
  }
}

class _CategoryPicker extends StatelessWidget {
  final String? selected;
  final List<String> options;
  final ValueChanged<String?> onChanged;
  const _CategoryPicker(
      {required this.selected,
      required this.options,
      required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((cat) {
        final sel = selected == cat;
        return GestureDetector(
          onTap: () => onChanged(sel ? null : cat),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: sel ? DairaTheme.accentSoft : DairaTheme.surfaceAlt,
              borderRadius: BorderRadius.circular(100),
              border: Border.all(
                color: sel
                    ? DairaTheme.accent.withValues(alpha: 0.4)
                    : DairaTheme.border,
                width: 0.5,
              ),
            ),
            child: Text(cat,
                style: TextStyle(
                  color: sel
                      ? DairaTheme.accent
                      : DairaTheme.textSecondary,
                  fontWeight: sel ? FontWeight.w600 : FontWeight.w400,
                  fontSize: 13,
                )),
          ),
        );
      }).toList(),
    );
  }
}

class _PublicToggle extends StatelessWidget {
  final bool isPublic;
  final ValueChanged<bool> onChanged;
  const _PublicToggle({required this.isPublic, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: DairaDecor.card,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Share with community',
                    style: DairaText.displayName.copyWith(fontSize: 14)),
                const SizedBox(height: 3),
                Text(
                  'Others can discover and join your challenge.',
                  style: DairaText.username.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          Switch(
            value: isPublic,
            onChanged: onChanged,
            activeColor: DairaTheme.accent,
          ),
        ],
      ),
    );
  }
}

class _TaskPreviewRow extends StatelessWidget {
  final DailyTask task;
  const _TaskPreviewRow({required this.task});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: DairaTheme.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Text('${task.day}',
                style: DairaText.taskLabel.copyWith(fontSize: 10)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(task.title,
                style: DairaText.caption.copyWith(
                    color: DairaTheme.textPrimary, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner(this.message);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0x1FE24B4A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: const Color(0x3FE24B4A), width: 0.5),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded,
              color: Color(0xFFE24B4A), size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message,
                style: const TextStyle(
                    color: Color(0xFFE24B4A), fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
