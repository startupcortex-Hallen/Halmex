import '../models/assistant_message.dart';
import '../models/dashboard_stats.dart';
import '../models/fiado.dart';
import '../models/notification_item.dart';
import '../models/plan.dart';
import '../models/product.dart';
import '../models/product_negotiation.dart';
import '../models/radar.dart';
import '../models/sale.dart';
import '../models/service_order.dart';
import '../models/store.dart';
import '../models/vip_supplier.dart';
import '../models/warranty.dart';

class DemoData {
  const DemoData._();

  static const storeId = 'demo-store';
  static const userId = 'demo-user';

  static Store get store => const Store(
        id: storeId,
        name: 'MT Briques',
        slug: 'mt-briques',
        ownerName: 'MT Briques',
        description: 'Curadoria de iPhones e acessórios com procedência.',
        whatsapp: '5511999999999',
        city: 'Rio de Janeiro',
        state: 'RJ',
        isPublic: true,
        bankName: 'Nubank',
        pixKeyType: 'CPF',
        pixKey: '123.456.789-00',
        pixReceiverName: 'MT Briques',
        pixReceiverCity: 'RIO DE JANEIRO',
        documentEmitterName: 'MT Briques',
        documentEmitterDocument: '12.345.678/0001-90',
        planSlug: 'anual',
        planName: 'Plano Avançado',
      );

  static List<Product> get products => [
        const Product(
          id: 'p1',
          storeId: storeId,
          name: 'iPhone 15 Pro de 128Gb',
          category: 'iPhone',
          condition: 'Usado',
          costCents: 295000,
          priceCents: 340000,
          stockQuantity: 0,
          minStock: 1,
          status: ProductStatus.available,
          brand: 'Apple',
          model: 'iPhone 15 Pro',
          imageUrl: 'https://images.unsplash.com/photo-1695048133142-1a20484d2569?w=300&q=80',
        ),
        const Product(
          id: 'p2',
          storeId: storeId,
          name: 'iPhone 13 Rose de 128Gb',
          category: 'iPhone',
          condition: 'Usado',
          costCents: 80000,
          priceCents: 150000,
          stockQuantity: 0,
          minStock: 1,
          status: ProductStatus.available,
          brand: 'Apple',
          model: 'iPhone 13',
          imageUrl: 'https://images.unsplash.com/photo-1632661674596-df8be070a5c5?w=300&q=80',
        ),
        const Product(
          id: 'p3',
          storeId: storeId,
          name: 'iPhone 15 Pro Max 256Gb',
          category: 'iPhone',
          condition: 'Usado',
          costCents: 335000,
          priceCents: 385000,
          stockQuantity: 0,
          minStock: 1,
          status: ProductStatus.available,
          brand: 'Apple',
          model: 'iPhone 15 Pro Max',
          imageUrl: 'https://images.unsplash.com/photo-1695048133142-1a20484d2569?w=300&q=80',
        ),
        const Product(
          id: 'p4',
          storeId: storeId,
          name: 'iPhone 13 de 128Gb',
          category: 'iPhone',
          condition: 'Usado',
          costCents: 175000,
          priceCents: 215000,
          stockQuantity: 1,
          minStock: 0,
          status: ProductStatus.available,
          brand: 'Apple',
          model: 'iPhone 13',
          imageUrl: 'https://images.unsplash.com/photo-1632661674596-df8be070a5c5?w=300&q=80',
          negotiation: ProductNegotiation(
            mode: NegotiationMode.tradePlusCash,
            minCashCents: 50000,
            acceptSameCategory: true,
            acceptOtherCategories: true,
            acceptCustomProposals: true,
            notes: 'Aceito troca com torna a partir de R\$ 500,00.',
          ),
        ),
        const Product(
          id: 'p5',
          storeId: storeId,
          name: 'iPhone 15 de 128Gb',
          category: 'iPhone',
          condition: 'Usado',
          costCents: 230000,
          priceCents: 270000,
          stockQuantity: 0,
          minStock: 1,
          status: ProductStatus.available,
          brand: 'Apple',
          model: 'iPhone 15',
          imageUrl: 'https://images.unsplash.com/photo-1695048133142-1a20484d2569?w=300&q=80',
        ),
        const Product(
          id: 'p6',
          storeId: storeId,
          name: 'iPhone 13 Pro Max de 128Gb',
          category: 'iPhone',
          condition: 'Usado',
          costCents: 225000,
          priceCents: 270000,
          stockQuantity: 0,
          minStock: 1,
          status: ProductStatus.available,
          brand: 'Apple',
          model: 'iPhone 13 Pro Max',
          imageUrl: 'https://images.unsplash.com/photo-1632661674596-df8be070a5c5?w=300&q=80',
        ),
        const Product(
          id: 'p7',
          storeId: storeId,
          name: 'iPhone 16 de 128Gb',
          category: 'iPhone',
          condition: 'Novo',
          costCents: 310000,
          priceCents: 370000,
          stockQuantity: 1,
          minStock: 0,
          status: ProductStatus.available,
          brand: 'Apple',
          model: 'iPhone 16',
          imageUrl: 'https://images.unsplash.com/photo-1695048133142-1a20484d2569?w=300&q=80',
        ),
        const Product(
          id: 'p8',
          storeId: storeId,
          name: 'iPhone 11 de 64Gb',
          category: 'iPhone',
          condition: 'Usado',
          costCents: 70000,
          priceCents: 110000,
          stockQuantity: 2,
          minStock: 0,
          status: ProductStatus.available,
          brand: 'Apple',
          model: 'iPhone 11',
          imageUrl: 'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=300&q=80',
        ),
      ];

