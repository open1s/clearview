import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/services/session_timer.dart';

enum ImmersiveScene {
  ocean('深海静流', 'OCEAN DRIFT', '让视线离开屏幕，沉入一片安静的蓝。', Color(0xFF061B35), Color(0xFF0E5572), Color(0xFF71D7E8), Icons.waves_rounded),
  forest('林间微风', 'FOREST BREEZE', '放松肩颈，望向房间另一端的真实景物。', Color(0xFF102B27), Color(0xFF28634B), Color(0xFFB9E6A4), Icons.forest_rounded),
  cosmos('星空漫游', 'COSMIC PAUSE', '给注意力一点留白，让远处成为视线的落点。', Color(0xFF17152F), Color(0xFF493D78), Color(0xFFC9B8FF), Icons.auto_awesome_rounded);

  const ImmersiveScene(this.title, this.eyebrow, this.description, this.deep, this.mid, this.glow, this.icon);
  final String title;
  final String eyebrow;
  final String description;
  final Color deep;
  final Color mid;
  final Color glow;
  final IconData icon;
}

class ScenarioModePage extends StatefulWidget {
  const ScenarioModePage({super.key, this.onCompleted, this.onSessionActiveChanged});

  /// Fired once when a countdown reaches zero, with the time actually spent
  /// running it; pausing, resetting or leaving early never fires it.
  final void Function(Duration elapsed)? onCompleted;

  /// Reports whether a countdown is running so the shell can hold reminders
  /// while the user rests, the same rule a guided routine follows.
  final ValueChanged<bool>? onSessionActiveChanged;

  @override
  State<ScenarioModePage> createState() => _ScenarioModePageState();
}

class _ScenarioModePageState extends State<ScenarioModePage> with SingleTickerProviderStateMixin {
  late final AnimationController _ambient;
  late final SessionTimer _timer;
  ImmersiveScene _scene = ImmersiveScene.ocean;
  int _durationSeconds = 60;
  Duration _remaining = const Duration(seconds: 60);
  bool _started = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _ambient = AnimationController(vsync: this, duration: const Duration(seconds: 24))..repeat();
    _timer = SessionTimer(
      onTick: (value) {
        if (mounted) setState(() => _remaining = value);
      },
      onComplete: _onComplete,
    );
  }

  @override
  void dispose() {
    widget.onSessionActiveChanged?.call(false);
    _timer.dispose();
    _ambient.dispose();
    super.dispose();
  }

  void _onComplete() {
    if (!mounted) return;
    setState(() {
      _completed = true;
      _started = false;
    });
    widget.onSessionActiveChanged?.call(false);
    // The countdown always runs the full chosen duration, so that is the
    // time actually spent.
    widget.onCompleted?.call(Duration(seconds: _durationSeconds));
  }

  String get _time {
    final minutes = _remaining.inMinutes.toString().padLeft(2, '0');
    final seconds = _remaining.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _chooseDuration(int seconds) {
    if (_started && !_completed) return;
    setState(() {
      _durationSeconds = seconds;
      _remaining = Duration(seconds: seconds);
      _completed = false;
      _started = false;
    });
  }

  void _start() {
    if (_completed || _remaining == Duration.zero) {
      setState(() {
        _remaining = Duration(seconds: _durationSeconds);
        _completed = false;
      });
    }
    setState(() => _started = true);
    _timer.start(_remaining);
    widget.onSessionActiveChanged?.call(true);
  }

  void _pause() {
    _timer.pause();
    setState(() => _started = false);
    widget.onSessionActiveChanged?.call(false);
  }

  void _reset() {
    _timer.reset();
    setState(() {
      _remaining = Duration(seconds: _durationSeconds);
      _started = false;
      _completed = false;
    });
    widget.onSessionActiveChanged?.call(false);
  }

  @override
  Widget build(BuildContext context) {
    final scene = _scene;
    final progress = _durationSeconds == 0 ? 0.0 : 1 - _remaining.inSeconds / _durationSeconds;
    return AnimatedBuilder(
      animation: _ambient,
      builder: (context, _) => ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Container(
          constraints: const BoxConstraints(minHeight: 690),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [scene.deep, scene.mid, Color.lerp(scene.deep, const Color(0xFF090D1C), 0.42)!],
            ),
          ),
          child: Stack(children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _AtmospherePainter(
                  phase: _ambient.value,
                  glow: scene.glow,
                  scene: scene,
                ),
              ),
            ),
            Positioned(
              top: -100, right: -90,
              child: _GlowOrb(color: scene.glow.withValues(alpha: 0.13), size: 330),
            ),
            Positioned(
              bottom: -170, left: -100,
              child: _GlowOrb(color: scene.glow.withValues(alpha: 0.10), size: 420),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(30, 26, 30, 28),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.13)),
                    ),
                    child: const Text('CLEARVIEW  /  IMMERSIVE MODE', style: TextStyle(color: Colors.white70, fontSize: 10, letterSpacing: 1.5, fontWeight: FontWeight.w700)),
                  ),
                  const Spacer(),
                  const Icon(Icons.graphic_eq_rounded, color: Colors.white54, size: 17),
                  const SizedBox(width: 7),
                  const Text('静谧视觉体验', style: TextStyle(color: Colors.white60, fontSize: 11)),
                ]),
                const SizedBox(height: 34),
                Text(scene.eyebrow, style: TextStyle(color: scene.glow, fontSize: 11, letterSpacing: 3.2, fontWeight: FontWeight.w800)),
                const SizedBox(height: 9),
                Text(scene.title, style: const TextStyle(color: Colors.white, fontSize: 34, height: 1.1, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
                const SizedBox(height: 9),
                Text(scene.description, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 26),
                _ScenePicker(
                  selected: scene,
                  onSelected: (value) {
                    if (_started) return;
                    setState(() {
                      _scene = value;
                    });
                  },
                ),
                const SizedBox(height: 30),
                Center(
                  child: SizedBox(
                    width: 260,
                    height: 260,
                    child: Stack(alignment: Alignment.center, children: [
                      Container(
                        width: 252, height: 252,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
                          boxShadow: [BoxShadow(color: scene.glow.withValues(alpha: 0.10 + _ambient.value * 0.04), blurRadius: 45, spreadRadius: 8)],
                        ),
                      ),
                      SizedBox(
                        width: 224, height: 224,
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 2.5,
                          backgroundColor: Colors.white.withValues(alpha: 0.13),
                          valueColor: AlwaysStoppedAnimation<Color>(scene.glow),
                        ),
                      ),
                      Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(_completed ? Icons.check_circle_outline_rounded : scene.icon, color: scene.glow, size: 30),
                        const SizedBox(height: 12),
                        Text(_completed ? '完成' : _time, style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.w300, letterSpacing: 2, fontFeatures: [FontFeature.tabularFigures()])),
                        const SizedBox(height: 6),
                        Text(_completed ? '这一刻，只属于你' : (_started ? 'STAY IN THE MOMENT' : 'YOUR PAUSE, YOUR SPACE'), style: const TextStyle(color: Colors.white54, fontSize: 9, letterSpacing: 2)),
                      ]),
                    ]),
                  ),
                ),
                const SizedBox(height: 24),
                Center(child: Text(
                  _completed
                    ? '体验完成。慢慢回到自己的节奏。'
                    : (_started ? '把视线移向真实远处，轻轻放松眼睛。' : '选择一处喜欢的风景，开始一段短暂休息。'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                )),
                const SizedBox(height: 20),
                Center(child: Wrap(spacing: 9, children: [
                  for (final seconds in [20, 60, 180])
                    _DurationChip(
                      label: seconds == 20 ? '20 秒' : seconds == 60 ? '1 分钟' : '3 分钟',
                      selected: _durationSeconds == seconds,
                      enabled: !_started,
                      onTap: () => _chooseDuration(seconds),
                    ),
                ])),
                const SizedBox(height: 17),
                Center(child: Wrap(spacing: 10, alignment: WrapAlignment.center, children: [
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: scene.glow,
                      foregroundColor: const Color(0xFF102033),
                      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                    ),
                    onPressed: _started ? null : _start,
                    child: Text(_completed ? '再次体验' : (_remaining.inSeconds < _durationSeconds ? '继续体验' : '进入场景')),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                    ),
                    onPressed: _started ? _pause : (_remaining.inSeconds < _durationSeconds && !_completed ? _reset : null),
                    child: Text(_started ? '暂停' : '重置'),
                  ),
                ])),
                const SizedBox(height: 16),
                const Center(child: Text(
                  '场景动画仅用于营造氛围，不代表眼睛正在对焦远处。请实际看向窗外或房间远端。',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white38, fontSize: 10),
                )),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _ScenePicker extends StatelessWidget {
  const _ScenePicker({required this.selected, required this.onSelected});
  final ImmersiveScene selected;
  final ValueChanged<ImmersiveScene> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 10,
    children: [
      for (final scene in ImmersiveScene.values)
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => onSelected(scene),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: selected == scene ? Colors.white.withValues(alpha: 0.17) : Colors.white.withValues(alpha: 0.055),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected == scene ? scene.glow.withValues(alpha: 0.8) : Colors.white.withValues(alpha: 0.12)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(scene.icon, color: scene.glow, size: 18),
              const SizedBox(width: 8),
              Text(scene.title, style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: selected == scene ? FontWeight.w700 : FontWeight.w500)),
            ]),
          ),
        ),
    ],
  );
}

