import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import '../config/app_config.dart';
import '../models/ad_generation.dart';
import '../offline/offline_database.dart';
import '../offline/offline_sync_service.dart';
import '../models/assistant_message.dart';
import '../models/dashboard_stats.dart';
import '../models/fiado.dart';
import '../models/notification_item.dart';
import '../models/plan.dart';
import '../models/product.dart';
import '../models/radar.dart';
import '../models/sale.dart';
import '../models/service_order.dart';
import '../models/store.dart';
import '../models/warranty.dart';
import '../repositories/app_repository.dart';
import '../repositories/demo_repository.dart';
import '../repositories/supabase_repository.dart';
import 'auth_controller.dart';

final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  if (!AppConfig.isConfigured) return null;
  return Supabase.instance.client;
});

final repositoryProvider = Provider<AppRepository>((ref) {
  if (AppConfig.isDemo) return DemoRepository();
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return DemoRepository();
  return SupabaseRepository(client, offline: ref.watch(offlineSyncServiceProvider));
});

final authControllerProvider =
    StateNotifierProvider<AuthController, AppAuthState>((ref) => AuthController(ref));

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
  return ref.watch(repositoryProvider).getSales();
});

final fiadosProvider = FutureProvider<List<Fiado>>((ref) async {
  return ref.watch(repositoryProvider).getFiados();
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

final notificationsProvider = FutureProvider<List<NotificationItem>>((ref) async {
  return ref.watch(repositoryProvider).getNotifications();
});

final plansProvider = FutureProvider<List<Plan>>((ref) async {
  return ref.watch(repositoryProvider).getPlans();
});

final usageProvider = FutureProvider<List<UsageSummary>>((ref) async {
  return ref.watch(repositoryProvider).getUsage();
});

final subscriptionProvider = FutureProvider<Subscription?>((ref) async {
  return ref.watch(repositoryProvider).getSubscription();
});

final dashboardProvider = FutureProvider<DashboardStats>((ref) async {
  return ref.watch(repositoryProvider).getDashboard();
});

final revenueSeriesProvider = FutureProvider<List<ChartPoint>>((ref) async {
  return ref.watch(repositoryProvider).getRevenueSeries();
});

final assistantMessagesProvider = FutureProvider<List<AssistantMessage>>((ref) async {
  return ref.watch(repositoryProvider).getAssistantMessages();
});

final imeiHistoryProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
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
final opportunitySourceProvider = StateProvider<MarketplaceSource?>((ref) => null);
final opportunitySortProvider = StateProvider<String>((ref) => 'relevant');

class RefreshToken extends StateNotifier<int> {
  RefreshToken() : super(0);
  void refresh() => state++;
}

final refreshTokenProvider = StateNotifierProvider<RefreshToken, int>((ref) {
  return RefreshToken();
});

final monthlyGoalProvider = StateProvider<int>((ref) => 500000);





class AdGenerationsController extends StateNotifier<List<AdGeneration>> {
  AdGenerationsController() : super(const []);

  void add(AdGeneration generation) => state = [generation, ...state];

  void remove(String id) => state = state.where((e) => e.id != id).toList();
}

final adGenerationsProvider =
    StateNotifierProvider<AdGenerationsController, List<AdGeneration>>((ref) {
  return AdGenerationsController();
});


final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.dark);

final publicStoreProvider = FutureProvider.family<Store, String>((ref, slug) async {
  return ref.watch(repositoryProvider).getPublicStore(slug);
});

final publicProductsProvider = FutureProvider.family<List<Product>, String>((ref, slug) async {
  return ref.watch(repositoryProvider).getPublicProducts(slug);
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
  if (service == null) return 0;
  return service.pendingCount();
});
