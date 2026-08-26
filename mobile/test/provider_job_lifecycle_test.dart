import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sahayog_mobile/data/datasources/job_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/repositories/contact_repository.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/contact_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_lifecycle_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/provider/provider_home_screen.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';

import 'fakes.dart';

const _acceptedJob = Job(
  id: '1',
  title: 'Fix leaking sink',
  description: 'Kitchen tap',
  categoryId: '1',
  offeredAmount: '1000.00',
  status: 'ACCEPTED',
);

const _acceptedBid = Bid(id: '1', jobId: '1', providerId: '2', amount: '1000.00', status: 'ACCEPTED');

void main() {
  testWidgets(
    'provider can Start Work then Mark Work Complete, and the client contact unlocks only after completion',
    (WidgetTester tester) async {
      final lifecycle = FakeJobLifecycleRepository(job: _acceptedJob);
      final jobsClient = MockClient((request) async {
        return http.Response(
          jsonEncode([
            {
              'id': int.parse(lifecycle.job.id),
              'title': lifecycle.job.title,
              'description': lifecycle.job.description,
              'category_id': int.parse(lifecycle.job.categoryId),
              'offered_amount': lifecycle.job.offeredAmount,
              'status': lifecycle.job.status,
            },
          ]),
          200,
        );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bidRepositoryProvider.overrideWithValue(FakeBidRepository(myBids: const [_acceptedBid])),
            jobRemoteDataSourceProvider.overrideWithValue(
              JobRemoteDataSource(client: jobsClient, tokenStorage: InMemoryTokenStorage()),
            ),
            jobLifecycleActionsProvider.overrideWithValue(lifecycle),
            providerCategoryRepositoryProvider.overrideWithValue(FakeProviderCategoryRepository()),
            rewardRepositoryProvider.overrideWithValue(FakeRewardRepository()),
            contactRepositoryProvider.overrideWithValue(
              _FakeContactRepository(phoneNumber: '+9779812345678'),
            ),
          ],
          child: const MaterialApp(home: ProviderHomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Accepted'));
      await tester.pumpAndSettle();

      // Before completion: contact is locked, and Start Work is available.
      expect(find.text('🔒 Available after job completion'), findsOneWidget);
      expect(find.text('Start Work'), findsOneWidget);

      await tester.tap(find.text('Start Work'));
      await tester.pumpAndSettle();

      expect(find.text('Mark Work Complete'), findsOneWidget);
      expect(find.text('🔒 Available after job completion'), findsOneWidget);

      await tester.tap(find.text('Mark Work Complete'));
      await tester.pumpAndSettle();
      // Confirmation dialog.
      await tester.tap(find.widgetWithText(FilledButton, 'Complete'));
      await tester.pumpAndSettle();

      // The job moves out of the Accepted tab (matching ACCEPTED/
      // IN_PROGRESS only) into Completed once its status changes — switch
      // tabs to find it there.
      await tester.tap(find.text('Completed'));
      await tester.pumpAndSettle();

      // After completion: contact unlocks and shows the real phone number.
      expect(find.text('📞 +9779812345678'), findsOneWidget);
      expect(find.text('🔒 Available after job completion'), findsNothing);
    },
  );
}

class _FakeContactRepository implements ContactRepository {
  _FakeContactRepository({required this.phoneNumber});

  final String phoneNumber;

  @override
  Future<String> getContact(String jobId) async => phoneNumber;
}
