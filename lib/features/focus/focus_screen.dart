import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../app/widgets/loading_view.dart';
import 'focus_controller.dart';
import 'focus_timer.dart';
import 'timer_dial.dart';

/// Focus tab: set a length with the hours and minutes sliders, then start,
/// pause, resume, complete or cancel. The dial shows the time left.
class FocusScreen extends StatelessWidget {
  const FocusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final focus = context.watch<FocusController>();
    return Scaffold(
      body: SafeArea(
        child: focus.restoring
            ? const LoadingView(message: 'Checking for an unfinished session')
            : _FocusBody(focus: focus),
      ),
    );
  }
}

class _FocusBody extends StatelessWidget {
  const _FocusBody({required this.focus});

  final FocusController focus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final timer = focus.timer;
    final phase = focus.phase;
    final idle = phase == FocusPhase.idle;
    final showing = idle ? focus.selected : timer.remaining;
    final length = idle ? focus.selected : timer.planned;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final dial = (constraints.maxWidth - 2 * Space.page)
                  .clamp(160.0, 240.0);
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  Space.page, Space.xl, Space.page, Space.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      idle ? 'New session' : '${formatLength(length)} session',
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                    const SizedBox(height: Space.xs),
                    Text('Focus', style: theme.textTheme.headlineMedium),
                    const SizedBox(height: Space.xl),
                    Center(
                      child: SizedBox(
                        width: dial,
                        child: RepaintBoundary(
                          child: TimerDial(left: showing, length: length),
                        ),
                      ),
                    ),
                    const SizedBox(height: Space.xl - 4),
                    Semantics(
                      label: '${_spoken(showing)} '
                          '${idle ? 'session length' : 'remaining'}',
                      excludeSemantics: true,
                      child: Text(
                        _clock(showing),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.displayLarge,
                      ),
                    ),
                    const SizedBox(height: Space.sm - 2),
                    Text(
                      _status(phase),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                    if (idle) ...[
                      const SizedBox(height: Space.lg),
                      _LengthPicker(focus: focus),
                    ],
                    if (phase == FocusPhase.completed) ...[
                      const SizedBox(height: Space.lg),
                      _Result(
                        points: focus.awardedPoints ?? 0,
                        waiting: focus.waitingToUpload,
                      ),
                    ],
                    if (focus.error != null || focus.notice != null) ...[
                      const SizedBox(height: Space.md),
                      if (focus.error != null)
                        _Message(text: focus.error!, isError: true)
                      else
                        _Message(text: focus.notice!),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.page, Space.sm, Space.page, Space.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Actions(focus: focus),
              const SizedBox(height: Space.sm + 2),
              Text(
                'Leaving the app pauses the session. Only full sessions '
                'earn points.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _status(FocusPhase phase) => switch (phase) {
        FocusPhase.idle => 'Set the length below',
        FocusPhase.running => 'left',
        FocusPhase.paused => 'Paused',
        FocusPhase.completing => 'Saving your session',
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
    if (cancel ?? false) focus.cancel();
  }

  @override
  Widget build(BuildContext context) {
    return switch (focus.phase) {
      FocusPhase.idle => FilledButton(
          onPressed: focus.start,
          child: Text('Start ${formatLength(focus.selected)} session'),
        ),
      FocusPhase.running => _Pair(
          secondary: OutlinedButton(
            onPressed: () => _confirmCancel(context),
            child: const Text('Cancel'),
          ),
          primary: FilledButton(
            onPressed: focus.pause,
            child: const Text('Pause'),
          ),
        ),
      FocusPhase.paused => _Pair(
          secondary: OutlinedButton(
            onPressed: () => _confirmCancel(context),
            child: const Text('Cancel'),
          ),
          primary: FilledButton(
            onPressed: focus.resume,
            child: const Text('Resume'),
          ),
        ),
      FocusPhase.completing => const FilledButton(
          onPressed: null,
          child: Text('Saving…'),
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

/// Session length: large minus and plus buttons in 5-minute steps, common
/// lengths one tap away, and the number itself opens a field for an exact
/// value.
class _LengthPicker extends StatelessWidget {
  const _LengthPicker({required this.focus});

  final FocusController focus;

  static const _step = 5;
  static const _presets = [15, 25, 30, 45, 60, 90, 120];

  /// Next multiple of 5 up or down; 1 minute is the floor.
  static int _stepped(int minutes, int direction) {
    if (direction > 0) {
      return minutes < _step ? _step : (minutes ~/ _step + 1) * _step;
    }
    if (minutes <= _step) return FocusController.minMinutes;
    final down = minutes % _step == 0 ? minutes - _step : minutes ~/ _step * _step;
    return down;
  }

  Future<void> _type(BuildContext context) async {
    final minutes = await showDialog<int>(
      context: context,
      builder: (_) => _MinutesDialog(initial: focus.selectedMinutes),
    );
    if (minutes != null) focus.setMinutes(minutes);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final minutes = focus.selectedMinutes;
    final canLower = minutes > FocusController.minMinutes;
    final canRaise = minutes < FocusController.maxMinutes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _StepButton(
              icon: Icons.remove,
              tooltip: '5 minutes less',
              onPressed: canLower
                  ? () => focus.setMinutes(_stepped(minutes, -1))
                  : null,
            ),
            Expanded(
              child: Semantics(
                button: true,
                label: 'Session length ${formatLength(focus.selected)}. '
                    'Tap to type minutes.',
                excludeSemantics: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(Radii.control),
                  onTap: () => _type(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.sm),
                    child: Column(
                      children: [
                        Text(
                          formatLength(focus.selected),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontFeatures: tabularFigures,
                          ),
                        ),
                        Text(
                          'Tap to type',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _StepButton(
              icon: Icons.add,
              tooltip: '5 minutes more',
              onPressed: canRaise
                  ? () => focus.setMinutes(_stepped(minutes, 1))
                  : null,
            ),
          ],
        ),
        const SizedBox(height: Space.md),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: Space.sm,
          runSpacing: Space.sm,
          children: [
            for (final preset in _presets)
              ChoiceChip(
                label: Text(formatLength(Duration(minutes: preset))),
                selected: minutes == preset,
                showCheckmark: false,
                onSelected: (_) => focus.setMinutes(preset),
              ),
          ],
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      height: 64,
      child: IconButton.outlined(
        tooltip: tooltip,
        iconSize: 28,
        onPressed: onPressed,
        icon: Icon(icon),
      ),
    );
  }
}

/// Type an exact length in minutes.
class _MinutesDialog extends StatefulWidget {
  const _MinutesDialog({required this.initial});

  final int initial;

  @override
  State<_MinutesDialog> createState() => _MinutesDialogState();
}

class _MinutesDialogState extends State<_MinutesDialog> {
  late final _field = TextEditingController(text: '${widget.initial}');
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _save() {
    if (_form.currentState?.validate() ?? false) {
      Navigator.of(context).pop(int.parse(_field.text.trim()));
    }
  }

  static String? _validate(String? value) {
    final minutes = int.tryParse(value?.trim() ?? '');
    if (minutes == null) return 'Enter a number of minutes.';
    if (minutes < FocusController.minMinutes) {
      return 'Choose at least 1 minute.';
    }
    if (minutes > FocusController.maxMinutes) {
      return 'Sessions can be up to 120 minutes.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Session length'),
      content: Form(
        key: _form,
        child: TextFormField(
          controller: _field,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'Minutes (1 to 120)',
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
        FilledButton(onPressed: _save, child: const Text('Set length')),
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
  const _Result({required this.points, required this.waiting});

  final int points;

  /// Saved on the phone, not uploaded yet.
  final bool waiting;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = '$points ${points == 1 ? 'point' : 'points'}';
    return Semantics(
      liveRegion: true,
      child: Column(
        children: [
          Text(
            '$label added',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          if (waiting) ...[
            const SizedBox(height: Space.xs),
            Text(
              "You're offline. The session is saved on this phone and "
              'uploads when you reconnect.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}
