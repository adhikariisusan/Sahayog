import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/data/datasources/job_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/job_repository_impl.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/home/job_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/create_job_screen.dart';

import 'fakes.dart';

Future<void> _pumpFromOpenButton(WidgetTester tester, http.Client jobsClient) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        jobRepositoryProvider.overrideWithValue(
          JobRepositoryImpl(JobRemoteDataSource(client: jobsClient, tokenStorage: InMemoryTokenStorage())),
        ),
        categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CreateJobScreen())),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _selectFakeCategory(WidgetTester tester) async {
  await tester.tap(find.byType(DropdownButtonFormField<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Cooking').last);  await tester.pumpAndSettle();
}

void main() {
  testWidgets('creates a job and pops back on success', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/jobs');
      return http.Response(
        '{"id": 1, "title": "Fix leaking sink", "description": "Kitchen tap", "category_id": 1, "offered_amount": "1000.00", "status": "DRAFT"}',        201,
      );
    });

    await _pumpFromOpenButton(tester, mockClient);

    await tester.enterText(find.widgetWithText(TextFormField, 'Title'), 'Fix leaking sink');
    await tester.enterText(find.widgetWithText(TextFormField, 'Description'), 'Kitchen tap');
    await _selectFakeCategory(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Offered amount'), '1000.00');    await tester.tap(find.widgetWithText(FilledButton, 'Create job'));
    await tester.pumpAndSettle();

    expect(find.text('open'), findsOneWidget);
    expect(find.byType(CreateJobScreen), findsNothing);
  });

  testWidgets('shows the backend error and stays on screen when creation fails', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      return http.Response('{"detail": "Only clients can do this"}', 403);
    });

    await _pumpFromOpenButton(tester, mockClient);

    await tester.enterText(find.widgetWithText(TextFormField, 'Title'), 'Fix leaking sink');
    await tester.enterText(find.widgetWithText(TextFormField, 'Description'), 'Kitchen tap');
    await _selectFakeCategory(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Offered amount'), '1000.00');    await tester.tap(find.widgetWithText(FilledButton, 'Create job'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Only clients can do this'), findsOneWidget);
    expect(find.byType(CreateJobScreen), findsOneWidget);
  });

  testWidgets('empty fields fail validation without calling the API', (WidgetTester tester) async {
    var wasCalled = false;
    final mockClient = MockClient((request) async {
      wasCalled = true;
      return http.Response('{}', 201);
    });

    await _pumpFromOpenButton(tester, mockClient);

    await tester.tap(find.widgetWithText(FilledButton, 'Create job'));
    await tester.pumpAndSettle();

    expect(wasCalled, isFalse);
    expect(find.text('Title is required'), findsOneWidget);
    expect(find.text('Description is required'), findsOneWidget);
    expect(find.text('Category is required'), findsOneWidget);
    expect(find.text('Enter a valid amount greater than 0'), findsOneWidget);
  });
}