class _DurationChip extends StatelessWidget {
  const _DurationChip({required this.label, required this.selected, required this.enabled, required this.onTap});
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: enabled ? onTap : null,
    borderRadius: BorderRadius.circular(20),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      decoration: BoxDecoration(
        color: selected ? Colors.white.withValues(alpha: 0.20) : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: selected ? Colors.white70 : Colors.white24),
      ),
      child: Text(label, style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: selected ? FontWeight.bold : FontWeight.normal)),
    ),
  );
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size, height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)])),
    ),
  );
}

class _AtmospherePainter extends CustomPainter {
  const _AtmospherePainter({required this.phase, required this.glow, required this.scene});
  final double phase;
  final Color glow;
  final ImmersiveScene scene;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final points = scene == ImmersiveScene.cosmos ? 56 : 24;
    for (var i = 0; i < points; i++) {
      final x = ((i * 73.7) % 997) / 997 * size.width;
      final baseY = ((i * 137.3) % 991) / 991 * size.height;
      final drift = math.sin(phase * math.pi * 2 + i * 0.71) * (scene == ImmersiveScene.forest ? 9 : 16);
      final y = (baseY + drift + size.height) % size.height;
      final radius = scene == ImmersiveScene.cosmos ? 0.8 + (i % 3) * 0.45 : 1.4 + (i % 3) * 0.7;
      paint.color = glow.withValues(alpha: 0.12 + (0.12 * (0.5 + 0.5 * math.sin(phase * math.pi * 2 + i))));
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
    if (scene == ImmersiveScene.forest) {
      for (var i = 0; i < 7; i++) {
        final x = size.width * (0.08 + i * 0.15) + math.sin(phase * math.pi * 2 + i) * 12;
        final y = size.height * (0.36 + (i % 3) * 0.12);
        paint.color = glow.withValues(alpha: 0.035);
        canvas.drawCircle(Offset(x, y), 30 + (i % 3) * 14, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AtmospherePainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.glow != glow || oldDelegate.scene != scene;
}
