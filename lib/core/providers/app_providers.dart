import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import '../config/app_config.dart';
import '../models/ad_generation.dart';
import '../models/admin_models.dart';
import '../offline/offline_database.dart';
import '../offline/offline_sync_service.dart';
import '../models/assistant_message.dart';
import '../models/dashboard_stats.dart';
import '../models/fiado.dart';
import '../models/marketplace_listing.dart';
import '../models/negotiation_target.dart';
import '../models/notification_item.dart';
import '../models/plan.dart';
import '../models/product.dart';
import '../models/product_proposal.dart';
import '../models/radar.dart';
import '../models/sale.dart';
import '../models/service_order.dart';
import '../models/store.dart';
import '../models/store_photo.dart';
import '../models/vip_supplier.dart';
import '../models/warranty.dart';
import '../repositories/admin_repository.dart';
import '../repositories/app_repository.dart';
import '../repositories/demo_repository.dart';
import '../repositories/payment_repository.dart';
import '../repositories/supabase_repository.dart';
import 'auth_controller.dart';

export 'appearance_providers.dart';

final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  if (!AppConfig.isConfigured) return null;
  return Supabase.instance.client;
});

final repositoryProvider = Provider<AppRepository>((ref) {
  if (AppConfig.isDemo) return DemoRepository();
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return DemoRepository();
  return SupabaseRepository(
    client,
    offline: ref.watch(offlineSyncServiceProvider),
  );
});

final adminRepositoryProvider = Provider<AdminRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null ? null : AdminRepository(client);
});

final paymentRepositoryProvider = Provider<PaymentRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null ? null : PaymentRepository(client);
});

final adminOverviewProvider = FutureProvider<AdminOverview>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) throw StateError('Admin requer Supabase real.');
  return repository.getOverview();
});

final adminUsersProvider = FutureProvider<List<AdminUser>>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) throw StateError('Admin requer Supabase real.');
  return repository.listUsers();
});

final adminStoresProvider = FutureProvider<List<AdminStore>>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) throw StateError('Admin requer Supabase real.');
  return repository.listStores();
});

final adminStoreDetailProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, storeId) async {
      final repository = ref.watch(adminRepositoryProvider);
      if (repository == null) throw StateError('Admin requer Supabase real.');
      return repository.getStoreDetail(storeId);
    });

final adminPlansProvider = FutureProvider<List<Plan>>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) throw StateError('Admin requer Supabase real.');
  return repository.listPlans();
});

final adminSubscriptionsProvider = FutureProvider<List<AdminSubscription>>((
  ref,
) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) throw StateError('Admin requer Supabase real.');
  return repository.listSubscriptions();
});

final adminPaymentsProvider = FutureProvider<List<AdminPayment>>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) throw StateError('Admin requer Supabase real.');
  return repository.listPayments();
});

final adminUsageProvider = FutureProvider<List<AdminUsage>>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) throw StateError('Admin requer Supabase real.');
  return repository.listUsage();
});

final adminAuditProvider = FutureProvider<List<AdminAuditEntry>>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) throw StateError('Admin requer Supabase real.');
  return repository.listAudit();
});

final adminSettingsProvider = FutureProvider<List<AdminAppSetting>>((
  ref,
) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) throw StateError('Admin requer Supabase real.');
  return repository.listSettings();
});

final adminWebhooksProvider = FutureProvider<List<AdminWebhookEvent>>((
  ref,
) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) throw StateError('Admin requer Supabase real.');
  return repository.listWebhooks();
});

final adminRadarProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) throw StateError('Admin requer Supabase real.');
  return repository.listRadar();
});

final adminMarketplaceProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) throw StateError('Admin requer Supabase real.');
  return repository.listMarketplace();
});

final adminReferralsProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) throw StateError('Admin requer Supabase real.');
  return repository.listReferrals();
});

final adminBroadcastsProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) throw StateError('Admin requer Supabase real.');
  return repository.listBroadcasts();
});
final adminIntegrationsProvider = FutureProvider<AdminIntegrationStatus>((
  ref,
) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) throw StateError('Admin requer Supabase real.');
  return repository.getIntegrationStatus();
});

final authControllerProvider =
    StateNotifierProvider<AuthController, AppAuthState>(
      (ref) => AuthController(ref),
    );

final authStateProvider = Provider<AppAuthState>((ref) {
  return ref.watch(authControllerProvider);
});

final storeProvider = FutureProvider<Store>((ref) async {
  return ref.watch(repositoryProvider).getStore();
});

final productsProvider = FutureProvider<List<Product>>((ref) async {
  return ref.watch(repositoryProvider).getProducts();
});

final salesProvider = FutureProvider<List<Sale>>((ref) async {
  final period = ref.watch(selectedPeriodProvider);
  return ref
      .watch(repositoryProvider)
      .getSales(from: period.start, to: period.end);
});

final fiadosProvider = FutureProvider<List<Fiado>>((ref) async {
  final period = ref.watch(selectedPeriodProvider);
  return ref
      .watch(repositoryProvider)
      .getFiados(from: period.start, to: period.end);
});

final serviceOrdersProvider = FutureProvider<List<ServiceOrder>>((ref) async {
  return ref.watch(repositoryProvider).getServiceOrders();
});

final warrantiesProvider = FutureProvider<List<Warranty>>((ref) async {
  return ref.watch(repositoryProvider).getWarranties();
});

final searchesProvider = FutureProvider<List<RadarSearch>>((ref) async {
  return ref.watch(repositoryProvider).getSearches();
});

final opportunitiesProvider = FutureProvider<List<Opportunity>>((ref) async {
  return ref.watch(repositoryProvider).getOpportunities();
});

