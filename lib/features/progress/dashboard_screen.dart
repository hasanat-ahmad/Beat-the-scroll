import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app/privacy_policy.dart';
import '../../app/theme.dart';
import '../../app/widgets/error_view.dart';
import '../../app/widgets/loading_view.dart';
import '../../core/contracts/contracts.dart';
import '../focus/focus_controller.dart';
import 'daily_progress.dart';
import 'leaderboard_screen.dart';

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
  StreamSubscription<bool>? _pendingSub;

  /// Some sessions are saved on the phone and not uploaded yet.
  bool _pending = false;

  @override
  void initState() {
    super.initState();
    _subscribe();
    _pendingSub = context
        .read<SessionRepository>()
        .watchPendingUploads()
        .listen((pending) {
      if (mounted && pending != _pending) setState(() => _pending = pending);
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    _pendingSub?.cancel();
    super.dispose();
  }

  void _subscribe() {
    // Users who earned points before the leaderboard existed get an entry;
    // best effort, the leaderboard screen shows its own errors.
    context
        .read<LeaderboardRepository>()
        .publishMine()
        .catchError((Object _) {});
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
        content: Text(
          _pending
              ? "Some sessions haven't uploaded yet because you're offline. "
                  'If you sign out now, they will be lost. Reconnect first '
                  'to keep them.'
              : 'Your progress is saved to your account. A session in '
                  'progress is paused.',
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
      focus.pause();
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

  Future<void> _confirmDeleteAccount() async {
    final auth = context.read<AuthService>();
    final focus = context.read<FocusController>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
          'This permanently deletes your profile, focus sessions, points, '
          "favourites, reviews and leaderboard entry. It can't be undone.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    String? password;
    if (auth.usesPassword) {
      password = await showDialog<String>(
        context: context,
        builder: (_) => const _PasswordDialog(),
      );
      if (password == null || !mounted) return;
    }

    focus.pause();
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: Space.md),
              Expanded(child: Text('Deleting your account…')),
            ],
          ),
        ),
      ),
    ));
    try {
      await auth.deleteAccount(password: password);
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Your account has been deleted.')),
      );
    } on AccountDeletionException catch (e) {
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(
          content: Text("Couldn't delete your account. Check your "
              'connection and try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<UserProfile>(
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
                pendingUploads: _pending,
                onStartFocus: widget.onStartFocus,
                onSignOut: _confirmSignOut,
                onDeleteAccount: _confirmDeleteAccount,
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({
    required this.profile,
    required this.progress,
    required this.pendingUploads,
    required this.onStartFocus,
    required this.onSignOut,
    required this.onDeleteAccount,
  });

  final UserProfile profile;
  final DailyProgress progress;
  final bool pendingUploads;
  final VoidCallback onStartFocus;
  final VoidCallback onSignOut;
  final VoidCallback onDeleteAccount;

  static const _weekdays = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday',
    'Friday', 'Saturday', 'Sunday',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              Space.page, Space.xl, Space.sm, Space.lg,
            ),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _weekdays[DateTime.now().weekday - 1],
                          style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                        ),
                        const SizedBox(height: Space.xs),
                        Text('Today', style: theme.textTheme.headlineMedium),
                      ],
                    ),
                  ),
                  PopupMenuButton<_AccountAction>(
                    tooltip: 'Account',
                    icon: Icon(
                      Icons.account_circle_outlined,
                      color: muted,
                      size: 26,
                    ),
                    onSelected: (action) => switch (action) {
                      _AccountAction.privacy => openPrivacyPolicy(context),
                      _AccountAction.signOut => onSignOut(),
                      _AccountAction.delete => onDeleteAccount(),
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: _AccountAction.privacy,
                        child: Text('Privacy policy'),
                      ),
                      const PopupMenuItem(
                        value: _AccountAction.signOut,
                        child: Text('Sign out'),
                      ),
                      PopupMenuItem(
                        value: _AccountAction.delete,
                        child: Text(
                          'Delete account',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: Space.page - Space.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: Space.xxl),
                    Semantics(
                      label: '${progress.minutesToday} of '
                          '${progress.goalMinutes} ${progress.goalMinutes == 1 ? 'minute' : 'minutes'} studied today',
                      excludeSemantics: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '${progress.minutesToday}',
                                style: theme.textTheme.displayMedium,
                              ),
                              const SizedBox(width: Space.sm + 2),
                              Flexible(
                                child: Text(
                                  'of ${progress.goalMinutes} '
                                  '${progress.goalMinutes == 1 ? 'minute' : 'minutes'}',
                                  style: theme.textTheme.titleMedium
                                      ?.copyWith(color: muted),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: Space.lg - 4),
                          _GoalBlocks(fraction: progress.fraction),
                        ],
                      ),
                    ),
                    const SizedBox(height: Space.sm + 2),
                    Text(
                      progress.motivation,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                    const SizedBox(height: Space.xxl - 4),
                    Row(
                      children: [
                        Expanded(
                          child: _Stat(
                            value: '${progress.sessionsToday}',
                            label: progress.sessionsToday == 1
                                ? 'session today'
                                : 'sessions today',
                          ),
                        ),
                        Expanded(
                          child: _Stat(
                            value: '${profile.totalPoints}',
                            label: 'points',
                          ),
                        ),
                      ],
                    ),
                    if (pendingUploads) ...[
                      const SizedBox(height: Space.lg),
                      Row(
                        children: [
                          Icon(Icons.cloud_upload_outlined,
                              size: 18, color: muted),
                          const SizedBox(width: Space.sm),
                          Expanded(
                            child: Text(
                              "Offline. Sessions are saved on this phone and "
                              'upload when you reconnect.',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: muted),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: Space.xl),
                    const Divider(),
                    _BadgeRow(earned: progress.hasFirstSession),
                    const Divider(),
                    _GoalRow(goalMinutes: profile.dailyGoalMinutes),
                    const Divider(),
                    _LeaderboardRow(points: profile.totalPoints),
                    const Divider(),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.page, Space.sm, Space.page, Space.lg,
          ),
          child: FilledButton(
            onPressed: onStartFocus,
            child: const Text('Start focusing'),
          ),
        ),
      ],
    );
  }
}

