import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsr_radiant/providers/attachment_provider.dart';
import 'package:itsr_radiant/providers/auth_provider.dart';
import 'package:itsr_radiant/router/app_router.dart';
import 'package:itsr_radiant/utils/browser_files.dart';

import 'dart:typed_data';

import '../support/fakes.dart';

/// The shell mounted through the REAL router (ShellRoute), as in main.dart.
/// Regression for the Phase 16 browser finding: the desktop sidebar (navigation
/// + Sign out) was absent from the accessibility tree.
Future<ProviderContainer> pumpRouted(
  WidgetTester t,
  Size size,
  String role, {
  FakeTicketRepository? tickets,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final container = ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(
        FakeAuthRepository(profile: user('u1', role)),
      ),
      ticketRepositoryProvider.overrideWithValue(
        tickets ?? FakeTicketRepository(),
      ),
      adminRepositoryProvider.overrideWithValue(FakeAdminRepository()),
      attachmentRepositoryProvider.overrideWithValue(
        FakeAttachmentRepository(),
      ),
    ],
  );
  addTearDown(container.dispose);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: Consumer(
        builder: (_, ref, _) =>
            MaterialApp.router(routerConfig: ref.watch(goRouterProvider)),
      ),
    ),
  );
  await t.pumpAndSettle();
  return container;
}

void main() {
  testWidgets(
    'desktop (routed): navigation and Sign out are in the semantics tree',
    (t) async {
      final handle = t.ensureSemantics();
      await pumpRouted(t, const Size(1440, 900), 'administrator');
      expect(find.text('Sign out'), findsOneWidget); // painted
      for (final s in [
        'My Tickets',
        'Support Queue',
        'Users',
        'Settings',
        'Sign out',
      ]) {
        expect(
          find.bySemanticsLabel(RegExp(RegExp.escape(s))),
          findsWidgets,
          reason: '"$s" must be reachable by assistive tech',
        );
      }
      handle.dispose();
    },
  );

  testWidgets('phone employee shell exposes its bottom navigation', (t) async {
    final handle = t.ensureSemantics();
    await pumpRouted(t, const Size(390, 844), 'employee');
    for (final label in [
      'Beranda',
      'Tiket',
      'Buat Tiket',
      'Notifikasi',
      'Profil',
    ]) {
      expect(
        find.bySemanticsLabel(RegExp('^${RegExp.escape(label)}\$')),
        findsWidgets,
        reason: '$label must be reachable from the employee navigation',
      );
    }
    handle.dispose();
  });

  testWidgets(
    'shows an upload toast after creating a ticket with attachments',
    (t) async {
      debugPickedFiles = [
        PickedFile(
          name: 'laporan.pdf',
          mimeType: 'application/pdf',
          bytes: Uint8List.fromList(List<int>.generate(1024, (i) => i % 256)),
        ),
      ];
      addTearDown(() => debugPickedFiles = null);

      final container = await pumpRouted(
        t,
        const Size(390, 844),
        'employee',
        tickets: FakeTicketRepository(tickets: [ticket('new-id')]),
      );
      container.read(goRouterProvider).go('/tickets/new');
      await t.pumpAndSettle();

      await t.enterText(find.byKey(const Key('subject_field')), 'VPN is down');
      await t.enterText(
        find.byKey(const Key('description_field')),
        'Cannot connect since 8am',
      );
      await t.tap(find.byKey(const Key('category_field')));
      await t.pumpAndSettle();
      await t.tap(find.text('Network').last);
      await t.pumpAndSettle();

      await t.ensureVisible(
        find.byKey(const Key('continue_ticket_details_button')),
      );
      await t.tap(find.byKey(const Key('continue_ticket_details_button')));
      await t.pumpAndSettle();

      await t.tap(find.text('Ketuk untuk upload foto atau file'));
      await t.pumpAndSettle();

      await t.ensureVisible(
        find.byKey(const Key('continue_ticket_details_button')),
      );
      await t.tap(find.byKey(const Key('continue_ticket_details_button')));
      await t.pumpAndSettle();

      await t.ensureVisible(find.byKey(const Key('submit_ticket_button')));
      await t.tap(find.byKey(const Key('submit_ticket_button')));
      await t.pumpAndSettle();

      expect(
        find.textContaining('1 lampiran berhasil diunggah'),
        findsOneWidget,
      );
      expect(find.text('Tiket Berhasil Dikirim!'), findsOneWidget);
    },
  );
}
