import 'dart:typed_data';

import '../models/ad_generation.dart';
import '../models/assistant_message.dart';
import '../models/dashboard_stats.dart';
import '../models/fiado.dart';
import '../models/imei_validation.dart';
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

abstract class AppRepository {
  Future<Store> getStore();
  Future<Store> updateStore(Store store);
  Future<Store> getPublicStore(String slug);
  Future<List<Product>> getPublicProducts(String slug);
  Future<List<StorePhoto>> getStorePhotos(String storeId);
  Future<void> addStorePhoto(
    String storeId, {
    required String url,
    String? storagePath,
  });
  Future<void> deleteStorePhoto(String id);

  Future<List<Product>> getProducts();
  Future<Product?> getProduct(String id);
  Future<Product> saveProduct(Product product);
  Future<void> deleteProduct(String id);
  Future<String> uploadProductImage({
    required String productId,
    required Uint8List bytes,
    required String extension,
  });
  Future<String> uploadStoreAsset({
    required String storeId,
    required Uint8List bytes,
    required String filename,
  });

  Future<List<Sale>> getSales({DateTime? from, DateTime? to});
  Future<Sale> saveSale(Sale sale);

  Future<List<Fiado>> getFiados({DateTime? from, DateTime? to});
  Future<Fiado> saveFiado(Fiado fiado);
  Future<void> registerFiadoPayment(
    String fiadoId,
    int amountCents, {
    DateTime? paidAt,
  });

  Future<List<ServiceOrder>> getServiceOrders();
  Future<ServiceOrder> saveServiceOrder(ServiceOrder order);
  Future<void> updateServiceOrderStatus(String id, ServiceOrderStatus status);

  Future<List<Warranty>> getWarranties();
  Future<Warranty> saveWarranty(Warranty warranty);

  Future<String> uploadDocumentPdf({
    required Uint8List bytes,
    required String filename,
  });
  Future<void> saveDocumentRecord({
    required String type,
    String? referenceType,
    String? referenceId,
    required String number,
    required Map<String, dynamic> metadata,
    String? storagePath,
  });

  Future<List<RadarSearch>> getSearches();
  Future<RadarSearch> saveSearch(RadarSearch search);
  Future<List<Map<String, dynamic>>> runSearch({
    required String storeId,
    String? searchId,
  });
  Future<void> toggleSearch(String id, bool active);
  Future<void> deleteSearch(String id);

  Future<List<Opportunity>> getOpportunities({String? searchId});
  Future<void> updateOpportunityStatus(String id, OpportunityStatus status);
  Future<String> importOpportunityAsProduct(
    String opportunityId, {
    int costCents = 0,
    int priceCents = 0,
  });

  Future<bool> hasMarketplaceTerms();
  Future<void> acceptMarketplaceTerms();
  Future<List<MarketplaceListing>> getMarketplaceFeed();
  Future<void> publishMarketplaceListing({
    required String productId,
    required int priceCents,
    String description = '',
  });
  Future<void> unpublishMarketplaceListing(String listingId);
  Future<VipSupplierDirectory> getVipSupplierDirectory();

  Future<NegotiationTarget?> getNegotiationTarget(String productId);
  Future<List<ProductProposal>> getProposals();
  Future<ProductProposal?> getProposal(String id);
  Future<ProposalThread?> getProposalThread(String proposalId);
  Future<ProductProposal> submitProductProposal(ProductProposalDraft draft);
  Future<ProductProposal> counterProductProposal({
    required String proposalId,
    required ProductProposalDraft draft,
  });
  Future<void> respondProductProposal(
    String proposalId,
    ProposalStatus status, {
    String message = '',
  });
  Future<void> cancelProductProposal(String proposalId);
  Future<String> uploadProposalImage({
    required Uint8List bytes,
    required String extension,
  });

  /// Executa [action] sem enfileirar mutações na outbox offline. Usado pelo
  /// sincronizador para que falhas de rede façam o backoff funcionar.
  Future<T> withoutOfflineQueue<T>(Future<T> Function() action) => action();

  Future<DashboardStats> getDashboard({DateTime? from, DateTime? to});
  Future<List<ChartPoint>> getRevenueSeries({DateTime? from, DateTime? to});
  Future<int> getBusinessGoal(int year, int month);
  Future<void> setBusinessGoal(int year, int month, int goalCents);

  Future<List<NotificationItem>> getNotifications();
  Future<void> markNotificationRead(String id);
  Future<void> markAllNotificationsRead();

  Future<List<Plan>> getPlans();
  Future<List<UsageSummary>> getUsage();
  Future<Map<String, dynamic>> getNotificationPreferences();
  Future<void> saveNotificationPreferences(Map<String, dynamic> values);
  Future<Subscription?> getSubscription();

  Future<List<AssistantMessage>> getAssistantMessages();
  Future<AssistantMessage> sendAssistantMessage(String message);

  Future<ImeiValidation> validateImei(String imei);
  Future<List<Map<String, dynamic>>> getImeiHistory();
  Future<String> generateAdCopy({
    required String product,
    required String condition,
    required String price,
    required String platform,
    String? details,
  });
  Future<List<AdGeneration>> getAdGenerations();
  Future<AdGeneration> saveAdGeneration(AdGeneration generation);
  Future<void> deleteAdGeneration(String id);

  Future<void> signOut();
}
