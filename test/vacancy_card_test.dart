import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/data/db/app_database.dart';
import 'package:jobseeker_alert/features/home/vacancy_card.dart';

StoredJob vacancy({
  bool saved = false,
  bool match = true,
  DateTime? deadline,
  String categories = '["internship","remote-work-opportunity"]',
  String terms = '["flutter"]',
  bool posted = true,
}) => StoredJob(
  id: 1,
  url: 'https://jobseeker.lk/flutter/',
  title: 'Flutter Developer Intern',
  excerpt: 'Build useful mobile applications.',
  categories: categories,
  firstSeenAt: DateTime.now().toUtc(),
  postedAt: posted
      ? DateTime.now().toUtc().subtract(const Duration(hours: 2))
      : null,
  deadline: deadline,
  matchedTerms: terms,
  score: 4,
  isMatch: match,
  isRead: false,
  isSaved: saved,
  isDismissed: false,
  notified: false,
);

void main() {
  Future<void> mount(
    WidgetTester tester,
    StoredJob job, {
    Brightness brightness = Brightness.light,
    double scale = 1,
    VoidCallback? onOpen,
    VoidCallback? onSave,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(useMaterial3: true, brightness: brightness),
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: SingleChildScrollView(
            child: VacancyCard(
              job: job,
              onOpen: onOpen ?? () {},
              onToggleSaved: onSave ?? () {},
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets(
    'card renders real metadata and independent save and open actions',
    (tester) async {
      var opens = 0, saves = 0;
      await mount(
        tester,
        vacancy(deadline: DateTime.utc(2099, 12, 20)),
        onOpen: () {
          opens++;
        },
        onSave: () {
          saves++;
        },
      );
      expect(find.text('Flutter Developer Intern'), findsOneWidget);
      expect(find.text('Source: jobseeker.lk'), findsOneWidget);
      expect(find.text('Internship'), findsOneWidget);
      expect(find.text('Remote'), findsOneWidget);
      expect(find.text('flutter'), findsOneWidget);
      expect(find.text('Closing date: Dec 20, 2099'), findsOneWidget);
      expect(find.text('Matches your preferences'), findsOneWidget);
      expect(find.text('Posted 2h ago'), findsOneWidget);
      await tester.tap(find.byTooltip('Save vacancy'));
      expect(saves, 1);
      expect(opens, 0);
      await tester.ensureVisible(find.text('View vacancy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View vacancy'));
      expect(opens, 1);
      await tester.tap(find.text('Flutter Developer Intern'));
      expect(opens, 2);
    },
  );

  testWidgets(
    'saved unmatched card does not fabricate match, company or posting date',
    (tester) async {
      await mount(tester, vacancy(saved: true, match: false, posted: false));
      expect(find.byTooltip('Unsave'), findsOneWidget);
      expect(find.text('Outside your current preferences'), findsOneWidget);
      expect(find.text('Matches your preferences'), findsNothing);
      expect(find.text('Closing date: Not provided'), findsOneWidget);
      expect(find.textContaining('First seen'), findsOneWidget);
      expect(find.textContaining('Posted'), findsNothing);
      expect(find.text('Example Technologies'), findsNothing);
    },
  );

  testWidgets('expired deadline and malformed optional tags render safely', (
    tester,
  ) async {
    await mount(
      tester,
      vacancy(deadline: DateTime.utc(2000), categories: 'broken', terms: '{}'),
    );
    expect(find.text('Closed: Jan 1, 2000'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      '${brightness.name} card supports small screens and 200 percent text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await mount(
          tester,
          vacancy(deadline: DateTime.utc(2099, 12, 20)),
          brightness: brightness,
          scale: 2,
        );
        await tester.ensureVisible(find.text('View vacancy'));
        await tester.pumpAndSettle();
        expect(find.text('View vacancy').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
