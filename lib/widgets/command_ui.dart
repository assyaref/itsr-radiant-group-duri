import 'dart:async';

import 'package:flutter/material.dart';

import '../constants/app_constants.dart';
import '../constants/command_theme.dart';

const _months = [
  'JAN',
  'FEB',
  'MAR',
  'APR',
  'MEI',
  'JUN',
  'JUL',
  'AGU',
  'SEP',
  'OKT',
  'NOV',
  'DES',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// `05 DES 2026 · 14:32:07 WIB`, the console clock format.
String commandClock(DateTime t) =>
    '${_two(t.day)} ${_months[t.month - 1]} ${t.year} · '
    '${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)} WIB';

/// Rebuilds [builder] once a second with the current time. Uses a plain
/// [Timer] (no repeating animation) so widget tests can still settle.
class Ticker1s extends StatefulWidget {
  const Ticker1s({super.key, required this.builder});
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<Ticker1s> createState() => _Ticker1sState();
}

class _Ticker1sState extends State<Ticker1s> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _now);
}

/// A bordered console chip, e.g. `SESSION SECURE`.
class ConsoleChip extends StatelessWidget {
  const ConsoleChip({
    super.key,
    required this.label,
    this.color = CC.text,
    this.border = CC.lineStrong,
    this.leading,
  });
  final String label;
  final Color color;
  final Color border;
  final Widget? leading;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
    decoration: BoxDecoration(border: Border.all(color: border)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 8)],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CC.monoStyle(size: 10.5, color: color),
          ),
        ),
      ],
    ),
  );
}

/// `● LIVE FEED` with a dot that blinks with the clock tick.
class LiveFeedChip extends StatelessWidget {
  const LiveFeedChip({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Ticker1s(
      builder: (context, now) => ConsoleChip(
        label: 'LIVE FEED',
        color: CC.greenSoft,
        border: CC.greenLine,
        leading: AnimatedOpacity(
          duration: const Duration(milliseconds: 400),
          opacity: now.second.isEven ? 1 : 0.3,
          child: Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: CC.green,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Running WIB clock chip. Hidden from screen readers (it changes every
/// second).
class ClockChip extends StatelessWidget {
  const ClockChip({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Ticker1s(
      builder: (context, now) =>
          ConsoleChip(label: commandClock(now), color: CC.ink),
    ),
  );
}

/// The thin top strip shown on every staff page.
class ClassificationBar extends StatelessWidget {
  const ClassificationBar({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final style = CC.monoStyle(size: 10.5, color: CC.greenSoft, spacing: 1.5);
    final left = Text(
      compact
          ? 'RESTRICTED // ITSR DURI'
          : 'RESTRICTED // INTERNAL USE ONLY // '
                '${AppConstants.appName.toUpperCase()}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    final brand = Text.rich(
      TextSpan(
        children: [
          if (!compact)
            const TextSpan(text: 'AUDIT LOG: AKTIF · ENKRIPSI: TLS · '),
          const TextSpan(text: 'SYSTEM BY '),
          TextSpan(
            text: CC.brand,
            style: style.copyWith(color: CC.ink, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: CC.greenBg,
        border: Border(bottom: BorderSide(color: CC.greenLine)),
      ),
      child: Row(
        children: [
          Expanded(child: left),
          const SizedBox(width: 12),
          Flexible(child: brand),
        ],
      ),
    );
  }
}

/// Dark panel with HUD corner brackets in [accent].
class HudPanel extends StatelessWidget {
  const HudPanel({
    super.key,
    required this.child,
    this.accent = CC.green,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color = CC.panel,
    this.borderColor = CC.line,
  });
  final Widget child;
  final Color accent;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    Widget corner({required bool top, required bool left}) => Positioned(
      top: top ? -1 : null,
      bottom: top ? null : -1,
      left: left ? -1 : null,
      right: left ? null : -1,
      child: IgnorePointer(
        child: Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            border: Border(
              top: top ? BorderSide(color: accent, width: 2) : BorderSide.none,
              bottom: top
                  ? BorderSide.none
                  : BorderSide(color: accent, width: 2),
              left: left
                  ? BorderSide(color: accent, width: 2)
                  : BorderSide.none,
              right: left
                  ? BorderSide.none
                  : BorderSide(color: accent, width: 2),
            ),
          ),
        ),
      ),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          decoration: BoxDecoration(
            color: color,
            border: Border.all(color: borderColor),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              hoverColor: CC.hover,
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
        corner(top: true, left: true),
        corner(top: false, left: false),
      ],
    );
  }
}

/// Section heading: `// ` prefix + [text] in the console face. [text] stays
/// its own Text so tests and assistive tech find the plain label.
class CommandSectionTitle extends StatelessWidget {
  const CommandSectionTitle(
    this.text, {
    super.key,
    this.trailing,
    this.color = CC.ink,
  });
  final String text;
  final Widget? trailing;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        ExcludeSemantics(
          child: Text(
            '// ',
            style: CC.monoStyle(size: 13, color: CC.green, spacing: 0),
          ),
        ),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              text,
              style: CC.monoStyle(
                size: 13,
                weight: FontWeight.w700,
                color: color,
                spacing: 1.6,
              ),
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// `© 2026 … · ENGINEERED BY ASSYAREF.DEV` page footer.
class BrandFooter extends StatelessWidget {
  const BrandFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final style = CC.monoStyle(size: 10.5, color: CC.muted, spacing: 1.4);
    return Container(
      padding: const EdgeInsets.only(top: 16),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: CC.line)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 16,
        runSpacing: 8,
        children: [
          Text(
            '© ${DateTime.now().year} '
            '${AppConstants.appName.toUpperCase()} · COMMAND CENTER',
            style: style,
          ),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'ENGINEERED BY '),
                TextSpan(
                  text: CC.brand,
                  style: style.copyWith(
                    color: CC.greenSoft,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            style: style,
          ),
        ],
      ),
    );
  }
}