final marketplaceTermsProvider = FutureProvider<bool>((ref) async {
  return ref.watch(repositoryProvider).hasMarketplaceTerms();
});

final marketplaceFeedProvider = FutureProvider<List<MarketplaceListing>>((
  ref,
) async {
  return ref.watch(repositoryProvider).getMarketplaceFeed();
});

final proposalsProvider = FutureProvider<List<ProductProposal>>((ref) async {
  return ref.watch(repositoryProvider).getProposals();
});

final proposalDetailProvider = FutureProvider.family<ProductProposal?, String>((
  ref,
  id,
) async {
  return ref.watch(repositoryProvider).getProposal(id);
});

final proposalThreadProvider = FutureProvider.family<ProposalThread?, String>((
  ref,
  id,
) async {
  return ref.watch(repositoryProvider).getProposalThread(id);
});

final negotiationTargetProvider =
    FutureProvider.family<NegotiationTarget?, String>((ref, productId) async {
      return ref.watch(repositoryProvider).getNegotiationTarget(productId);
    });

final vipSupplierDirectoryProvider = FutureProvider<VipSupplierDirectory>((
  ref,
) async {
  return ref.watch(repositoryProvider).getVipSupplierDirectory();
});

final adminVipSupplierDirectoryProvider = FutureProvider<VipSupplierDirectory>((
  ref,
) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null) throw StateError('Admin requer Supabase real.');
  return repository.getVipSupplierDirectory();
});

final notificationsProvider = FutureProvider<List<NotificationItem>>((
  ref,
) async {
  return ref.watch(repositoryProvider).getNotifications();
});

final plansProvider = FutureProvider<List<Plan>>((ref) async {
  return ref.watch(repositoryProvider).getPlans();
});

final usageProvider = FutureProvider<List<UsageSummary>>((ref) async {
  return ref.watch(repositoryProvider).getUsage();
});

final notificationPreferencesProvider = FutureProvider<Map<String, dynamic>>((
  ref,
) async {
  return ref.watch(repositoryProvider).getNotificationPreferences();
});

final subscriptionProvider = FutureProvider<Subscription?>((ref) async {
  return ref.watch(repositoryProvider).getSubscription();
});

final dashboardProvider = FutureProvider<DashboardStats>((ref) async {
  final period = ref.watch(selectedPeriodProvider);
  return ref
      .watch(repositoryProvider)
      .getDashboard(from: period.start, to: period.end);
});

final revenueSeriesProvider = FutureProvider<List<ChartPoint>>((ref) async {
  final period = ref.watch(selectedPeriodProvider);
  return ref
      .watch(repositoryProvider)
      .getRevenueSeries(from: period.start, to: period.end);
});

final assistantMessagesProvider = FutureProvider<List<AssistantMessage>>((
  ref,
) async {
  return ref.watch(repositoryProvider).getAssistantMessages();
});

final imeiHistoryProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  return ref.watch(repositoryProvider).getImeiHistory();
});

final selectedPeriodProvider = StateProvider<DateTimeRange>((ref) {
  final now = DateTime.now();
  return DateTimeRange(
    start: DateTime(now.year, now.month, 1),
    end: DateTime(now.year, now.month + 1, 0, 23, 59),
  );
});

final productFilterProvider = StateProvider<String>((ref) => 'all');
final productSearchProvider = StateProvider<String>((ref) => '');
final saleSearchProvider = StateProvider<String>((ref) => '');
final fiadoFilterProvider = StateProvider<String>((ref) => 'all');
final fiadoSearchProvider = StateProvider<String>((ref) => '');
final serviceOrderFilterProvider = StateProvider<String>((ref) => 'all');
final serviceOrderSearchProvider = StateProvider<String>((ref) => '');
final warrantyFilterProvider = StateProvider<String>((ref) => 'all');
final warrantySearchProvider = StateProvider<String>((ref) => '');
final searchFilterProvider = StateProvider<String>((ref) => 'all');
final opportunitySourceProvider = StateProvider<MarketplaceSource?>(
  (ref) => null,
);
final runningSearchesProvider = StateProvider<Set<String>>((ref) => <String>{});
final opportunitySortProvider = StateProvider<String>((ref) => 'relevant');

class RefreshToken extends StateNotifier<int> {
  RefreshToken() : super(0);
  void refresh() => state++;
}

final refreshTokenProvider = StateNotifierProvider<RefreshToken, int>((ref) {
  return RefreshToken();
});

final adGenerationsProvider = FutureProvider<List<AdGeneration>>((ref) async {
  return ref.watch(repositoryProvider).getAdGenerations();
});

final publicStoreProvider = FutureProvider.family<Store, String>((
  ref,
  slug,
) async {
  return ref.watch(repositoryProvider).getPublicStore(slug);
});

final publicProductsProvider = FutureProvider.family<List<Product>, String>((
  ref,
  slug,
) async {
  return ref.watch(repositoryProvider).getPublicProducts(slug);
});

final storePhotosProvider = FutureProvider.family<List<StorePhoto>, String>((
  ref,
  storeId,
) async {
  return ref.watch(repositoryProvider).getStorePhotos(storeId);
});

final offlineDatabaseProvider = Provider<OfflineDatabase>((ref) {
  final database = OfflineDatabase();
  ref.onDispose(database.close);
  return database;
});

final offlineSyncServiceProvider = Provider<OfflineSyncService?>((ref) {
  if (kIsWeb) return null;
  return OfflineSyncService(ref.watch(offlineDatabaseProvider));
});

final pendingOutboxProvider = FutureProvider<int>((ref) async {
  final service = ref.watch(offlineSyncServiceProvider);
  final userId = ref.watch(authStateProvider).user?.id;
  if (service == null || userId == null) return 0;
  return service.pendingCount(userId);
});
