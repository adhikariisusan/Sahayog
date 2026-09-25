import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/core/google_sign_in_client.dart';
import 'package:sahayog_mobile/data/datasources/token_storage.dart';
import 'package:sahayog_mobile/domain/entities/app_notification.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/entities/coin_transaction.dart';
import 'package:sahayog_mobile/domain/entities/chat_message.dart';
import 'package:sahayog_mobile/domain/entities/coin_wallet.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';
import 'package:sahayog_mobile/domain/entities/disputed_job.dart';
import 'package:sahayog_mobile/domain/entities/geocode_suggestion.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/job_attachment.dart';
import 'package:sahayog_mobile/domain/entities/job_engagement.dart';
import 'package:sahayog_mobile/domain/entities/job_payment.dart';
import 'package:sahayog_mobile/domain/entities/notification_summary.dart';
import 'package:sahayog_mobile/domain/entities/participant.dart';
import 'package:sahayog_mobile/domain/entities/reward.dart';
import 'package:sahayog_mobile/domain/entities/saved_address.dart';
import 'package:sahayog_mobile/domain/entities/security_question.dart';
import 'package:sahayog_mobile/domain/entities/user.dart';
import 'package:sahayog_mobile/domain/entities/user_stats.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/domain/repositories/admin_repository.dart';
import 'package:sahayog_mobile/domain/repositories/bid_repository.dart';
import 'package:sahayog_mobile/domain/repositories/category_repository.dart';
import 'package:sahayog_mobile/domain/repositories/chat_repository.dart';
import 'package:sahayog_mobile/domain/repositories/geocoding_repository.dart';
import 'package:sahayog_mobile/domain/repositories/job_attachment_repository.dart';
import 'package:sahayog_mobile/domain/repositories/job_lifecycle_repository.dart';
import 'package:sahayog_mobile/domain/repositories/job_repository.dart';
import 'package:sahayog_mobile/domain/repositories/notification_repository.dart';
import 'package:sahayog_mobile/domain/repositories/provider_category_repository.dart';
import 'package:sahayog_mobile/domain/repositories/reward_repository.dart';
import 'package:sahayog_mobile/domain/repositories/saved_address_repository.dart';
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

/// Stands in for the native account picker, which can't run in a widget
/// test. [idToken] is null to simulate the user cancelling.
class FakeGoogleSignInClient extends GoogleSignInClient {
  FakeGoogleSignInClient({this.idToken = 'fake-google-id-token'});

  final String? idToken;

  @override
  Future<String?> signIn() async => idToken;
}

const fakeCategory = Category(id: '1', name: 'Cooking', slug: 'cooking', isActive: true, sortOrder: 0);

class FakeCategoryRepository implements CategoryRepository {
  @override
  Future<List<Category>> getCategories() async => [fakeCategory];

  @override
  Future<Category> getCategory(String categoryId) async => fakeCategory;
}

// DateTime has no const constructor, so these fixtures can't be const
// either — a plain `final` top-level value works exactly the same way for
// a fixture that's never mutated.
final fakeClientUser = User(
  id: '1',
  email: 'client@example.com',
  fullName: 'Test Client',
  phoneNumber: '+9779800000001',
  role: 'CLIENT',
  createdAt: _fakeUserCreatedAt,
);
final fakeProviderUser = User(
  id: '2',
  email: 'provider@example.com',
  fullName: 'Test Provider',
  phoneNumber: '+9779800000002',
  role: 'PROVIDER',
  createdAt: _fakeUserCreatedAt,
);
final _fakeUserCreatedAt = DateTime(2026, 1, 1);
final fakeAdminUser = User(
  id: '3',
  email: 'admin@example.com',
  fullName: 'Test Admin',
  phoneNumber: '+9779800000003',
  role: 'CLIENT',
  createdAt: _fakeUserCreatedAt,
  isAdmin: true,
);