  static List<Sale> get sales => [
        Sale(
          id: 's1',
          storeId: storeId,
          customerId: 'c1',
          customerName: 'Ana Souza',
          customerPhone: '21999990001',
          items: [
            SaleItem(
              id: 'si1',
              saleId: 's1',
              productId: 'p4',
              productName: 'iPhone 13 de 128Gb',
              quantity: 1,
              unitPriceCents: 215000,
              unitCostCents: 175000,
              imageUrl: 'https://images.unsplash.com/photo-1632661674596-df8be070a5c5?w=300&q=80',
            ),
          ],
          paymentType: SalePaymentType.cash,
          status: SaleStatus.completed,
          totalCents: 215000,
          costCents: 175000,
          soldAt: DateTime.now().subtract(const Duration(days: 2, hours: 3)),
          warrantyDays: 30,
          notes: 'Venda com garantia de 30 dias.',
        ),
        Sale(
          id: 's2',
          storeId: storeId,
          customerId: 'c2',
          customerName: 'Carlos Lima',
          customerPhone: '21999990002',
          items: [
            SaleItem(
              id: 'si2',
              saleId: 's2',
              productId: 'p8',
              productName: 'iPhone 11 de 64Gb',
              quantity: 1,
              unitPriceCents: 110000,
              unitCostCents: 70000,
              imageUrl: 'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=300&q=80',
            ),
          ],
          paymentType: SalePaymentType.fiado,
          status: SaleStatus.pending,
          totalCents: 110000,
          costCents: 70000,
          soldAt: DateTime.now().subtract(const Duration(days: 5)),
          warrantyDays: 90,
          dueDate: DateTime.now().add(const Duration(days: 25)),
          installments: 3,
          notes: 'Fiado em 3 parcelas.',
        ),
      ];

