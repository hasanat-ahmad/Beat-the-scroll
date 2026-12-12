import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../app/widgets/loading_view.dart';
import 'focus_controller.dart';
import 'focus_timer.dart';

/// Focus tab: choose 25, 45 or 60 minutes, then start, pause, resume,
/// complete or cancel.
class FocusScreen extends StatelessWidget {
  const FocusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final focus = context.watch<FocusController>();
    return Scaffold(
      appBar: AppBar(title: const Text('Focus')),
      body: focus.restoring
          ? const LoadingView(message: 'Checking for an unfinished session')
          : _FocusBody(focus: focus),
    );
  }
}

class _FocusBody extends StatelessWidget {
  const _FocusBody({required this.focus});

  final FocusController focus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timer = focus.timer;
    final phase = focus.phase;
    final showing = phase == FocusPhase.idle ? focus.selected : timer.remaining;

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Space.lg, Space.sm, Space.lg, Space.xl),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.maxHeight - Space.sm - Space.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The length can only be chosen before a session starts; after
              // that, say which length is underway.
              if (phase == FocusPhase.idle)
                _DurationPicker(focus: focus)
              else
                SizedBox(
                  height: 48,
                  child: Center(
                    child: Text(
                      '${formatLength(timer.planned)} session',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ),
              const SizedBox(height: Space.xxl),
              Semantics(
                label: '${_spoken(showing)} remaining',
                liveRegion: false,
                excludeSemantics: true,
                child: Text(
                  _clock(showing),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.displayLarge,
                ),
              ),
              const SizedBox(height: Space.sm),
              Text(
                _status(phase),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: Space.lg),
              LinearProgressIndicator(
                value: phase == FocusPhase.idle ? 0 : timer.fraction,
              ),
              const SizedBox(height: Space.xl),
              if (focus.error != null)
                _Message(text: focus.error!, isError: true)
              else if (focus.notice != null)
                _Message(text: focus.notice!),
              if (phase == FocusPhase.completed)
                _Result(points: focus.awardedPoints ?? 0),
              const SizedBox(height: Space.lg),
              _Actions(focus: focus),
              const SizedBox(height: Space.xl),
              Text(
                "Leaving the app pauses your session. Time away doesn't count, "
                'and points are added only when a full session is confirmed.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _status(FocusPhase phase) => switch (phase) {
        FocusPhase.idle => 'Ready when you are',
        FocusPhase.running => 'Focusing',
        FocusPhase.paused => 'Paused',
        FocusPhase.completing => 'Confirming your session',
        FocusPhase.completed => 'Session complete',
        FocusPhase.cancelled => 'Session cancelled',
      };

  static String _clock(Duration d) {
    // Round up so the display never shows 00:00 while time remains.
    final total = (d.inMilliseconds / 1000).ceil();
    final h = total ~/ 3600;
    final m = (total % 3600 ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  static String _spoken(Duration d) {
    final total = (d.inMilliseconds / 1000).ceil();
    final h = total ~/ 3600;
    final m = total % 3600 ~/ 60;
    final s = total % 60;
    return '${h > 0 ? '$h hours ' : ''}$m minutes $s seconds';
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.focus});

  final FocusController focus;

  Future<void> _confirmCancel(BuildContext context) async {
    final cancel = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this session?'),
        content: const Text(
          'A cancelled session earns no points, and the time so far '
          "won't count toward today's goal.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep going'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancel session'),
          ),
        ],
      ),
    );
    if (cancel ?? false) await focus.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final busy = focus.busy;
    VoidCallback? enabled(VoidCallback action) => busy ? null : action;

    return switch (focus.phase) {
      FocusPhase.idle => FilledButton(
          onPressed: focus.selectionValid ? enabled(focus.start) : null,
          child: Text(
            focus.selectionValid
                ? 'Start ${formatLength(focus.selected)} session'
                : 'Start session',
          ),
        ),
      FocusPhase.running => _Pair(
          secondary: OutlinedButton(
            onPressed: enabled(() => _confirmCancel(context)),
            child: const Text('Cancel'),
          ),
          primary: FilledButton(
            onPressed: enabled(focus.pause),
            child: const Text('Pause'),
          ),
        ),
      FocusPhase.paused => _Pair(
          secondary: OutlinedButton(
            onPressed: enabled(() => _confirmCancel(context)),
            child: const Text('Cancel'),
          ),
          primary: FilledButton(
            onPressed: enabled(focus.resume),
            child: const Text('Resume'),
          ),
        ),
      FocusPhase.completing => FilledButton(
          // Only offered after a failed confirmation; otherwise it is in
          // flight and disabled.
          onPressed: focus.error == null ? null : enabled(focus.confirmCompletion),
          child: Text(focus.error == null ? 'Confirming…' : 'Try again'),
        ),
      FocusPhase.completed || FocusPhase.cancelled => FilledButton(
          onPressed: focus.startOver,
          child: const Text('Start another session'),
        ),
    };
  }
}

/// "25 min", "1 h", "1 h 30 min".
String formatLength(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h $m min';
}

/// Two sliders, hours and minutes, for the session length.
class _DurationPicker extends StatelessWidget {
  const _DurationPicker({required this.focus});

  final FocusController focus;

  static const _maxHours = 2;
  static const _maxMinutes = 60;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = focus.selected.inMinutes;
    final hours = focus.selectedHours;
    final minutes = focus.selectedMinutes;
    final enabled = !focus.busy;

    void set(int h, int m) => focus.setLength(hours: h, minutes: m);

    String? hint;
    if (total < FocusController.minDuration.inMinutes) {
      hint = 'Choose at least 1 minute.';
    } else if (focus.selected > FocusController.maxDuration) {
      hint = 'Sessions can be up to 2 hours.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SliderRow(
          label: 'Hours',
          value: hours,
          max: _maxHours,
          onChanged: enabled ? (h) => set(h, minutes) : null,
        ),
        _SliderRow(
          label: 'Minutes',
          value: minutes,
          max: _maxMinutes,
          onChanged: enabled ? (m) => set(hours, m) : null,
        ),
        SizedBox(
          height: 20,
          child: hint == null
              ? null
              : Text(
                  hint,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
        ),
      ],
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int max;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(label, style: theme.textTheme.bodyMedium),
        ),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            max: max.toDouble(),
            divisions: max,
            label: '$value',
            semanticFormatterCallback: (v) => '${v.round()} $label',
            onChanged:
                onChanged == null ? null : (v) => onChanged!(v.round()),
          ),
        ),
        SizedBox(
          width: 32,
          child: Text(
            '$value',
            textAlign: TextAlign.end,
            style: theme.textTheme.titleMedium?.copyWith(
              fontFeatures: tabularFigures,
            ),
          ),
        ),
      ],
    );
  }
}

class _Pair extends StatelessWidget {
  const _Pair({required this.secondary, required this.primary});

  final Widget secondary;
  final Widget primary;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: secondary),
        const SizedBox(width: Space.md),
        Expanded(child: primary),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.isError = false});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: isError
              ? theme.colorScheme.error
              : theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.points});

  final int points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      label: '$points points added',
      excludeSemantics: true,
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.tertiary,
            borderRadius: BorderRadius.circular(Radii.bar),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.md,
              vertical: Space.sm,
            ),
            child: Text(
              '+$points points',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onTertiary,
                fontFeatures: tabularFigures,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
