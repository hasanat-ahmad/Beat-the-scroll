import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../app/widgets/error_view.dart';
import '../../app/widgets/loading_view.dart';
import '../../core/contracts/contracts.dart';
import '../focus/focus_controller.dart';
import 'daily_progress.dart';

/// Home tab: today's minutes against the daily goal, sessions, points and the
/// first-session badge.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.onStartFocus});

  /// Switches to the Focus tab.
  final VoidCallback onStartFocus;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Stream<UserProfile> _profile;
  late Stream<List<FocusSession>> _sessions;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  void _subscribe() {
    _profile = context.read<ProfileRepository>().watchProfile();
    _sessions = context.read<SessionRepository>().watchSessions();
  }

  void _retry() => setState(_subscribe);

  Future<void> _confirmSignOut() async {
    final auth = context.read<AuthService>();
    final focus = context.read<FocusController>();
    final messenger = ScaffoldMessenger.of(context);
    final signOut = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'Your progress is saved to your account. A session in progress '
          'is paused.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Stay signed in'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (signOut != true) return;
    try {
      await focus.pause();
      await auth.signOut();
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text("Couldn't sign out. Check your connection and try "
              'again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Today'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: _confirmSignOut,
          ),
          const SizedBox(width: Space.sm),
        ],
      ),
      body: StreamBuilder<UserProfile>(
        stream: _profile,
        builder: (context, profileSnap) => StreamBuilder<List<FocusSession>>(
          stream: _sessions,
          builder: (context, sessionsSnap) {
            if (profileSnap.hasError || sessionsSnap.hasError) {
              return ErrorView(
                message: "Couldn't load your progress. "
                    'Check your connection and try again.',
                onRetry: _retry,
              );
            }
            final profile = profileSnap.data;
            final sessions = sessionsSnap.data;
            if (profile == null || sessions == null) {
              return const LoadingView();
            }
            final progress = DailyProgress.from(
              sessions: sessions,
              goalMinutes: profile.dailyGoalMinutes,
              now: DateTime.now(),
            );
            return _DashboardBody(
              profile: profile,
              progress: progress,
              onStartFocus: widget.onStartFocus,
            );
          },
        ),
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({
    required this.profile,
    required this.progress,
    required this.onStartFocus,
  });

  final UserProfile profile;
  final DailyProgress progress;
  final VoidCallback onStartFocus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(Space.lg, Space.sm, Space.lg, Space.xl),
      children: [
        // The goal: the one bold element on this screen.
        Semantics(
          label: '${progress.minutesToday} of ${progress.goalMinutes} '
              'minutes studied today',
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${progress.minutesToday}',
                      style: theme.textTheme.displaySmall,
                    ),
                    TextSpan(
                      text: ' / ${progress.goalMinutes} min',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.md),
              LinearProgressIndicator(value: progress.fraction),
            ],
          ),
        ),
        const SizedBox(height: Space.md),
        Text(progress.motivation, style: muted),
        const SizedBox(height: Space.lg),
        FilledButton(
          onPressed: onStartFocus,
          child: const Text('Start a focus session'),
        ),
        const SizedBox(height: Space.xl),
        _StatRow(
          sessions: progress.sessionsToday,
          points: profile.totalPoints,
        ),
        const SizedBox(height: Space.lg),
        const Divider(),
        _BadgeRow(earned: progress.hasFirstSession),
        const Divider(),
        _GoalRow(goalMinutes: profile.dailyGoalMinutes),
        const Divider(),
      ],
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.sessions, required this.points});

  final int sessions;
  final int points;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        children: [
          Expanded(
            child: _Stat(
              value: '$sessions',
              label: sessions == 1 ? 'session today' : 'sessions today',
            ),
          ),
          const VerticalDivider(width: Space.xl),
          Expanded(child: _Stat(value: '$points', label: 'lifetime points')),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: '$value $label',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontFeatures: tabularFigures,
            ),
          ),
          const SizedBox(height: Space.xs),
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _BadgeRow extends StatelessWidget {
  const _BadgeRow({required this.earned});

  final bool earned;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: earned ? scheme.tertiary : scheme.outlineVariant,
        foregroundColor:
            earned ? scheme.onTertiary : scheme.onSurfaceVariant,
        child: Icon(earned ? Icons.workspace_premium : Icons.lock_outline),
      ),
      title: const Text('First focus'),
      subtitle: Text(
        earned
            ? 'Earned for completing your first session.'
            : 'Complete one session to earn this badge.',
      ),
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow({required this.goalMinutes});

  final int goalMinutes;

  Future<void> _edit(BuildContext context) async {
    final repo = context.read<ProfileRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final minutes = await showDialog<int>(
      context: context,
      builder: (_) => _GoalDialog(initial: goalMinutes),
    );
    if (minutes == null || minutes == goalMinutes) return;
    try {
      await repo.setDailyGoal(minutes);
      messenger.showSnackBar(
        SnackBar(content: Text('Daily goal set to $minutes minutes.')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text("Couldn't save your goal. Check your connection "
              'and try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const CircleAvatar(child: Icon(Icons.flag_outlined)),
      title: const Text('Daily goal'),
      subtitle: Text('$goalMinutes minutes of focused study'),
      trailing: TextButton(
        onPressed: () => _edit(context),
        child: const Text('Edit'),
      ),
    );
  }
}

class _GoalDialog extends StatefulWidget {
  const _GoalDialog({required this.initial});

  final int initial;

  @override
  State<_GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends State<_GoalDialog> {
  static const _max = 720; // 12 hours

  final _formKey = GlobalKey<FormState>();
  late final _field = TextEditingController(text: '${widget.initial}');

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  String? _validate(String? value) {
    final minutes = int.tryParse(value?.trim() ?? '');
    if (minutes == null) return 'Enter a number of minutes.';
    if (minutes <= 0) return 'The goal must be more than 0 minutes.';
    if (minutes > _max) return 'Keep the goal to $_max minutes or less.';
    return null;
  }

  void _save() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop(int.parse(_field.text.trim()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Daily goal'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _field,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'Minutes per day',
            suffixText: 'min',
          ),
          validator: _validate,
          onFieldSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save goal')),
      ],
    );
  }
}
