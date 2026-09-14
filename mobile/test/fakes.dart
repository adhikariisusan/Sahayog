import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/domain/entities/app_notification.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/entities/coin_transaction.dart';
import 'package:sahayog_mobile/domain/entities/chat_message.dart';
import 'package:sahayog_mobile/domain/entities/coin_wallet.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';
import 'package:sahayog_mobile/domain/entities/disputed_job.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/job_attachment.dart';
import 'package:sahayog_mobile/domain/entities/job_engagement.dart';
import 'package:sahayog_mobile/domain/entities/job_payment.dart';
import 'package:sahayog_mobile/domain/entities/notification_summary.dart';
import 'package:sahayog_mobile/domain/entities/participant.dart';
import 'package:sahayog_mobile/domain/entities/reward.dart';
import 'package:sahayog_mobile/domain/entities/user.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/domain/repositories/admin_repository.dart';
import 'package:sahayog_mobile/domain/repositories/bid_repository.dart';
import 'package:sahayog_mobile/domain/repositories/category_repository.dart';
import 'package:sahayog_mobile/domain/repositories/chat_repository.dart';
import 'package:sahayog_mobile/domain/repositories/job_attachment_repository.dart';
import 'package:sahayog_mobile/domain/repositories/job_lifecycle_repository.dart';
import 'package:sahayog_mobile/domain/repositories/job_repository.dart';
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
const fakeAdminUser = User(
  id: '3',
  email: 'admin@example.com',
  fullName: 'Test Admin',
  role: 'CLIENT',
  isAdmin: true,
);

class FakeUserRepository implements UserRepository {
  FakeUserRepository([this.user = fakeClientUser]);

  User user;

  /// Set to make the next `updateMe` call fail with any error, so tests can
  /// assert the UI shows what actually happened rather than a fixed
  /// generic message.
  Object? failure;

  @override
  Future<User> getMe() async => user;

  @override
  Future<User> updateMe({String? fullName, String? avatarUrl, bool clearAvatar = false}) async {
    if (failure != null) throw failure!;
    user = User(
      id: user.id,
      email: user.email,
      fullName: fullName ?? user.fullName,
      role: user.role,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? user.avatarUrl),
      isAdmin: user.isAdmin,
    );
    return user;
  }
}

class FakeProviderCategoryRepository implements ProviderCategoryRepository {
  FakeProviderCategoryRepository([this.categories = const []]);

  final List<Category> categories;

  /// Set to make the next `updateMyCategories` call fail with any error, so
  /// tests can assert the UI shows what actually happened rather than a
  /// fixed generic message.
  Object? failure;

  @override
  Future<List<Category>> getMyCategories() async => categories;

  @override
  Future<List<Category>> updateMyCategories(List<String> categoryIds) async {
    if (failure != null) throw failure!;
    return categories;
  }
}

class FakeBidRepository implements BidRepository {
  FakeBidRepository({this.myBids = const [], this.jobBids = const []});

  final List<Bid> myBids;
  List<Bid> jobBids;

  /// Every call recorded, so a test can assert that a double tap produced
  /// exactly one request rather than merely that the screen looked right.
  final List<({String jobId, String amount, String? note})> submitted = [];
  final List<String> acceptedOffers = [];
  final List<String> acceptedBids = [];
  final List<String> rejectedBids = [];

  /// Set to make the next call fail with any error — a real conflict
  /// (`AppFailure(FailureKind.rejected, ...)`), or any other kind, so tests
  /// can assert the UI shows what actually happened rather than assuming a
  /// cause.
  Object? failure;

  @override
  Future<List<Bid>> getMyBids() async => myBids;

  @override
  Future<List<Bid>> getJobBids(String jobId) async => jobBids;

  @override
  Future<Bid> submitBid({required String jobId, required String amount, String? note}) async {
    submitted.add((jobId: jobId, amount: amount, note: note));
    if (failure != null) throw failure!;
    return Bid(
      id: 'bid-${submitted.length}',
      jobId: jobId,
      providerId: fakeProviderUser.id,
      amount: amount,
      note: note,
      status: 'PENDING',
    );
  }

  @override
  Future<Bid> acceptOffer(String jobId) async {
    acceptedOffers.add(jobId);
    if (failure != null) throw failure!;
    return Bid(
      id: 'bid-accepted',
      jobId: jobId,
      providerId: fakeProviderUser.id,
      amount: '1000.00',
      status: 'ACCEPTED',
    );
  }

  @override
  Future<Bid> acceptBid({required String jobId, required String bidId}) async {
    acceptedBids.add(bidId);
    if (failure != null) throw failure!;
    return Bid(
      id: bidId,
      jobId: jobId,
      providerId: fakeProviderUser.id,
      amount: '800.00',
      status: 'ACCEPTED',
    );
  }