class FakeUserRepository implements UserRepository {
  FakeUserRepository([User? user]) : user = user ?? fakeClientUser;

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
      phoneNumber: user.phoneNumber,
      role: user.role,
      createdAt: user.createdAt,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? user.avatarUrl),
      isAdmin: user.isAdmin,
      ratingAvg: user.ratingAvg,
      ratingCount: user.ratingCount,
      jobsCompletedCount: user.jobsCompletedCount,
    );
    return user;
  }

  /// Set to make the next `changePassword` call fail with any error.
  Object? changePasswordFailure;
  ({String currentPassword, String newPassword})? lastChangePasswordArgs;

  @override
  Future<void> changePassword({required String currentPassword, required String newPassword}) async {
    if (changePasswordFailure != null) throw changePasswordFailure!;
    lastChangePasswordArgs = (currentPassword: currentPassword, newPassword: newPassword);
  }

  @override
  Future<User> uploadAvatar({required List<int> bytes, required String fileName, required String mimeType}) async {
    if (failure != null) throw failure!;
    user = User(
      id: user.id,
      email: user.email,
      fullName: user.fullName,
      phoneNumber: user.phoneNumber,
      role: user.role,
      createdAt: user.createdAt,
      avatarUrl: 'https://example.com/avatars/${user.id}.jpg',
      isAdmin: user.isAdmin,
      ratingAvg: user.ratingAvg,
      ratingCount: user.ratingCount,
      jobsCompletedCount: user.jobsCompletedCount,
    );
    return user;
  }

  UserStats stats = const UserStats(role: 'CLIENT');

  @override
  Future<UserStats> getMyStats() async {
    if (failure != null) throw failure!;
    return stats;
  }

  /// Set to make the next `deleteAccount` call fail with any error.
  Object? deleteAccountFailure;
  String? lastDeleteAccountPassword;
  bool accountWasDeleted = false;

  @override
  Future<void> deleteAccount({String? password}) async {
    if (deleteAccountFailure != null) throw deleteAccountFailure!;
    lastDeleteAccountPassword = password;
    accountWasDeleted = true;
  }

  String? lastRegisteredDeviceToken;
  String? lastUnregisteredDeviceToken;

  @override
  Future<void> registerDeviceToken({required String token, required String platform}) async {
    lastRegisteredDeviceToken = token;
  }

  @override
  Future<void> unregisterDeviceToken(String token) async {
    lastUnregisteredDeviceToken = token;
  }

  List<({String questionId, String answer})>? lastSetSecurityAnswers;

  @override
  Future<List<SecurityQuestion>> fetchSecurityQuestionCatalog() async => const [
        SecurityQuestion(id: '1', text: 'What city were you born in?'),
        SecurityQuestion(id: '2', text: "What was your first pet's name?"),
        SecurityQuestion(id: '3', text: 'What was your childhood nickname?'),
      ];

  @override
  Future<void> setSecurityAnswers(List<({String questionId, String answer})> answers) async {
    if (failure != null) throw failure!;
    lastSetSecurityAnswers = answers;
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
  final List<String> withdrawnBids = [];

  /// How many times [getJobBids] has been called — lets a test prove a
  /// screen actually re-fetched (e.g. after invalidating the provider that
  /// backs it) rather than just trusting its local state.
  int getJobBidsCallCount = 0;

  /// Set to make the next call fail with any error — a real conflict
  /// (`AppFailure(FailureKind.rejected, ...)`), or any other kind, so tests
  /// can assert the UI shows what actually happened rather than assuming a
  /// cause.
  Object? failure;

  /// Set to hold [acceptBid]/[rejectBid] open, so a test can prove the
  /// button disables itself for the duration of one in-flight request
  /// rather than just trusting a fast, unblocked fake to prevent a race.
  Completer<void>? respondGate;

  @override
  Future<List<Bid>> getMyBids() async => myBids;

  @override
  Future<List<Bid>> getJobBids(String jobId) async {
    getJobBidsCallCount++;
    return jobBids;
  }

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
    if (respondGate != null) await respondGate!.future;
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
    if (respondGate != null) await respondGate!.future;
    if (failure != null) throw failure!;
    return Bid(
      id: bidId,
      jobId: jobId,
      providerId: fakeProviderUser.id,
      amount: '800.00',
      status: 'REJECTED',
    );
  }

  @override
  Future<Bid> withdrawBid({required String jobId, required String bidId}) async {
    withdrawnBids.add(bidId);
    if (failure != null) throw failure!;
    return Bid(
      id: bidId,
      jobId: jobId,
      providerId: fakeProviderUser.id,
      amount: '800.00',
      status: 'WITHDRAWN',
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
  FakeJobLifecycleRepository({required this.job, this.clientAlreadyConfirmed = false});

  Job job;
  JobPayment? payment;

  /// Simulates the client having already tapped "Job Done" outside this
  /// screen's view by the time the work is marked finished — so a test that
  /// only exercises the provider side can still reach a real CLOSED without
  /// pretending the provider's confirmation alone is what closes a job.
  final bool clientAlreadyConfirmed;

  /// Set to make the next lifecycle call (`startWork`, `completeWork`,
  /// `confirmPaymentReceived`, `confirmJobDone`, `raiseDispute`) fail with
  /// any error, so tests can assert the UI shows what actually happened
  /// rather than a fixed generic message.
  Object? failure;

  /// Every payment/job-done confirmation attempt, so a test can prove a
  /// double tap reached the backend at most as many times as it was allowed
  /// to and still produced one payment.
  int paymentConfirmations = 0;
  int jobDoneConfirmations = 0;
  int disputesRaised = 0;
  int ratingsSubmitted = 0;

  Job _withStatus(String status, {bool? jobDone, bool? paymentReceived, int? ratingStars}) => Job(
        id: job.id,
        title: job.title,
        description: job.description,
        categoryId: job.categoryId,
        offeredAmount: job.offeredAmount,
        agreedAmount: job.agreedAmount,
        acceptedProvider: job.acceptedProvider,
        client: job.client,
        status: status,
        jobDoneConfirmed: jobDone ?? job.jobDoneConfirmed,
        paymentReceivedConfirmed: paymentReceived ?? job.paymentReceivedConfirmed,
        ratingStars: ratingStars ?? job.ratingStars,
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
    // Deliberately NOT closed: the work is finished, the money is not —
    // unless the client's side was already simulated as confirmed.
    job = _withStatus('COMPLETED', jobDone: clientAlreadyConfirmed);
    return job;
  }

  /// Mirrors the backend: one payment row per job however many times either
  /// side confirms, and the job only closes once BOTH have.
  JobPayment _confirmedPayment() => payment ??= JobPayment(
        id: 'pay-1',
        jobId: job.id,
        amount: job.agreedAmount ?? job.offeredAmount,
      );

  @override
  Future<JobPayment> confirmPaymentReceived(String jobId) async {
    if (failure != null) throw failure!;
    paymentConfirmations++;
    payment = JobPayment(
      id: _confirmedPayment().id,
      jobId: jobId,
      amount: _confirmedPayment().amount,
      method: 'CASH_ON_COMPLETION',
      clientConfirmedAt: payment?.clientConfirmedAt,
      providerConfirmedAt: DateTime(2026),
    );
    job = _withStatus(
      job.jobDoneConfirmed ? 'CLOSED' : 'COMPLETED',
      paymentReceived: true,
    );
    return payment!;
  }

  @override
  Future<JobPayment> confirmJobDone(String jobId) async {
    if (failure != null) throw failure!;
    jobDoneConfirmations++;
    payment = JobPayment(
      id: _confirmedPayment().id,
      jobId: jobId,
      amount: _confirmedPayment().amount,
      method: payment?.method,
      clientConfirmedAt: DateTime(2026),
      providerConfirmedAt: payment?.providerConfirmedAt,
    );
    job = _withStatus(
      job.paymentReceivedConfirmed ? 'CLOSED' : 'COMPLETED',
      jobDone: true,
    );
    return payment!;
  }

  @override
  Future<Job> raiseDispute(String jobId) async {
    if (failure != null) throw failure!;
    disputesRaised++;
    job = _withStatus('DISPUTED');
    return job;
  }

  @override
  Future<JobPayment?> getPayment(String jobId) async => payment;

  @override
  Future<void> rateProvider(String jobId, int stars) async {
    if (failure != null) throw failure!;
    ratingsSubmitted++;
    job = _withStatus(job.status, ratingStars: stars);
  }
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
  /// category filter at all, and — for pagination — exactly which
  /// limit/offset each page request carried.
  final List<({List<String>? categoryIds, int? limit, int? offset})> feedRequests = [];

  /// Set to hold every `getJobs` call open until released, so a test can
  /// exercise "a page is still loading" (e.g. the duplicate-request guard).
  Completer<void>? loadGate;

  /// When set, `getJobs` ignores [feed]/slicing entirely and returns these
  /// pages in call order instead (repeating the last once exhausted) — lets
  /// a test script an exact, possibly-overlapping response sequence across
  /// successive page requests, which real ranked-slicing can never produce.
  List<List<Job>>? scriptedPages;
  int _scriptedCalls = 0;

  /// Set to make the next `createJob`/`editJob`/`cancelJob`/`deleteJob` call
  /// fail with any error, so tests can assert the UI shows what actually
  /// happened rather than a fixed generic message.
  Object? failure;

  /// Every edit/cancel/delete call recorded, so a test can assert the right
  /// job and fields reached the repository.
  final List<String> editedJobIds = [];
  final List<({String jobId, String? reason})> cancelledJobs = [];
  final List<String> deletedJobIds = [];

  @override
  Future<List<Job>> getJobs({List<String>? categoryIds, int? limit, int? offset}) async {
    feedRequests.add((categoryIds: categoryIds, limit: limit, offset: offset));
    if (loadGate != null) await loadGate!.future;
    if (failure != null) throw failure!;
    if (scriptedPages != null) {
      final pages = scriptedPages!;
      final page = pages[_scriptedCalls.clamp(0, pages.length - 1)];
      _scriptedCalls++;
      return page;
    }
    final matching = feed.where((j) => j.matchesMyServices);
    final rest = feed.where((j) => !j.matchesMyServices);
    final ranked = [...matching, ...rest];
    final start = (offset ?? 0).clamp(0, ranked.length);
    if (limit == null) return ranked.sublist(start);
    return ranked.sublist(start, (start + limit).clamp(start, ranked.length));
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

  @override
  Future<Job> editJob({
    required String jobId,
    String? description,
    String? offeredAmount,
    double? latitude,
    double? longitude,
    String? address,
  }) async {
    editedJobIds.add(jobId);
    if (failure != null) throw failure!;
    final job = await getJob(jobId);
    final updated = Job(
      id: job.id,
      title: job.title,
      description: description ?? job.description,
      categoryId: job.categoryId,
      offeredAmount: offeredAmount ?? job.offeredAmount,
      agreedAmount: job.agreedAmount,
      status: job.status,
      acceptedProvider: job.acceptedProvider,
      client: job.client,
      latitude: latitude ?? job.latitude,
      longitude: longitude ?? job.longitude,
      address: address ?? job.address,
    );
    myJobs = [for (final j in myJobs) if (j.id == jobId) updated else j];
    return updated;
  }

  @override
  Future<Job> cancelJob({required String jobId, String? reason}) async {
    cancelledJobs.add((jobId: jobId, reason: reason));
    if (failure != null) throw failure!;
    final job = await getJob(jobId);
    final cancelled = Job(
      id: job.id,
      title: job.title,
      description: job.description,
      categoryId: job.categoryId,
      offeredAmount: job.offeredAmount,
      agreedAmount: job.agreedAmount,
      status: 'CANCELLED',
      acceptedProvider: job.acceptedProvider,
      client: job.client,
      latitude: job.latitude,
      longitude: job.longitude,
      address: job.address,
    );
    myJobs = [for (final j in myJobs) if (j.id == jobId) cancelled else j];
    return cancelled;
  }

  @override
  Future<void> deleteJob(String jobId) async {
    deletedJobIds.add(jobId);
    if (failure != null) throw failure!;
    myJobs = myJobs.where((j) => j.id != jobId).toList();
  }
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

  /// Set to hold `sendMessage` open until the test completes it — lets a
  /// test observe the state *while a send is still in flight* (the
  /// optimistic bubble), rather than only before and after.
  Completer<void>? sendGate;

  /// Fed to `connect()`'s stream — lets a test simulate the WebSocket
  /// delivering a message (e.g. the echo of one the app itself just sent),
  /// independently of whatever `sendMessage` returns over REST.
  final _wsController = StreamController<ChatMessage>.broadcast();

  /// Pushes `message` as if the WebSocket had just delivered it.
  void emitFromSocket(ChatMessage message) => _wsController.add(message);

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
    if (sendGate != null) await sendGate!.future;
    if (failure != null) throw failure!;
    final message = ChatMessage(
      id: 'msg-${messages.length + 1}',
      conversationId: conversationId,
      senderId: fakeClientParticipant.id,
      body: body,
      createdAt: DateTime.now(),
    );
    messages = [...messages, message];
    return message;
  }

  @override
  Stream<ChatMessage> connect(String conversationId) => _wsController.stream;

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

  @override
  Future<void> changePassword({required String currentPassword, required String newPassword}) async =>
      throw const AppFailure.offline();

  @override
  Future<User> uploadAvatar({required List<int> bytes, required String fileName, required String mimeType}) async =>
      throw const AppFailure.offline();

  @override
  Future<UserStats> getMyStats() async => throw const AppFailure.offline();

  @override
  Future<void> deleteAccount({String? password}) async => throw const AppFailure.offline();

  @override
  Future<void> registerDeviceToken({required String token, required String platform}) async =>
      throw const AppFailure.offline();

  @override
  Future<void> unregisterDeviceToken(String token) async => throw const AppFailure.offline();

  @override
  Future<List<SecurityQuestion>> fetchSecurityQuestionCatalog() async =>
      throw const AppFailure.offline();

  @override
  Future<void> setSecurityAnswers(List<({String questionId, String answer})> answers) async =>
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

class FakeGeocodingRepository implements GeocodingRepository {
  FakeGeocodingRepository({this.results = const [], this.reverseResult});

  List<GeocodeSuggestion> results;
  GeocodeSuggestion? reverseResult;

  /// Set to make the next `search`/`reverseGeocode` call fail with any
  /// error, so tests can assert the UI shows what actually happened.
  Object? failure;

  /// Every search query received, in order, so a test can assert a debounce
  /// collapsed rapid typing into one request rather than one per keystroke.
  final List<String> searchQueries = [];

  @override
  Future<List<GeocodeSuggestion>> search(String query, {double? nearLatitude, double? nearLongitude}) async {
    searchQueries.add(query);
    if (failure != null) throw failure!;
    return results;
  }

  @override
  Future<GeocodeSuggestion> reverseGeocode({required double latitude, required double longitude}) async {
    if (failure != null) throw failure!;
    return reverseResult ??
        GeocodeSuggestion(formatted: '${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}', latitude: latitude, longitude: longitude);
  }
}

class FakeSavedAddressRepository implements SavedAddressRepository {
  FakeSavedAddressRepository({this.addresses = const []});

  List<SavedAddress> addresses;

  /// Set to make the next call fail with any error, so tests can assert the
  /// UI shows what actually happened rather than a fixed generic message.
  Object? failure;

  @override
  Future<List<SavedAddress>> getAddresses() async => addresses;

  @override
  Future<SavedAddress> createAddress({
    required String label,
    required String address,
    required double latitude,
    required double longitude,
  }) async {
    if (failure != null) throw failure!;
    final created = SavedAddress(
      id: 'addr-${addresses.length + 1}',
      label: label,
      address: address,
      latitude: latitude,
      longitude: longitude,
    );
    addresses = [...addresses, created];
    return created;
  }

  @override
  Future<void> deleteAddress(String addressId) async {
    if (failure != null) throw failure!;
    addresses = addresses.where((a) => a.id != addressId).toList();
  }
}
