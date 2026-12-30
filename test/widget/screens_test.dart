import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsr_radiant/models/comment_model.dart';
import 'package:itsr_radiant/screens/create_ticket_screen.dart';
import 'package:itsr_radiant/screens/dashboard_screen.dart';
import 'package:itsr_radiant/screens/employee/ticket_submitted_screen.dart';
import 'package:itsr_radiant/screens/login_screen.dart';
import 'package:itsr_radiant/screens/my_tickets_screen.dart';
import 'package:itsr_radiant/screens/ticket_detail_screen.dart';
import 'package:itsr_radiant/utils/browser_files.dart';
import 'package:itsr_radiant/utils/error_messages.dart';
import 'package:itsr_radiant/utils/open_link.dart';
import 'package:itsr_radiant/widgets/app_shell.dart';

import '../support/fakes.dart';

import 'dart:convert';
import 'dart:typed_data';

const phone = Size(390, 844);
const desktop = Size(1440, 900);

void main() {
  group('Login', () {
    testWidgets('validates empty form without calling the server', (t) async {
      final auth = FakeAuthRepository();
      await pumpApp(t, const LoginScreen(), auth: auth, size: phone);
      await t.tap(find.byKey(const Key('company_login_entry')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('login_button')));
      await t.pump();
      expect(find.text('Please enter your employee number'), findsOneWidget);
      expect(find.text('Please enter your password'), findsOneWidget);
      expect(auth.calls, isEmpty);
    });

    testWidgets('invalid credentials show a generic, safe message', (t) async {
      final auth = FakeAuthRepository(signInError: const InvalidCredentials());
      await pumpApp(t, const LoginScreen(), auth: auth, size: phone);
      await t.tap(find.byKey(const Key('company_login_entry')));
      await t.pumpAndSettle();
      await t.enterText(
        find.byKey(const Key('employee_number_field')),
        'emp001',
      );
      await t.enterText(find.byKey(const Key('password_field')), 'wrongpass');
      await t.tap(find.byKey(const Key('login_button')));
      await t.pumpAndSettle();
      expect(auth.calls, [
        'signIn:EMP001',
      ], reason: 'employee number normalised to upper case');
      expect(find.byKey(const Key('login_error')), findsOneWidget);
      expect(find.textContaining('Authentication failed'), findsOneWidget);
    });

    testWidgets('5-digit NIK with 5-character password is accepted', (t) async {
      final auth = FakeAuthRepository();
      await pumpApp(t, const LoginScreen(), auth: auth, size: phone);
      await t.tap(find.byKey(const Key('company_login_entry')));
      await t.pumpAndSettle();
      await t.enterText(
        find.byKey(const Key('employee_number_field')),
        '12345',
      );
      await t.enterText(find.byKey(const Key('password_field')), '54321');
      await t.tap(find.byKey(const Key('login_button')));
      await t.pumpAndSettle();
      expect(auth.calls, ['signIn:12345']);
      expect(find.text('Password must be at least 5 characters'), findsNothing);
    });

    testWidgets('rate limiting message is shown', (t) async {
      final auth = FakeAuthRepository(signInError: const RateLimited());
      await pumpApp(t, const LoginScreen(), auth: auth, size: desktop);
      await t.tap(find.byKey(const Key('company_login_entry')));
      await t.pumpAndSettle();
      await t.enterText(
        find.byKey(const Key('employee_number_field')),
        'EMP001',
      );
      await t.enterText(find.byKey(const Key('password_field')), 'whatever1');
      await t.tap(find.byKey(const Key('login_button')));
      await t.pumpAndSettle();
      expect(find.textContaining('15 minutes'), findsOneWidget);
    });

    testWidgets('developer footer link opens WhatsApp chat', (t) async {
      debugOpenedLinks.clear();
      final auth = FakeAuthRepository();
      await pumpApp(t, const LoginScreen(), auth: auth, size: phone);
      await t.ensureVisible(find.byKey(const Key('dev_name_link')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('dev_name_link')));
      expect(debugOpenedLinks, [
        'https://api.whatsapp.com/send?phone=6282167472765&text=Haii%20..%F0%9F%91%8B',
      ]);
    });
  });

  group('Create ticket', () {
    testWidgets('requires subject, category and description', (t) async {
      final repo = FakeTicketRepository();
      await pumpApp(
        t,
        const CreateTicketScreen(),
        auth: FakeAuthRepository(profile: user('emp1', 'employee')),
        tickets: repo,
        size: phone,
      );
      await t.ensureVisible(
        find.byKey(const Key('continue_ticket_details_button')),
      );
      await t.tap(find.byKey(const Key('continue_ticket_details_button')));
      await t.pump();
      expect(find.text('Please enter a subject'), findsOneWidget);
      expect(find.text('Pilih kategori masalah'), findsOneWidget);
      expect(find.text('Please describe the problem'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    testWidgets('loads categories from the database and submits', (t) async {
      final repo = FakeTicketRepository();
      await pumpApp(
        t,
        const CreateTicketScreen(),
        auth: FakeAuthRepository(profile: user('emp1', 'employee')),
        tickets: repo,
        size: desktop,
      );
      await t.enterText(find.byKey(const Key('subject_field')), 'VPN is down');
      await t.enterText(
        find.byKey(const Key('description_field')),
        'Cannot connect since 8am',
      );
      await t.tap(find.byKey(const Key('category_field')));
      await t.pumpAndSettle();
      await t.tap(find.text('Network').last);
      await t.pumpAndSettle();
      // Step 1 (Detail) -> 2 (Lampiran) -> 3 (Kirim).
      await t.tap(find.byKey(const Key('continue_ticket_details_button')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('continue_ticket_details_button')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('submit_ticket_button')));
      await t.pumpAndSettle();
      expect(repo.calls.first, 'create:emp1:VPN is down:Network:medium');
    });

    testWidgets('review step lists every attachment before submit', (t) async {
      debugPickedFiles = [
        PickedFile(
          name: 'screenshot.png',
          mimeType: 'image/png',
          bytes: Uint8List.fromList(
            base64.decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk'
              '+A8AAQUBAScY42YAAAAASUVORK5CYII=',
            ),
          ),
        ),
        PickedFile(
          name: 'laporan.pdf',
          mimeType: 'application/pdf',
          bytes: Uint8List.fromList(List<int>.generate(2048, (i) => i % 256)),
        ),
      ];
      addTearDown(() => debugPickedFiles = null);

      final repo = FakeTicketRepository();
      await pumpApp(
        t,
        const CreateTicketScreen(),
        auth: FakeAuthRepository(profile: user('emp1', 'employee')),
        tickets: repo,
        size: phone,
      );

      await t.enterText(find.byKey(const Key('subject_field')), 'VPN is down');
      await t.enterText(
        find.byKey(const Key('description_field')),
        'Cannot connect since 8am',
      );
      await t.tap(find.byKey(const Key('category_field')));
      await t.pumpAndSettle();
      await t.tap(find.text('Network').last);
      await t.pumpAndSettle();

      // Step 1 (Detail) -> 2 (Lampiran, pick files) -> 3 (Kirim).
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

      expect(find.text('screenshot.png'), findsOneWidget);
      expect(find.text('laporan.pdf'), findsOneWidget);
      expect(find.textContaining('2 file'), findsOneWidget);
      expect(find.text('2 file · 2 KB'), findsOneWidget);
      expect(find.textContaining('diunggah bersama tiket'), findsOneWidget);
    });

    testWidgets('review step shows the empty attachment state', (t) async {
      debugPickedFiles = null;
      addTearDown(() => debugPickedFiles = null);

      final repo = FakeTicketRepository();
      await pumpApp(
        t,
        const CreateTicketScreen(),
        auth: FakeAuthRepository(profile: user('emp1', 'employee')),
        tickets: repo,
        size: phone,
      );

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
      await t.ensureVisible(
        find.byKey(const Key('continue_ticket_details_button')),
      );
      await t.tap(find.byKey(const Key('continue_ticket_details_button')));
      await t.pumpAndSettle();

      expect(find.text('Tidak ada lampiran.'), findsOneWidget);
    });

    testWidgets('submitted page shows the upload notice', (t) async {
      await pumpApp(
        t,
        const TicketSubmittedScreen(
          ticketId: '1',
          uploadNotice: '1 lampiran berhasil diunggah.',
        ),
        auth: FakeAuthRepository(profile: user('emp1', 'employee')),
        tickets: FakeTicketRepository(tickets: [ticket('1')]),
        size: phone,
      );
      await t.pumpAndSettle();
      expect(
        find.textContaining('1 lampiran berhasil diunggah'),
        findsOneWidget,
      );
    });
  });

  group('Ticket detail', () {
    testWidgets(
      'ticket content is exposed to screen readers (semantics), not as empty fields',
      (t) async {
        final handle = t.ensureSemantics();
        final repo = FakeTicketRepository(
          tickets: [
            ticket(
              '1',
              status: 'resolved',
              assignedToId: 'it1',
              resolution: 'Replaced toner',
            ),
          ],
        );
        repo.comments = [
          CommentModel(
            id: 'c',
            ticketId: '1',
            authorId: 'emp1',
            content: 'It jams on page two',
            isInternal: false,
            createdAt: DateTime.utc(2026, 11, 2),
            authorName: 'Emp Name',
          ),
        ];
        await pumpApp(
          t,
          const TicketDetailScreen(ticketId: '1'),
          auth: FakeAuthRepository(profile: user('emp1', 'employee')),
          tickets: repo,
          size: desktop,
        );
        bool expectReadable(String s) {
          // Flutter merges adjacent text into one semantics node: match as substring.
          expect(
            find.bySemanticsLabel(RegExp(RegExp.escape(s))),
            findsWidgets,
            reason: '"$s" must be readable by assistive tech',
          );
          return true;
        }

        for (final s in [
          'ITSR-00001',
          'Printer broken',
          'It does not print anything',
          'Replaced toner',
        ]) {
          expectReadable(s);
        }
        // The comment lives on the Komentar tab; switch to it before asserting.
        await t.tap(find.text('Komentar'));
        await t.pumpAndSettle();
        expectReadable('It jams on page two');
        handle.dispose();
      },
    );

    testWidgets(
      'employee: no IT actions, no internal-note option, can reopen resolved',
      (t) async {
        final repo = FakeTicketRepository(
          tickets: [
            ticket(
              '1',
              status: 'resolved',
              assignedToId: 'it1',
              resolution: 'Replaced toner',
            ),
          ],
        );
        await pumpApp(
          t,
          const TicketDetailScreen(ticketId: '1'),
          auth: FakeAuthRepository(profile: user('emp1', 'employee')),
          tickets: repo,
          size: phone,
        );
        expect(find.text('Aksi IT Support'), findsNothing);
        expect(find.text('Catatan internal'), findsNothing);
        expect(find.text('Replaced toner'), findsOneWidget);
        expect(find.text('Ya, tutup tiket'), findsOneWidget);
        await t.ensureVisible(find.text('Buka Ulang'));
        await t.tap(find.text('Buka Ulang'));
        await t.pumpAndSettle();
        await t.enterText(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextFormField),
          ),
          'Still not printing',
        );
        await t.tap(find.widgetWithText(FilledButton, 'Buka Ulang'));
        await t.pumpAndSettle();
        expect(repo.calls, contains('reporter:1:reopen:Still not printing'));
      },
    );

    testWidgets('IT support: accept, then resolve requires a resolution', (
      t,
    ) async {
      final repo = FakeTicketRepository(tickets: [ticket('1')]);
      repo.comments = [
        CommentModel(
          id: 'c',
          ticketId: '1',
          authorId: 'it1',
          content: 'Checked cables',
          isInternal: true,
          createdAt: DateTime.utc(2026, 11, 2),
          authorName: 'Tech Name',
        ),
      ];
      await pumpApp(
        t,
        const TicketDetailScreen(ticketId: '1'),
        auth: FakeAuthRepository(profile: user('it1', 'it_support')),
        tickets: repo,
        size: desktop,
      );
      // Internal comment + composer live on the Komentar tab.
      await t.tap(find.text('Komentar'));
      await t.pumpAndSettle();
      expect(find.text('CATATAN INTERNAL'), findsOneWidget);
      expect(find.text('Catatan internal'), findsOneWidget);
      // Back to the Detail tab for the staff actions.
      await t.tap(find.text('Detail'));
      await t.pumpAndSettle();
      // the server moves the ticket on; the screen reloads after the action
      repo.tickets = [ticket('1', status: 'in_progress', assignedToId: 'it1')];
      await t.tap(find.byKey(const Key('accept_ticket_button')));
      await t.pumpAndSettle();
      expect(
        repo.calls,
        contains(
          'update:1:status=null:assignee=it1:unassign=false:resolution=null',
        ),
      );
      expect(find.byKey(const Key('accept_ticket_button')), findsNothing);
      await t.tap(find.byKey(const Key('status_resolved')));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Selesaikan'));
      await t.pumpAndSettle();
      expect(find.text('Please enter at least 5 characters'), findsOneWidget);
      await t.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        ),
        'Re-seated network cable',
      );
      await t.tap(find.widgetWithText(FilledButton, 'Selesaikan'));
      await t.pumpAndSettle();
      expect(
        repo.calls,
        contains(
          'update:1:status=resolved:assignee=null:unassign=false:resolution=Re-seated network cable',
        ),
      );
    });

    testWidgets('server errors are shown, not crashed on', (t) async {
      final repo = FakeTicketRepository(tickets: [ticket('1')])
        ..failWith = Exception('boom');
      await pumpApp(
        t,
        const TicketDetailScreen(ticketId: '1'),
        auth: FakeAuthRepository(profile: user('emp1', 'employee')),
        tickets: repo,
        size: phone,
      );
      expect(
        find.text('Something went wrong. Please try again.'),
        findsOneWidget,
      );
      expect(find.text('Try again'), findsOneWidget);
    });
  });

  group('Lists, dashboard and responsive shell', () {
    testWidgets('My Tickets shows empty state with call to action', (t) async {
      await pumpApp(
        t,
        const MyTicketsScreen(),
        auth: FakeAuthRepository(profile: user('emp1', 'employee')),
        size: phone,
      );
      expect(find.text('You have not submitted any tickets'), findsOneWidget);
      expect(find.text('Create a ticket'), findsOneWidget);
    });

    testWidgets('My Tickets lists only own tickets', (t) async {
      final repo = FakeTicketRepository(
        tickets: [
          ticket('1', subject: 'Mine'),
          ticket('2', subject: 'Not mine', reporterId: 'other'),
        ],
      );
      await pumpApp(
        t,
        const MyTicketsScreen(),
        auth: FakeAuthRepository(profile: user('emp1', 'employee')),
        tickets: repo,
        size: desktop,
      );
      expect(find.text('Mine'), findsOneWidget);
      expect(find.text('Not mine'), findsNothing);
    });

    testWidgets('employee dashboard shows stats and no staff sections', (
      t,
    ) async {
      final repo = FakeTicketRepository(
        tickets: [
          ticket('1'),
          ticket('2', status: 'resolved'),
        ],
      );
      await pumpApp(
        t,
        const DashboardScreen(),
        auth: FakeAuthRepository(
          profile: user('emp1', 'employee', name: 'Ani'),
        ),
        tickets: repo,
        size: phone,
      );
      expect(find.text('Hai, Ani'), findsOneWidget);
      expect(find.text('Tiket Saya'), findsOneWidget);
      expect(find.text('Menunggu'), findsWidgets);
      expect(find.text('Ringkasan Tiket'), findsOneWidget);
      expect(find.text('Tiket Terbaru'), findsOneWidget);
      expect(find.text('Support queue'), findsNothing);
    });

    testWidgets('employee dashboard fits a narrow phone', (t) async {
      await pumpApp(
        t,
        const DashboardScreen(),
        auth: FakeAuthRepository(
          profile: user('emp1', 'employee', name: 'Ani'),
        ),
        size: const Size(320, 640),
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('staff dashboard adds queue + assigned sections', (t) async {
      await pumpApp(
        t,
        const DashboardScreen(),
        auth: FakeAuthRepository(profile: user('it1', 'it_support')),
        size: desktop,
      );
      expect(find.text('Support queue'), findsOneWidget);
      expect(find.text('Assigned to me'), findsOneWidget);
      expect(find.text('Unassigned'), findsOneWidget);
    });

    testWidgets('desktop uses a fixed sidebar; phone uses a drawer', (t) async {
      final auth = FakeAuthRepository(profile: user('adm', 'administrator'));
      await pumpApp(
        t,
        const AppShell(location: '/dashboard', child: Text('body')),
        auth: auth,
        size: desktop,
      );
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Users'), findsOneWidget);

      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
      await pumpApp(
        t,
        const AppShell(location: '/dashboard', child: Text('body')),
        auth: auth,
        size: phone,
      );
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byTooltip('Open navigation menu'), findsOneWidget);
    });

    testWidgets('desktop sidebar groups items and collapses to an icon rail', (
      t,
    ) async {
      final handle = t.ensureSemantics();
      final auth = FakeAuthRepository(profile: user('adm', 'administrator'));
      await pumpApp(
        t,
        const AppShell(location: '/admin/users', child: Text('body')),
        auth: auth,
        size: desktop,
      );
      expect(find.text('MANAGEMENT'), findsWidgets);
      expect(find.text('SYSTEM'), findsOneWidget);

      await t.tap(find.byTooltip('Collapse sidebar'));
      await t.pumpAndSettle();
      expect(find.text('Sign out'), findsNothing);
      expect(find.text('Categories'), findsNothing);
      for (final s in ['Categories', 'Sign out']) {
        expect(
          find.bySemanticsLabel(RegExp(RegExp.escape(s))),
          findsWidgets,
          reason: 'collapsed: "$s" must stay reachable by assistive tech',
        );
      }

      await t.tap(find.byTooltip('Expand sidebar'));
      await t.pumpAndSettle();
      expect(find.text('Sign out'), findsOneWidget);
      handle.dispose();
    });

    testWidgets(
      'navigation and sign-out are exposed to screen readers (desktop and phone)',
      (t) async {
        final handle = t.ensureSemantics();
        final auth = FakeAuthRepository(profile: user('adm', 'administrator'));
        await pumpApp(
          t,
          const AppShell(location: '/dashboard', child: Text('body')),
          auth: auth,
          size: desktop,
        );
        for (final s in [
          'Dashboard',
          'My Tickets',
          'Support Queue',
          'Users',
          'Sign out',
        ]) {
          expect(
            find.bySemanticsLabel(RegExp(RegExp.escape(s))),
            findsWidgets,
            reason: 'desktop: "$s" must be reachable by assistive tech',
          );
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 1));
        await pumpApp(
          t,
          const AppShell(location: '/dashboard', child: Text('body')),
          auth: auth,
          size: phone,
        );
        expect(
          find.bySemanticsLabel(RegExp('Open navigation menu')),
          findsOneWidget,
        );
        handle.dispose();
      },
    );

    for (final entry in {
      'ticket detail': const TicketDetailScreen(ticketId: '1'),
      'dashboard': const DashboardScreen(),
      'create ticket': const CreateTicketScreen(),
      'my tickets': const MyTicketsScreen(),
    }.entries) {
      testWidgets('no overflow on a 320px-wide phone: ${entry.key}', (t) async {
        final repo = FakeTicketRepository(
          tickets: [ticket('1', assignedToId: 'it1')],
        );
        await pumpApp(
          t,
          entry.value,
          auth: FakeAuthRepository(profile: user('it1', 'it_support')),
          tickets: repo,
          size: const Size(320, 640),
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 1));
      });
    }
  });
}
