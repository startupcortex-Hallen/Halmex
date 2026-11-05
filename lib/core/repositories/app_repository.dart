import 'dart:typed_data';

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

abstract class AppRepository {
  Future<Store> getStore();
  Future<Store> updateStore(Store store);
  Future<Store> getPublicStore(String slug);
  Future<List<Product>> getPublicProducts(String slug);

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

  Future<List<Fiado>> getFiados();
  Future<Fiado> saveFiado(Fiado fiado);
  Future<void> registerFiadoPayment(String fiadoId, int amountCents, {DateTime? paidAt});

  Future<List<ServiceOrder>> getServiceOrders();
  Future<ServiceOrder> saveServiceOrder(ServiceOrder order);
  Future<void> updateServiceOrderStatus(String id, ServiceOrderStatus status);

  Future<List<Warranty>> getWarranties();
  Future<Warranty> saveWarranty(Warranty warranty);

  Future<List<RadarSearch>> getSearches();
  Future<RadarSearch> saveSearch(RadarSearch search);
  Future<void> toggleSearch(String id, bool active);
  Future<void> deleteSearch(String id);

  Future<List<Opportunity>> getOpportunities({String? searchId});
  Future<void> updateOpportunityStatus(String id, OpportunityStatus status);

  Future<DashboardStats> getDashboard({DateTime? from, DateTime? to});
  Future<List<ChartPoint>> getRevenueSeries({int days = 7});

  Future<List<NotificationItem>> getNotifications();
  Future<void> markNotificationRead(String id);
  Future<void> markAllNotificationsRead();

  Future<List<Plan>> getPlans();
  Future<List<UsageSummary>> getUsage();
  Future<Subscription?> getSubscription();

  Future<List<AssistantMessage>> getAssistantMessages();
  Future<AssistantMessage> sendAssistantMessage(String message);

  Future<String> validateImei(String imei);
  Future<List<Map<String, dynamic>>> getImeiHistory();
  Future<String> generateAdCopy({
    required String product,
    required String condition,
    required String price,
    required String platform,
    String? details,
  });

  Future<void> signOut();
}
