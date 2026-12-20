import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:halmex/core/models/vip_supplier.dart';
import 'package:halmex/core/providers/app_providers.dart';
import 'package:halmex/core/repositories/demo_repository.dart';
import 'package:halmex/features/suppliers/presentation/vip_suppliers_page.dart';

List<VipSupplier> _demoSuppliers() => const [
  VipSupplier(
    id: 'demo-1',
    name: 'Fornecedor Demo 1',
    description: 'Contato fictício para teste.',
    tags: 'Exemplo',
    state: 'SP',
    whatsapp: '5511999990001',
    sortOrder: 1,
  ),
  VipSupplier(
    id: 'demo-2',
    name: 'Fornecedor Demo 2',
    description: 'Contato fictício para teste.',
    tags: 'Exemplo',
    state: 'SP',
    whatsapp: '5511999990002',
    sortOrder: 2,
  ),
  VipSupplier(
    id: 'demo-3',
    name: 'Fornecedor Demo 3',
    description: 'Contato fictício para teste.',
    tags: 'Exemplo',
    state: 'SP',
    whatsapp: '5511999990003',
    sortOrder: 3,
  ),
  VipSupplier(
    id: 'demo-4',
    name: 'Fornecedor Demo 4',
    description: 'Contato fictício para teste.',
    tags: 'Exemplo',
    state: 'RJ',
    whatsapp: '5511999990004',
    sortOrder: 4,
  ),
  VipSupplier(
    id: 'demo-5',
    name: 'Fornecedor Demo 5',
    description: 'Contato fictício para teste.',
    tags: 'Exemplo',
    state: 'RJ',
    whatsapp: '5511999990005',
    sortOrder: 5,
  ),
  VipSupplier(
    id: 'demo-6',
    name: 'Fornecedor Demo 6',
    description: 'Contato fictício para teste.',
    tags: 'Exemplo',
    state: 'RJ',
    whatsapp: '5511999990006',
    sortOrder: 6,
  ),
  VipSupplier(
    id: 'demo-7',
    name: 'Fornecedor Demo 7',
    description: 'Contato fictício para teste.',
    tags: 'Exemplo',
    state: 'MG',
    whatsapp: '5511999990007',
    sortOrder: 7,
  ),
];

void main() {
  test('parseia fornecedor VIP com valores padrão', () {
    final supplier = VipSupplier.fromMap({
      'id': 'abc',
      'name': 'Fornecedor Alpha',
      'tags': 'iPhones, Eletrônicos',
      'state': 'SP',
      'whatsapp': '11 99999-0001',
    });

    expect(supplier.name, 'Fornecedor Alpha');
    expect(supplier.tagList, ['iPhones', 'Eletrônicos']);
    expect(supplier.isActive, isTrue);
    expect(supplier.sortOrder, 0);
    expect(supplier.initials, 'FA');
    expect(supplier.whatsappUrl, 'https://wa.me/5511999990001');
  });

  test('normaliza número e usa link externo como alternativa', () {
    final supplier = VipSupplier(
      id: 'x',
      name: 'Fornecedor',
      whatsapp: '5511999990002',
      linkUrl: 'https://example.com',
    );
    expect(supplier.whatsappUrl, 'https://wa.me/5511999990002');
    expect(supplier.primaryLink, 'https://wa.me/5511999990002');

    const withoutPhone = VipSupplier(
      id: 'y',
      name: 'Fornecedor',
      linkUrl: 'https://example.com',
    );
    expect(withoutPhone.whatsappUrl, isNull);
    expect(withoutPhone.primaryLink, 'https://example.com');
  });

  test('configurações usam padrões quando campos vazios', () {
    final settings = VipSupplierSettings.fromMap({
      'group_url': 'https://chat.whatsapp.com/exemplo',
      'title': '',
    });

    expect(settings.title, 'Fornecedores VIP');
    expect(settings.hasGroup, isTrue);
    expect(settings.groupUrl, 'https://chat.whatsapp.com/exemplo');
    expect(settings.priceCents, 10700);
  });

  test('modo demo não expõe contatos reais da lista VIP', () async {
    final directory = await DemoRepository().getVipSupplierDirectory();

    expect(directory.suppliers, hasLength(3));
    expect(directory.activeCount, 3);
    expect(directory.states, ['MG', 'RJ', 'SP']);
    expect(directory.settings.groupUrl, isNull);
    expect(directory.settings.hasGroup, isFalse);
    final orders = directory.suppliers.map((item) => item.sortOrder).toList();
    final sorted = [...orders]..sort();
    expect(orders, sorted);
  });

  testWidgets('página de fornecedores filtra, pagina e mostra grupo VIP', (
    tester,
  ) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        vipSupplierDirectoryProvider.overrideWith(
          (ref) async => VipSupplierDirectory(
            settings: const VipSupplierSettings(
              groupUrl: 'https://chat.whatsapp.com/exemplo',
            ),
            suppliers: _demoSuppliers(),
            hasAccess: true,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) {
            final appearance = ref.watch(appearanceProvider);
            final spec = appearance.spec;
            return MaterialApp(
              theme: spec.theme(Brightness.light),
              darkTheme: spec.theme(Brightness.dark),
              themeMode: appearance.mode,
              home: const Scaffold(body: VipSuppliersPage()),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Grupo VIP de iPhones'), findsOneWidget);
    expect(find.text('Fornecedor Demo 1'), findsOneWidget);
    expect(find.text('Página 1 de 2'), findsOneWidget);

    await tester.tap(find.text('SP').first);
    await tester.pumpAndSettle();

    expect(find.text('Fornecedor Demo 1'), findsOneWidget);
    expect(find.text('Fornecedor Demo 4'), findsNothing);
    expect(find.text('Mostrando 1–3 de 3 fornecedores'), findsOneWidget);

    await tester.tap(find.text('Todos').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Próxima página'));
    await tester.pumpAndSettle();

    expect(find.text('Página 2 de 2'), findsOneWidget);
    expect(find.text('Fornecedor Demo 7'), findsOneWidget);
  });

  testWidgets('paywall cobra o acesso à lista VIP', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        vipSupplierDirectoryProvider.overrideWith(
          (ref) => const VipSupplierDirectory(
            settings: VipSupplierSettings(),
            suppliers: [],
            hasAccess: false,
            purchaseStatus: 'pending',
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) {
            final appearance = ref.watch(appearanceProvider);
            final spec = appearance.spec;
            return MaterialApp(
              theme: spec.theme(Brightness.light),
              darkTheme: spec.theme(Brightness.dark),
              themeMode: appearance.mode,
              home: const Scaffold(body: VipSuppliersPage()),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PENDENTE'), findsOneWidget);
    expect(find.textContaining('inclusa no seu plano'), findsNothing);
    expect(find.textContaining('107,00'), findsWidgets);
    expect(find.textContaining('32,00'), findsNothing);
    expect(find.textContaining('Comprar acesso'), findsOneWidget);
    expect(find.text('Fornecedor Demo 1'), findsNothing);
  });
}