  @override
  Future<Bid> rejectBid({required String jobId, required String bidId}) async {
    rejectedBids.add(bidId);
    if (failure != null) throw failure!;
    return Bid(
      id: bidId,
      jobId: jobId,
      providerId: fakeProviderUser.id,
      amount: '800.00',
      status: 'REJECTED',
    );
  }
}

class FakeRewardRepository implements RewardRepository {
  FakeRewardRepository({this.balance = 0, this.rewards = const []});

  int balance;
  final List<Reward> rewards;
  final List<CoinTransaction> transactions = [];

  /// Set to make the next `redeem` call fail with any error, so tests can
  /// assert the UI shows what actually happened rather than a fixed
  /// generic message.
  Object? failure;

  @override
  Future<CoinWallet> getWallet() async => CoinWallet(balance: balance);

  @override
  Future<List<CoinTransaction>> getTransactions() async => transactions;

  @override
  Future<List<Reward>> getRewards() async => rewards;

  @override
  Future<CoinTransaction> redeem(String rewardId) async {
    if (failure != null) throw failure!;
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
  FakeNotificationRepository({this.notifications = const [], NotificationSummary? summary})
    : summary = summary ?? NotificationSummary.empty;

  List<AppNotification> notifications;
  NotificationSummary summary;

  /// Which jobs were explicitly marked read, so a test can check that
  /// opening a job actually cleared its dot server-side rather than just
  /// hiding it.
  final List<String> markedJobsRead = [];
  int markAllReadCalls = 0;

  @override
  Future<List<AppNotification>> getNotifications() async => notifications;

  @override
  Future<NotificationSummary> getSummary() async => summary;

  @override
  Future<NotificationSummary> markJobRead(String jobId) async {
    markedJobsRead.add(jobId);
    final remaining = Map<String, int>.from(summary.unreadByJob)..remove(jobId);
    summary = NotificationSummary(
      unreadTotal: remaining.values.fold(0, (a, b) => a + b),
      unreadMessages: summary.unreadMessages,
      unreadByJob: remaining,
    );
    return summary;
  }

  @override
  Future<NotificationSummary> markAllRead() async {
    markAllReadCalls++;
    notifications = notifications
        .map(
          (n) => AppNotification(
            id: n.id,
            type: n.type,
            title: n.title,
            body: n.body,
            referenceId: n.referenceId,
            isRead: true,
          ),
        )
        .toList();
    summary = NotificationSummary.empty;
    return summary;
  }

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
  JobPayment? payment;

  /// Set to make the next lifecycle call (`startWork`, `completeWork`,
  /// `confirmPaymentReceived`) fail with any error, so tests can assert the
  /// UI shows what actually happened rather than a fixed generic message.
  Object? failure;

  /// Every payment confirmation attempt, so a test can prove a double tap
  /// reached the backend at most as many times as it was allowed to and
  /// still produced one payment.
  int paymentConfirmations = 0;

  Job _withStatus(String status, {bool paid = false}) => Job(
        id: job.id,
        title: job.title,
        description: job.description,
        categoryId: job.categoryId,
        offeredAmount: job.offeredAmount,
        agreedAmount: job.agreedAmount,
        acceptedProvider: job.acceptedProvider,
        client: job.client,
        status: status,
        paymentConfirmed: paid,
        latitude: job.latitude,
        longitude: job.longitude,
        address: job.address,
      );

  @override
  Future<Job> startWork(String jobId) async {
    if (failure != null) throw failure!;
    job = _withStatus('IN_PROGRESS');
    return job;
  }

  @override
  Future<Job> completeWork(String jobId) async {
    if (failure != null) throw failure!;
    // Deliberately NOT closed: the work is finished, the money is not.
    job = _withStatus('COMPLETED');
    return job;
  }

  @override
  Future<JobPayment> confirmPaymentReceived(String jobId) async {
    if (failure != null) throw failure!;
    paymentConfirmations++;
    // Mirrors the backend: one payment per job however many times this is
    // called, and confirming is what closes the job.
    payment ??= JobPayment(
      id: 'pay-1',
      jobId: jobId,
      amount: job.agreedAmount ?? job.offeredAmount,
      method: 'CASH_ON_COMPLETION',
    );
    job = _withStatus('CLOSED', paid: true);
    return payment!;
  }

  @override
  Future<JobPayment?> getPayment(String jobId) async => payment;
}

/// A job repository backed by a plain in-memory list.
///
/// Deliberately mirrors what the real API does rather than what the old
/// client-side filtering did: [getJobs] returns the discovery feed exactly
/// as given, ranking by `matchesMyServices` but never filtering by it, so a
/// test can prove the screen shows every open job when no services are set.
class FakeJobRepository implements JobRepository {
  FakeJobRepository({
    this.feed = const [],
    this.myJobs = const [],
    this.engagements = const [],
  });

  List<Job> feed;
  List<Job> myJobs;
  List<JobEngagement> engagements;