  static List<Fiado> get fiados => [
        Fiado(
          id: 'f1',
          storeId: storeId,
          customerId: 'c2',
          customerName: 'Carlos Lima',
          customerPhone: '21999990002',
          totalCents: 110000,
          paidCents: 36667,
          status: FiadoStatus.partial,
          createdAt: DateTime.now().subtract(const Duration(days: 5)),
          description: 'iPhone 11 64Gb',
          saleId: 's2',
          installments: [
            FiadoInstallment(
              id: 'fi1',
              number: 1,
              dueDate: DateTime.now().subtract(const Duration(days: 5)),
              amountCents: 36667,
              paidCents: 36667,
              paidAt: DateTime.now().subtract(const Duration(days: 5)),
            ),
            FiadoInstallment(
              id: 'fi2',
              number: 2,
              dueDate: DateTime.now().add(const Duration(days: 25)),
              amountCents: 36667,
            ),
            FiadoInstallment(
              id: 'fi3',
              number: 3,
              dueDate: DateTime.now().add(const Duration(days: 55)),
              amountCents: 36666,
            ),
          ],
        ),
      ];

  static List<ServiceOrder> get serviceOrders => [
        ServiceOrder(
          id: 'os1',
          storeId: storeId,
          customerName: 'Marina Alves',
          customerPhone: '21999990003',
          device: 'iPhone 12 Pro',
          imei: '356789012345678',
          serviceDescription: 'Troca de tela e revisão da placa.',
          entryCondition: 'Carcaça com riscos leves, sem chip.',
          status: ServiceOrderStatus.open,
          openedAt: DateTime.now().subtract(const Duration(days: 1)),
          estimatedDelivery: DateTime.now().add(const Duration(days: 2)),
          serviceValueCents: 45000,
          partsCostCents: 18000,
          notes: 'Cliente autorizou o serviço por WhatsApp.',
        ),
      ];

  static List<Warranty> get warranties => [
        Warranty(
          id: 'w1',
          storeId: storeId,
          customerName: 'Ana Souza',
          customerPhone: '21999990001',
          productName: 'iPhone 13 de 128Gb',
          startsAt: DateTime.now().subtract(const Duration(days: 2)),
          endsAt: DateTime.now().add(const Duration(days: 28)),
          saleId: 's1',
          terms: 'Garantia de 30 dias para defeitos de fabricação.',
        ),
        Warranty(
          id: 'w2',
          storeId: storeId,
          customerName: 'Carlos Lima',
          customerPhone: '21999990002',
          productName: 'iPhone 11 de 64Gb',
          startsAt: DateTime.now().subtract(const Duration(days: 5)),
          endsAt: DateTime.now().add(const Duration(days: 5)),
          saleId: 's2',
          terms: 'Garantia de 90 dias.',
        ),
      ];

  static List<RadarSearch> get searches => [
        RadarSearch(
          id: 'rs1',
          storeId: storeId,
          name: 'iPhone 11',
          term: 'iPhone 11',
          source: MarketplaceSource.facebook,
          minPriceCents: 0,
          maxPriceCents: 120000,
          state: 'RJ',
          city: 'Rio de Janeiro',
          frequencyMinutes: 30,
          active: true,
          mode: SearchMode.automatic,
          lastRunAt: DateTime.now().subtract(const Duration(minutes: 12)),
          opportunitiesCount: 8,
        ),
      ];

