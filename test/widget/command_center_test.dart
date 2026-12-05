import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsr_radiant/constants/app_theme.dart';
import 'package:itsr_radiant/screens/dashboard_screen.dart';
import 'package:itsr_radiant/widgets/app_shell.dart';
import 'package:itsr_radiant/widgets/employee_shell.dart';
import 'package:itsr_radiant/widgets/employee_ui.dart';

import '../support/fakes.dart';

void main() {
  group('Command Center (staff UI)', () {
    testWidgets('staff shell uses the dark console theme and the brand', (
      t,
    ) async {
      await pumpApp(
        t,
        const AppShell(location: '/dashboard', child: Text('body')),
        auth: FakeAuthRepository(profile: user('adm', 'administrator')),
        size: const Size(1440, 900),
      );
      final ctx = t.element(find.text('body'));
      expect(ctx.pal.isCommand, isTrue);
      expect(Theme.of(ctx).brightness, Brightness.dark);
      expect(find.text('POWERED BY'), findsOneWidget);
      expect(find.textContaining('ASSYAREF', findRichText: true), findsWidgets);
      expect(find.text('CLEARANCE: ADMINISTRATOR'), findsOneWidget);
      expect(find.text('COMMAND CENTER'), findsOneWidget);
    });

    testWidgets('staff shell and dashboard fit a 320px phone', (t) async {
      await pumpApp(
        t,
        const AppShell(location: '/dashboard', child: DashboardScreen()),
        auth: FakeAuthRepository(profile: user('it1', 'it_support')),
        size: const Size(320, 640),
      );
      expect(t.takeException(), isNull);
      expect(find.text('COMMAND OVERVIEW'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('live clock ticks without blocking settle', (t) async {
      await pumpApp(
        t,
        const AppShell(location: '/dashboard', child: Text('body')),
        auth: FakeAuthRepository(profile: user('adm', 'administrator')),
        size: const Size(1440, 900),
      );
      final before = find.textContaining(' WIB').evaluate().length;
      await t.pump(const Duration(seconds: 2));
      expect(find.textContaining(' WIB').evaluate().length, before);
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  });

  group('employee UI is untouched', () {
    testWidgets('employee shell keeps the light palette', (t) async {
      await pumpApp(
        t,
        const EmployeeShell(location: '/dashboard', child: Text('body')),
        auth: FakeAuthRepository(profile: user('emp1', 'employee')),
        size: const Size(390, 844),
      );
      final ctx = t.element(find.text('body'));
      expect(ctx.pal.isCommand, isFalse);
      expect(ctx.ec.dark, isFalse);
    });

    test('light palettes equal the original design colors', () {
      const p = Palette.light;
      expect(p.ink, AppTheme.ink);
      expect(p.muted, AppTheme.muted);
      expect(p.border, AppTheme.border);
      expect(p.surface, AppTheme.surface);
      expect(p.card, AppTheme.card);
      const c = Color(0xFF1976D2);
      expect(p.tone(c), c, reason: 'no tinting on the light UI');

      const e = EPal.light;
      expect(e.blue, EColors.blue);
      expect(e.blueSoft, EColors.blueSoft);
      expect(e.page, EColors.page);
      expect(e.ink, EColors.ink);
      expect(e.text, EColors.text);
      expect(e.muted, EColors.muted);
      expect(e.line, EColors.line);
      expect(e.card, Colors.white);
      for (final s in ['open', 'in_progress', 'resolved', 'closed']) {
        expect(e.status(s), EColors.status(s));
      }
      for (final pr in ['low', 'medium', 'high', 'critical']) {
        expect(e.priority(pr), EColors.priority(pr));
      }
      const tint = Color(0xFFFEF2F2);
      expect(e.soft(tint, CC.red), tint);
      expect(e.pick(tint, CC.red), tint);
    });
  });
}
