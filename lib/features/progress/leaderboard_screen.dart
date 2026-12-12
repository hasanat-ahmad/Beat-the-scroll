import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../app/widgets/error_view.dart';
import '../../app/widgets/loading_view.dart';
import '../../core/contracts/contracts.dart';

/// The user's record and rank, and everyone's points, highest first.
class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key, required this.uid, required this.points});

  /// The signed-in user, to mark their row.
  final String uid;

  /// The user's current points, from their profile.
  final int points;

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  late Stream<List<LeaderboardEntry>> _top;
  late Future<Achievements> _mine;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final repo = context.read<LeaderboardRepository>();
    _top = repo.watchTop();
    // Publish first, so a new entry counts in the rank and the list.
    _mine = repo
        .publishMine()
        .catchError((Object _) {})
        .then((_) => repo.fetchAchievements(widget.points));
  }

  void _retry() => setState(_load);

  @override
  Widget build(BuildContext context) {
    final uid = widget.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Leaderboard')),
      body: SafeArea(
        child: FutureBuilder<Achievements>(
          future: _mine,
          builder: (context, mine) => StreamBuilder<List<LeaderboardEntry>>(
            stream: _top,
            builder: (context, top) {
              if (mine.hasError || top.hasError) {
                return ErrorView(
                  message: "Couldn't load the leaderboard. "
                      'Check your connection and try again.',
                  onRetry: _retry,
                );
              }
              if (!mine.hasData || !top.hasData) {
                return const LoadingView(message: 'Loading the leaderboard');
              }
              return _Body(
                uid: uid,
                points: widget.points,
                mine: mine.data!,
                entries: top.data!,
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.uid,
    required this.points,
    required this.mine,
    required this.entries,
  });

  final String uid;
  final int points;
  final Achievements mine;
  final List<LeaderboardEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final ranks = rankEntries(entries);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        Space.page, Space.md, Space.page, Space.xl,
      ),
      children: [
        Text('Your record', style: theme.textTheme.titleMedium),
        const SizedBox(height: Space.md),
        Row(
          children: [
            Expanded(
              child: _Figure(
                value: '#${mine.rank}',
                label: 'of ${mine.people} '
                    '${mine.people == 1 ? 'person' : 'people'}',
              ),
            ),
            Expanded(child: _Figure(value: '$points', label: 'points')),
          ],
        ),
        const SizedBox(height: Space.lg),
        const Divider(),
        _Line(label: 'Sessions completed', value: '${mine.completedSessions}'),
        const Divider(),
        _Line(label: 'Daily goals reached', value: '${mine.goalDays}'),
        const Divider(),
        _Line(
          label: 'First focus badge',
          value: mine.completedSessions > 0 ? 'Earned' : 'Not yet',
        ),
        const Divider(),
        const SizedBox(height: Space.xl),
        Text('Everyone', style: theme.textTheme.titleMedium),
        const SizedBox(height: Space.xs),
        Text(
          'One point for every focused minute, and '
          '${LeaderboardRepository.goalBonusPoints} more each day you '
          'reach your goal.',
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        const SizedBox(height: Space.sm),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.lg),
            child: Text(
              'Nobody has points yet. Finish a session to be first.',
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
          ),
        for (var i = 0; i < entries.length; i++)
          _EntryRow(
            rank: ranks[i],
            entry: entries[i],
            isYou: entries[i].uid == uid,
          ),
      ],
    );
  }
}

/// Standard competition ranking: equal points share a rank (1, 2, 2, 4).
/// [entries] must be sorted by points, highest first.
List<int> rankEntries(List<LeaderboardEntry> entries) {
  final ranks = <int>[];
  for (var i = 0; i < entries.length; i++) {
    final tied = i > 0 && entries[i].totalPoints == entries[i - 1].totalPoints;
    ranks.add(tied ? ranks[i - 1] : i + 1);
  }
  return ranks;
}

class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.label});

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
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Row(
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
          Text(
            value,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.rank,
    required this.entry,
    required this.isYou,
  });

  final int rank;
  final LeaderboardEntry entry;
  final bool isYou;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weight = isYou ? FontWeight.w600 : FontWeight.w400;
    final body = theme.textTheme.bodyLarge?.copyWith(fontWeight: weight);
    final name = isYou ? '${entry.displayName} (you)' : entry.displayName;
    return Semantics(
      label: 'Rank $rank, $name, ${entry.totalPoints} points',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 40,
              child: Text(
                '$rank',
                style: body?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontFeatures: tabularFigures,
                ),
              ),
            ),
            Expanded(
              child: Text(name, style: body, overflow: TextOverflow.ellipsis),
            ),
            Text(
              '${entry.totalPoints}',
              style: body?.copyWith(fontFeatures: tabularFigures),
            ),
          ],
        ),
      ),
    );
  }
}