  static List<Opportunity> get opportunities => [
        Opportunity(
          id: 'o1',
          searchId: 'rs1',
          storeId: storeId,
          source: MarketplaceSource.facebook,
          externalId: 'fb-1',
          title: 'iPhone 11 64GB',
          priceCents: 55000,
          averagePriceCents: 71995,
          location: 'Rio de Janeiro, RJ',
          url: 'https://facebook.com/marketplace',
          foundAt: DateTime.now().subtract(const Duration(hours: 6)),
          imageUrl: 'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=600&q=80',
        ),
        Opportunity(
          id: 'o2',
          searchId: 'rs1',
          storeId: storeId,
          source: MarketplaceSource.facebook,
          externalId: 'fb-2',
          title: 'iPhone 11',
          priceCents: 23000,
          averagePriceCents: 71995,
          location: 'Nilópolis, RJ',
          url: 'https://facebook.com/marketplace',
          foundAt: DateTime.now().subtract(const Duration(days: 1)),
          imageUrl: 'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=600&q=80',
        ),
        Opportunity(
          id: 'o3',
          searchId: 'rs1',
          storeId: storeId,
          source: MarketplaceSource.facebook,
          externalId: 'fb-3',
          title: 'iPhone 11 64GB Face ID off',
          priceCents: 60000,
          averagePriceCents: 71995,
          location: 'Rio de Janeiro, RJ',
          url: 'https://facebook.com/marketplace',
          foundAt: DateTime.now().subtract(const Duration(hours: 6)),
          imageUrl: 'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=600&q=80',
        ),
        Opportunity(
          id: 'o4',
          searchId: 'rs1',
          storeId: storeId,
          source: MarketplaceSource.facebook,
          externalId: 'fb-4',
          title: 'iPhone 11',
          priceCents: 40000,
          averagePriceCents: 71995,
          location: 'Rio de Janeiro, RJ',
          url: 'https://facebook.com/marketplace',
          foundAt: DateTime.now().subtract(const Duration(hours: 22)),
          imageUrl: 'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=600&q=80',
        ),
        Opportunity(
          id: 'o5',
          searchId: 'rs1',
          storeId: storeId,
          source: MarketplaceSource.olx,
          externalId: 'olx-1',
          title: 'iPhone 11 64GB',
          priceCents: 80000,
          averagePriceCents: 71995,
          location: 'Niterói, RJ',
          url: 'https://olx.com.br',
          foundAt: DateTime.now().subtract(const Duration(hours: 3)),
          imageUrl: 'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=600&q=80',
        ),
        Opportunity(
          id: 'o6',
          searchId: 'rs1',
          storeId: storeId,
          source: MarketplaceSource.enjoei,
          externalId: 'enjoei-1',
          title: 'iPhone 11 64GB',
          priceCents: 70000,
          averagePriceCents: 71995,
          location: 'São Paulo, SP',
          url: 'https://enjoei.com.br',
          foundAt: DateTime.now().subtract(const Duration(hours: 8)),
          imageUrl: 'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=600&q=80',
        ),
      ];

  static List<NotificationItem> get notifications => [
        NotificationItem(
          id: 'n1',
          title: 'Nova oportunidade no Radar',
          body: 'iPhone 11 por R\$ 550,00 no Facebook Marketplace.',
          kind: NotificationKind.opportunity,
          createdAt: DateTime.now().subtract(const Duration(minutes: 18)),
        ),
        NotificationItem(
          id: 'n2',
          title: 'Fiado próximo do vencimento',
          body: 'A parcela de Carlos Lima vence em 25 dias.',
          kind: NotificationKind.fiado,
          createdAt: DateTime.now().subtract(const Duration(hours: 3)),
          read: true,
        ),
        NotificationItem(
          id: 'n3',
          title: 'Garantia vencendo',
          body: 'A garantia do iPhone 11 de Carlos Lima vence em 5 dias.',
          kind: NotificationKind.warranty,
          createdAt: DateTime.now().subtract(const Duration(days: 1)),
        ),
      ];

  static List<Plan> get plans => const [
        Plan(
          id: 'plan-mensal',
          slug: 'mensal',
          name: 'Mensal',
          priceCents: 2000,
          cycleMonths: 1,
          description: 'Flexibilidade total — cancele quando quiser.',
          checkoutUrl: null,
          limits: PlanLimits(
            searches: 5,
            frequencyMinutes: 60,
            imeiPerMonth: 10,
            aiPerMonth: 30,
            listings: 5,
          ),
        ),
        Plan(
          id: 'plan-anual',
          slug: 'anual',
          name: 'Anual',
          priceCents: 19200,
          compareAtPriceCents: 24000,
          cycleMonths: 12,
          description: '20% de desconto — de R\$ 240 por R\$ 192.',
          checkoutUrl: null,
          popular: true,
          limits: PlanLimits(
            searches: 20,
            frequencyMinutes: 15,
            imeiPerMonth: 100,
            aiPerMonth: 300,
            listings: 20,
          ),
        ),
        Plan(
          id: 'plan-trimestral',
          slug: 'trimestral',
          name: 'Trimestral',
          priceCents: 5000,
          compareAtPriceCents: 6000,
          cycleMonths: 3,
          description: 'Promoção: R\$ 10 de desconto — de R\$ 60 por R\$ 50.',
          checkoutUrl: null,
          limits: PlanLimits(
            searches: 10,
            frequencyMinutes: 30,
            imeiPerMonth: 30,
            aiPerMonth: 100,
            listings: 10,
          ),
        ),
      ];

