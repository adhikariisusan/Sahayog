import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/data/datasources/job_remote_data_source.dart';
import 'package:sahayog_mobile/main.dart';
import 'package:sahayog_mobile/presentation/home/job_providers.dart';

void main() {
  testWidgets('shows jobs returned by the API', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      expect(request.url.path, '/jobs');
      return http.Response(
        '[{"id": 1, "title": "Fix leaking sink", "description": "Kitchen tap", "status": "PUBLISHED"}]',
        200,
      );
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          jobRemoteDataSourceProvider.overrideWithValue(
            JobRemoteDataSource(client: mockClient),
          ),
        ],
        child: const SahayogApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Fix leaking sink'), findsOneWidget);
    expect(find.text('PUBLISHED'), findsOneWidget);
  });

  testWidgets('shows an error message when the API call fails', (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      return http.Response('Internal Server Error', 500);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          jobRemoteDataSourceProvider.overrideWithValue(
            JobRemoteDataSource(client: mockClient),
          ),
        ],
        child: const SahayogApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Failed to load jobs'), findsOneWidget);
  });
}