  /// Records every call, so a test can show the feed was fetched without any
  /// category filter at all.
  final List<List<String>?> feedRequests = [];

  /// Set to make the next `createJob` call fail with any error, so tests
  /// can assert the UI shows what actually happened rather than a fixed
  /// generic message.
  Object? failure;

  @override
  Future<List<Job>> getJobs({List<String>? categoryIds}) async {
    feedRequests.add(categoryIds);
    final matching = feed.where((j) => j.matchesMyServices);
    final rest = feed.where((j) => !j.matchesMyServices);
    return [...matching, ...rest];
  }

  @override
  Future<Job> getJob(String jobId) async =>
      [...feed, ...myJobs, ...engagements.map((e) => e.job)].firstWhere((j) => j.id == jobId);

  @override
  Future<List<Job>> getMyJobs() async => myJobs;

  @override
  Future<List<JobEngagement>> getMyEngagements() async => engagements;

  @override
  Future<Job> createJob({
    required String title,
    required String description,
    required String categoryId,
    required String offeredAmount,
    double? latitude,
    double? longitude,
    String? address,
  }) async {
    if (failure != null) throw failure!;
    return Job(
      id: 'job-${myJobs.length + 1}',
      title: title,
      description: description,
      categoryId: categoryId,
      offeredAmount: offeredAmount,
      status: 'PUBLISHED',
      latitude: latitude,
      longitude: longitude,
      address: address,
    );
  }

  @override
  Future<Job> publishJob(String jobId) async => getJob(jobId);
}

const fakeProviderParticipant = Participant(
  id: '2',
  fullName: 'Ram Bahadur',
  role: 'PROVIDER',
);

const fakeClientParticipant = Participant(
  id: '1',
  fullName: 'Sita Sharma',
  role: 'CLIENT',
);

/// A chat repository with a fixed conversation, whose participants come
/// from the "server" rather than being inferred by the screen.
class FakeChatRepository implements ChatRepository {
  FakeChatRepository({required this.conversation, this.messages = const []});

  Conversation conversation;
  List<ChatMessage> messages;

  /// Set to make the next `sendMessage` call fail with any error, so tests
  /// can assert the UI shows what actually happened rather than a fixed
  /// generic message.
  Object? failure;

  @override
  Future<List<Conversation>> getMyConversations() async => [conversation];

  @override
  Future<Conversation?> getConversationForJob(String jobId) async =>
      conversation.jobId == jobId ? conversation : null;

  @override
  Future<Conversation> getConversation(String conversationId) async => conversation;

  @override
  Future<List<ChatMessage>> getMessages(String conversationId) async => messages;

  @override
  Future<ChatMessage> sendMessage({required String conversationId, required String body}) async {
    if (failure != null) throw failure!;
    final message = ChatMessage(
      id: 'msg-${messages.length + 1}',
      conversationId: conversationId,
      senderId: fakeClientParticipant.id,
      body: body,
    );
    messages = [...messages, message];
    return message;
  }

  @override
  Stream<ChatMessage> connect(String conversationId) => const Stream.empty();

  @override
  void disconnect() {}
}

class FakeJobAttachmentRepository implements JobAttachmentRepository {
  @override
  Future<List<JobAttachment>> getAttachments(String jobId) async => const [];

  @override
  Future<JobAttachment> createAttachment({
    required String jobId,
    required List<int> bytes,
    required String fileName,
    required String mimeType,
  }) => throw UnimplementedError();
}

/// A user repository whose `getMe` always fails — for asserting that a
/// transient profile error does not read as a logout.
class FailingUserRepository implements UserRepository {
  @override
  Future<User> getMe() async => throw const AppFailure.offline();

  @override
  Future<User> updateMe({String? fullName, String? avatarUrl, bool clearAvatar = false}) async =>
      throw const AppFailure.offline();
}

const fakeDisputedJob = DisputedJob(
  id: '1',
  title: 'Fix leaking sink',
  description: 'Kitchen tap',
  offeredAmount: '1000.00',
  client: fakeClientParticipant,
  acceptedProvider: fakeProviderParticipant,
);

class FakeAdminRepository implements AdminRepository {
  FakeAdminRepository([this.disputedJobs = const [fakeDisputedJob]]);

  List<DisputedJob> disputedJobs;

  /// Set to make the next `resolveDispute` call fail with any error, so
  /// tests can assert the UI shows what actually happened.
  Object? failure;

  /// Every resolve call recorded as (jobId, outcome, note), so a test can
  /// assert the right outcome/note reached the repository.
  final calls = <(String, String, String)>[];

  @override
  Future<List<DisputedJob>> fetchDisputedJobs() async => disputedJobs;

  @override
  Future<void> resolveDispute(String jobId, {required String outcome, required String note}) async {
    calls.add((jobId, outcome, note));
    if (failure != null) throw failure!;
    disputedJobs = disputedJobs.where((job) => job.id != jobId).toList();
  }
}
