import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsr_radiant/data/ticket_repository.dart';
import 'package:itsr_radiant/screens/it_support_queue_screen.dart';

import '../support/fakes.dart';

void main() {
  test('TicketFilter reporter participates in equality and copyWith', () {
    const a = TicketFilter(reporter: 'emp1');
    const b = TicketFilter(reporter: 'emp2');
    expect(a, isNot(b));
    expect(a.copyWith(reporter: () => null), const TicketFilter());
    expect(const TicketFilter().copyWith(reporter: () => 'emp1'), a);
  });

  testWidgets('queue filters tickets by reporter (ticketing by)', (t) async {
    final tickets = FakeTicketRepository()
      ..tickets = [
        ticket('1', subject: 'From Ani', reporterId: 'ani'),
        ticket('2', subject: 'From Budi', reporterId: 'budi'),
      ];
    final admin = FakeAdminRepository()
      ..users = [
        user('ani', 'employee', name: 'Ani'),
        user('budi', 'employee', name: 'Budi'),
      ];
    await pumpApp(
      t,
      const ITSupportQueueScreen(),
      auth: FakeAuthRepository(profile: user('it1', 'it_support')),
      tickets: tickets,
      admin: admin,
      size: const Size(1440, 900),
    );

    expect(find.text('Ticketing by'), findsOneWidget);
    expect(find.text('From Ani'), findsOneWidget);
    expect(find.text('From Budi'), findsOneWidget);

    await t.tap(find.text('Ticketing by'));
    await t.pumpAndSettle();
    await t.tap(find.text('Budi').last);
    await t.pumpAndSettle();

    expect(find.text('From Budi'), findsOneWidget);
    expect(find.text('From Ani'), findsNothing);
    expect(tickets.fetches.last.filter.reporter, 'budi');
  });
}