/// Today's goal as twelve blocks; filled ones are done. Orange, because they
/// are time.
class _GoalBlocks extends StatelessWidget {
  const _GoalBlocks({required this.fraction});

  final double fraction;

  static const _count = 12;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final filled = (fraction * _count).floor();
    return Row(
      children: [
        for (var i = 0; i < _count; i++) ...[
          if (i > 0) const SizedBox(width: Space.xs),
          Expanded(
            child: Container(
              height: 22,
              decoration: BoxDecoration(
                color: i < filled ? scheme.tertiary : AppColors.track,
                borderRadius: BorderRadius.circular(Radii.block),
              ),
            ),
          ),
        ],
      ],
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
          Text(value, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 2),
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

/// A plain label-and-value row between dividers.
class _Row extends StatelessWidget {
  const _Row({required this.label, required this.trailing});

  final String label;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodyLarge),
          ),
          trailing,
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
    final theme = Theme.of(context);
    return _Row(
      label: 'First focus badge',
      trailing: Text(
        earned ? 'Earned' : 'Finish one session',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: earned
              ? theme.colorScheme.onSurface
              : theme.colorScheme.onSurfaceVariant,
          fontWeight: earned ? FontWeight.w500 : FontWeight.w400,
        ),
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
        SnackBar(content: Text('Daily goal set to $minutes '
            '${minutes == 1 ? 'minute' : 'minutes'}.')),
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
    final theme = Theme.of(context);
    return _Row(
      label: 'Daily goal',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$goalMinutes min',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          TextButton(
            onPressed: () => _edit(context),
            child: const Text('Edit'),
          ),
        ],
      ),
    );
  }
}

class _LeaderboardRow extends StatelessWidget {
  const _LeaderboardRow({required this.points});

  final int points;

  @override
  Widget build(BuildContext context) {
    // Read here: pushed routes sit outside the signed-in user's providers.
    final uid = context.read<AppUser>().uid;
    return _Row(
      label: 'Leaderboard',
      trailing: TextButton(
        onPressed: () => Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => LeaderboardScreen(uid: uid, points: points),
          ),
        ),
        child: const Text('See ranks'),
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

enum _AccountAction { privacy, signOut, delete }

/// Asks an email user for their password before deleting their account.
class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (_password.text.isEmpty) return;
    Navigator.of(context).pop(_password.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Confirm your password'),
      content: TextField(
        controller: _password,
        autofocus: true,
        obscureText: true,
        decoration: const InputDecoration(labelText: 'Password'),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: _submit,
          child: const Text('Delete account'),
        ),
      ],
    );
  }
}
