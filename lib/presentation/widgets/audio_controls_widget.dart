import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../providers/providers.dart';

class AudioControlsWidget extends ConsumerWidget {
  const AudioControlsWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(audioPlayerProvider);
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A2E),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 12,
            offset: const Offset(0, -4),
          )
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Seek slider
          StreamBuilder<Duration>(
            stream: player.positionStream,
            builder: (context, posSnap) {
              final position = posSnap.data ?? Duration.zero;
              return StreamBuilder<Duration?>(
                stream: player.durationStream,
                builder: (context, durSnap) {
                  final duration = durSnap.data ?? Duration.zero;
                  final maxMs =
                      duration.inMilliseconds.toDouble().clamp(1.0, double.infinity).toDouble();
                  final posMs =
                      position.inMilliseconds.toDouble().clamp(0.0, maxMs).toDouble();

                  return Column(
                    children: [
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 7),
                          overlayShape:
                              const RoundSliderOverlayShape(overlayRadius: 14),
                          activeTrackColor: scheme.primary,
                          inactiveTrackColor: scheme.primary.withValues(alpha: 0.2),
                          thumbColor: scheme.primary,
                          overlayColor: scheme.primary.withValues(alpha: 0.2),
                        ),
                        child: Slider(
                          value: posMs,
                          min: 0,
                          max: maxMs,
                          onChanged: (val) => ref
                              .read(audioPlayerProvider.notifier)
                              .seekTo(Duration(milliseconds: val.round())),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(_fmt(position),
                                style: const TextStyle(
                                    color: Colors.white54, fontSize: 11)),
                            Text(_fmt(duration),
                                style: const TextStyle(
                                    color: Colors.white54, fontSize: 11)),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),

          const SizedBox(height: 8),

          // Controls row
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Speed selector
              _SpeedSelector(ref: ref),
              
              const Spacer(),

              // Rewind 10s
              IconButton(
                icon: const Icon(Icons.replay_10_rounded, size: 28),
                color: Colors.white70,
                onPressed: () async {
                  final pos = player.position;
                  await ref.read(audioPlayerProvider.notifier).seekTo(
                        pos - const Duration(seconds: 10),
                      );
                },
              ),

              const SizedBox(width: 8),

              // Play / Pause
              StreamBuilder<PlayerState>(
                stream: player.playerStateStream,
                builder: (context, snap) {
                  final playing = snap.data?.playing ?? false;
                  return GestureDetector(
                    onTap: () =>
                        ref.read(audioPlayerProvider.notifier).playPause(),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: scheme.primary.withValues(alpha: 0.4),
                            blurRadius: 16,
                            spreadRadius: 2,
                          )
                        ],
                      ),
                      child: Icon(
                        playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                  );
                },
              ),

              const SizedBox(width: 8),

              // Forward 10s
              IconButton(
                icon: const Icon(Icons.forward_10_rounded, size: 28),
                color: Colors.white70,
                onPressed: () async {
                  final pos = player.position;
                  await ref.read(audioPlayerProvider.notifier).seekTo(
                        pos + const Duration(seconds: 10),
                      );
                },
              ),

              const Spacer(),

              // Shadowing (Loop) Toggle
              _ShadowingToggle(ref: ref),
            ],
          ),
        ],
      ),
    );
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

class _SpeedSelector extends StatelessWidget {
  final WidgetRef ref;
  const _SpeedSelector({required this.ref});

  @override
  Widget build(BuildContext context) {
    // We watch audioPlayerProvider just to trigger rebuilds when state changes
    ref.watch(audioPlayerProvider);
    final notifier = ref.read(audioPlayerProvider.notifier);
    final currentSpeed = notifier.currentSpeed;

    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: Colors.white70,
        minimumSize: Size.zero,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
      ),
      onPressed: () {
        double next;
        if (currentSpeed == 0.8) next = 1.0;
        else if (currentSpeed == 1.0) next = 1.2;
        else next = 0.8;
        notifier.setSpeed(next);
      },
      child: Text('${currentSpeed}x'),
    );
  }
}

class _ShadowingToggle extends StatelessWidget {
  final WidgetRef ref;
  const _ShadowingToggle({required this.ref});

  @override
  Widget build(BuildContext context) {
    ref.watch(audioPlayerProvider);
    final notifier = ref.read(audioPlayerProvider.notifier);
    final lessonState = ref.watch(lessonProvider);
    final isLooping = notifier.loopingIndex != null;

    return IconButton(
      icon: Icon(
        isLooping ? Icons.repeat_one_on_rounded : Icons.repeat_rounded,
        color: isLooping ? Theme.of(context).colorScheme.primary : Colors.white70,
        size: 26,
      ),
      onPressed: () {
        if (isLooping) {
          notifier.toggleLoop(notifier.loopingIndex!);
        } else {
          // Loop the current active index
          notifier.toggleLoop(lessonState.activeIndex);
        }
      },
      tooltip: isLooping ? "Stop Shadowing" : "Shadowing (Loop Line)",
    );
  }
}
