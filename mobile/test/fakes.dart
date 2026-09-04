import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/domain/entities/app_notification.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/entities/coin_transaction.dart';
import 'package:sahayog_mobile/domain/entities/coin_wallet.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/reward.dart';
import 'package:sahayog_mobile/domain/entities/user.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/domain/repositories/bid_repository.dart';
import 'package:sahayog_mobile/domain/repositories/category_repository.dart';
import 'package:sahayog_mobile/domain/repositories/job_lifecycle_repository.dart';
import 'package:sahayog_mobile/domain/repositories/notification_repository.dart';
import 'package:sahayog_mobile/domain/repositories/provider_category_repository.dart';
import 'package:sahayog_mobile/domain/repositories/reward_repository.dart';
import 'package:sahayog_mobile/domain/repositories/user_repository.dart';

/// Pumps [widget] and flushes [SplashScreen]'s fixed startup delay.
/// `pumpAndSettle` alone won't fire that `Future.delayed` timer, since
/// nothing schedules a new frame while the splash is just waiting — an
/// explicit `pump(duration)` is required to advance the fake clock past it.
Future<void> pumpAppPastSplash(WidgetTester tester, Widget widget) async {
  await tester.pumpWidget(widget);
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
}

class InMemoryTokenStorage implements TokenStorage {
  String? _token;

  @override
  Future<void> save(String token) async => _token = token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> clear() async => _token = null;
}

const fakeCategory = Category(id: '1', name: 'Cooking', slug: 'cooking', isActive: true, sortOrder: 0);

class FakeCategoryRepository implements CategoryRepository {
  @override
  Future<List<Category>> getCategories() async => [fakeCategory];

  @override
  Future<Category> getCategory(String categoryId) async => fakeCategory;
}

const fakeClientUser = User(id: '1', email: 'client@example.com', fullName: 'Test Client', role: 'CLIENT');
const fakeProviderUser = User(id: '2', email: 'provider@example.com', fullName: 'Test Provider', role: 'PROVIDER');

class FakeUserRepository implements UserRepository {
  FakeUserRepository([this.user = fakeClientUser]);

  final User user;

  @override
  Future<User> getMe() async => user;
}

class FakeProviderCategoryRepository implements ProviderCategoryRepository {
  FakeProviderCategoryRepository([this.categories = const []]);

  final List<Category> categories;

  @override
  Future<List<Category>> getMyCategories() async => categories;

  @override
  Future<List<Category>> updateMyCategories(List<String> categoryIds) async => categories;
}

class FakeBidRepository implements BidRepository {
  FakeBidRepository({this.myBids = const []});

  final List<Bid> myBids;

  @override
  Future<List<Bid>> getMyBids() async => myBids;

  @override
  Future<List<Bid>> getJobBids(String jobId) async => [];

  @override
  Future<Bid> submitBid({required String jobId, required String amount}) => throw UnimplementedError();

  @override
  Future<Bid> acceptOffer(String jobId) => throw UnimplementedError();

  @override
  Future<Bid> acceptBid({required String jobId, required String bidId}) => throw UnimplementedError();

  @override
  Future<Bid> rejectBid({required String jobId, required String bidId}) => throw UnimplementedError();
}

class FakeRewardRepository implements RewardRepository {
  FakeRewardRepository({this.balance = 0, this.rewards = const []});

  int balance;
  final List<Reward> rewards;
  final List<CoinTransaction> transactions = [];

  @override
  Future<CoinWallet> getWallet() async => CoinWallet(balance: balance);

  @override
  Future<List<CoinTransaction>> getTransactions() async => transactions;

  @override
  Future<List<Reward>> getRewards() async => rewards;

  @override
  Future<CoinTransaction> redeem(String rewardId) async {
    final reward = rewards.firstWhere((r) => r.id == rewardId);
    if (balance < reward.cost) {
      throw Exception('Insufficient balance: have $balance, need ${reward.cost}');
    }
    balance -= reward.cost;
    final transaction = CoinTransaction(
      id: 'tx-${transactions.length + 1}',
      amount: -reward.cost,
      type: 'REWARD_REDEMPTION',
      referenceType: 'reward',
      referenceId: reward.id,
      description: 'Redeemed: ${reward.name}',
    );
    transactions.add(transaction);
    return transaction;
  }
}

class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository({this.notifications = const []});

  List<AppNotification> notifications;

  @override
  Future<List<AppNotification>> getNotifications() async => notifications;

  @override
  Future<AppNotification> markAsRead(String notificationId) async {
    final updated = notifications
        .map(
          (n) => n.id == notificationId
              ? AppNotification(
                  id: n.id,
                  type: n.type,
                  title: n.title,
                  body: n.body,
                  referenceId: n.referenceId,
                  isRead: true,
                )
              : n,
        )
        .toList();
    notifications = updated;
    return updated.firstWhere((n) => n.id == notificationId);
  }
}

class FakeJobLifecycleRepository implements JobLifecycleRepository {
  FakeJobLifecycleRepository({required this.job});

  Job job;

  @override
  Future<Job> startWork(String jobId) async {
    job = Job(
      id: job.id,
      title: job.title,
      description: job.description,
      categoryId: job.categoryId,
      offeredAmount: job.offeredAmount,
      status: 'IN_PROGRESS',
      latitude: job.latitude,
      longitude: job.longitude,
      address: job.address,
    );
    return job;
  }

  @override
  Future<Job> completeWork(String jobId) async {
    job = Job(
      id: job.id,
      title: job.title,
      description: job.description,
      categoryId: job.categoryId,
      offeredAmount: job.offeredAmount,
      status: 'COMPLETED',
      latitude: job.latitude,
      longitude: job.longitude,
      address: job.address,
    );
    return job;
  }
}

/// A user repository whose `getMe` always fails — for asserting that a
/// transient profile error does not read as a logout.
class FailingUserRepository implements UserRepository {
  @override
  Future<User> getMe() async => throw const AppFailure.offline();
}
