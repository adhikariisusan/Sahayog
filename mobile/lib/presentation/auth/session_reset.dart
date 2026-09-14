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
/// Kept here rather than duplicated in login, register and logout, all
/// three of which now call it.
void resetSessionScopedProviders(WidgetRef ref) {
  ref.invalidate(isLoggedInProvider);
  ref.invalidate(currentUserProvider);

  // Jobs and offers
  ref.invalidate(myJobsProvider);
  ref.invalidate(providerFeedJobsProvider);
  ref.invalidate(myEngagementsProvider);
  ref.invalidate(jobDetailProvider);
  ref.invalidate(jobBidsProvider);
  ref.invalidate(jobAttachmentsProvider);
  ref.invalidate(jobContactProvider);
  ref.invalidate(jobRouteProvider);

  // Services
  ref.invalidate(myCategoriesProvider);

  // Chat
  ref.invalidate(myConversationsProvider);
  ref.invalidate(jobConversationProvider);
  ref.invalidate(conversationProvider);

  // Anything that could draw a red dot for the wrong person
  ref.invalidate(notificationsProvider);
  ref.invalidate(notificationSummaryProvider);

  // Wallet and rewards
  ref.invalidate(coinWalletProvider);
  ref.invalidate(coinTransactionsProvider);

  // Location
  ref.invalidate(savedAddressesProvider);
}
