import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/contact_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_attachment_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/location/location_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';

/// Drops every scrap of the previous account's data.
///
/// Most of these are plain (non-autoDispose) providers, so without this the
/// next account to sign in inherits whatever the last one left behind — its
/// profile, its jobs, its offers, and most visibly its notifications and
/// red dots. That has to be one list, called from every place a session
/// starts or ends, because a provider missing from a copy of the list in
/// one call site is exactly how account data leaks across a logout.
///
/// Kept here rather than duplicated in login, register, logout, and the
/// automatic 401 logout, all of which now call it.
///
/// Takes a [ProviderContainer] rather than a `WidgetRef` because the 401
/// path fires from inside `sessionHttpClientProvider`'s own `Provider`
/// builder, where the ambient `ref` is a plain `Ref` — a different,
/// unrelated type from `WidgetRef` in this Riverpod version, so a
/// `WidgetRef`-typed parameter can't be satisfied from there. Both `Ref`
/// and `WidgetRef` expose the same `.container`, so passing that through
/// (`ref.container`) works identically from either context without
/// duplicating this list.
void resetSessionScopedProviders(ProviderContainer container) {
  container.invalidate(isLoggedInProvider);
  container.invalidate(currentUserProvider);
  refreshDataProviders(container);
}

/// Every remote-data provider that can go stale while the app sits idle —
/// the same list [resetSessionScopedProviders] uses for a logout/login, but
/// without touching auth state. Also called when the app returns to the
/// foreground (see `AppLifecycleListener` in `main.dart`): a backgrounded
/// app can miss a new bid, message, or notification entirely, since nothing
/// was polling while it wasn't visible.
void refreshDataProviders(ProviderContainer container) {
  // Jobs and offers
  container.invalidate(myJobsProvider);
  container.invalidate(providerFeedJobsProvider);
  container.invalidate(myEngagementsProvider);
  container.invalidate(jobDetailProvider);
  container.invalidate(jobBidsProvider);
  container.invalidate(jobAttachmentsProvider);
  container.invalidate(jobContactProvider);
  container.invalidate(jobRouteProvider);

  // Services
  container.invalidate(myCategoriesProvider);

  // Chat
  container.invalidate(myConversationsProvider);
  container.invalidate(jobConversationProvider);
  container.invalidate(conversationProvider);

  // Anything that could draw a red dot for the wrong person
  container.invalidate(notificationsProvider);
  container.invalidate(notificationSummaryProvider);

  // Wallet and rewards
  container.invalidate(coinWalletProvider);
  container.invalidate(coinTransactionsProvider);

  // Location
  container.invalidate(savedAddressesProvider);
}