  static List<UsageSummary> get usage => [
        UsageSummary(
          feature: 'Busca automática',
          used: 1,
          limit: 20,
          periodStart: DateTime.now(),
        ),
        UsageSummary(
          feature: 'Validador de IMEI',
          used: 0,
          limit: 100,
          periodStart: DateTime.now(),
        ),
        UsageSummary(
          feature: 'IA de negociação',
          used: 3,
          limit: 300,
          periodStart: DateTime.now(),
        ),
        UsageSummary(
          feature: 'Anúncios',
          used: 0,
          limit: 20,
          periodStart: DateTime.now(),
        ),
      ];

  static List<AssistantMessage> get assistantMessages => [
        AssistantMessage(
          id: 'am1',
          role: AssistantRole.assistant,
          content: 'Olá! Cole o link de um anúncio ou descreva a negociação. Eu ajudo com argumentos, contraproposta e a primeira resposta.',
          createdAt: DateTime.now().subtract(const Duration(minutes: 2)),
        ),
      ];

  static DashboardStats get dashboard {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 0, 23, 59);
    final monthSales = sales.where((s) => !s.soldAt.isBefore(start)).toList();
    final revenue = monthSales.fold(0, (sum, s) => sum + s.totalCents);
    final cost = monthSales.fold(0, (sum, s) => sum + s.costCents);
    final stockValue = products.fold(0, (sum, p) => sum + p.costCents * p.stockQuantity);
    return DashboardStats(
      revenueCents: revenue,
      investmentCents: cost,
      stockValueCents: stockValue,
      soldCount: monthSales.fold(0, (sum, s) => sum + s.itemCount),
      profitCents: revenue - cost,
      goalCents: 500000,
      salesCount: monthSales.length,
      productsCount: products.length,
      openFiadoCents: fiados.fold(0, (sum, f) => sum + f.remainingCents),
      openServiceOrders: serviceOrders.where((e) => e.status == ServiceOrderStatus.open).length,
      activeWarranties: warranties.where((e) => !e.isExpired).length,
      opportunitiesCount: opportunities.length,
      periodStart: start,
      periodEnd: end,
    );
  }

  static const vipSupplierSettings = VipSupplierSettings(
    subtitle: 'Exemplo de demonstração, sem contatos reais',
    groupDescription:
        'No ambiente conectado, o convite do grupo VIP aparece somente após a compra aprovada.',
  );

  static const List<VipSupplier> vipSuppliers = [
    VipSupplier(
      id: 'demo-supplier-1',
      name: 'Fornecedor Exemplo A',
      description: 'Contato fictício usado apenas para demonstrar a tela.',
      tags: 'Exemplo',
      state: 'SP',
      sortOrder: 1,
    ),
    VipSupplier(
      id: 'demo-supplier-2',
      name: 'Fornecedor Exemplo B',
      description: 'Contato fictício usado apenas para demonstrar a tela.',
      tags: 'Exemplo',
      state: 'RJ',
      sortOrder: 2,
    ),
    VipSupplier(
      id: 'demo-supplier-3',
      name: 'Fornecedor Exemplo C',
      description: 'Contato fictício usado apenas para demonstrar a tela.',
      tags: 'Exemplo',
      state: 'MG',
      sortOrder: 3,
    ),
  ];
}
