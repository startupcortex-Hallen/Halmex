# Sistema de Temas Dinâmicos — HALMEX

**Projeto:** HALMEX White-Label  
**Diretório:** `D:\aplicativos\brique`  
**Stack:** Flutter 3.41.7 · Material 3 · Riverpod · GoRouter · shared_preferences  
**Última atualização:** 12/11/2026

---

## 1. Visão geral

O aplicativo possui um sistema de personalização visual com **6 temas completos**, acessível pelo menu hambúrguer em **“Personalizar aparência”**. A troca é instantânea, não exige reiniciar o app e é persistida no dispositivo.

Cada tema define:

- Cor primária, secundária e estados de interação.
- Fundo, superfícies, campos, bordas e sombras.
- Textos primário, secundário e suave.
- Cores semânticas de sucesso, alerta, perigo e informação.
- Gradientes de fundo, cards e botões.
- Variantes clara e escura.

A arquitetura é centralizada em `ThemeData`, `ColorScheme` e uma `ThemeExtension` própria (`AppPalette`). Nenhuma tela deve declarar cores fixas de marca.

---

## 2. Temas disponíveis

| ID persistido | Nome | Identidade | Brilho recomendado |
|---|---|---|---|
| `original` | Original | Verde `#2BCC7C`, base escura e superfícies metálicas | Mantém o modo atual |
| `blackGold` | Preto e Dourado | Preto profundo, grafite e dourado `#D4AF37` | Escuro |
| `oceanBlue` | Ocean Blue | Azul-marinho, azul vibrante e superfícies claras | Claro |
| `forestGreen` | Forest Green | Verde-esmeralda, verde-escuro e fundos suaves | Claro |
| `purplePremium` | Purple Premium | Roxo profundo, violeta e lavanda | Escuro |
| `cleanLight` | Clean Light | Branco, cinza suave e azul discreto | Claro |

### Cores principais

| Tema | Primária (light) | Primária (dark) | Fundo (light) | Fundo (dark) |
|---|---|---|---|---|
| Original | `#2BCC7C` | `#2BCC7C` | `#F6F7F5` | `#111111` |
| Preto e Dourado | `#8A6A14` | `#D4AF37` | `#FBF8F0` | `#0A0A0A` |
| Ocean Blue | `#0B63CE` | `#4DA3FF` | `#F2F7FD` | `#06131F` |
| Forest Green | `#047857` | `#34D399` | `#F2F8F4` | `#06120C` |
| Purple Premium | `#6D28D9` | `#A78BFA` | `#F8F5FF` | `#0A0614` |
| Clean Light | `#2563EB` | `#60A5FA` | `#F8FAFC` | `#0B1220` |

> O tema Original preserva os valores originais do aplicativo, incluindo o toggle claro/escuro existente.

---

## 3. Arquitetura

### 3.1 Arquivos principais

| Arquivo | Responsabilidade |
|---|---|
| `lib/core/theme/app_palette.dart` | `ThemeExtension` com todos os tokens visuais e extensão `context.palette` |
| `lib/core/theme/app_theme_spec.dart` | Catálogo dos 6 temas, metadados e paletas light/dark |
| `lib/core/theme/app_theme.dart` | Construção do `ThemeData` completo a partir de uma `AppPalette` |
| `lib/core/providers/appearance_providers.dart` | Estado da aparência + persistência em `SharedPreferences` |
| `lib/features/appearance/presentation/appearance_page.dart` | Tela de seleção com prévias visuais reais |
| `lib/app.dart` | Aplica o tema selecionado no `MaterialApp.router` e configura a barra de sistema |
| `lib/main.dart` | Carrega as preferências antes do `runApp` |

### 3.2 Fluxo da troca de tema

```text
Usuário toca em um card
        ↓
AppearanceController.selectTheme(id)
        ↓
estado atualizado imediatamente
        ↓
MaterialApp reconstrói com AppThemeCatalog.byId(id)
        ↓
ThemeData + AppPalette são aplicados com AnimatedTheme
        ↓
preferência salva em SharedPreferences
```

### 3.3 Uso correto nas telas

```dart
final palette = context.palette;

Container(
  color: palette.surface,
  child: Icon(Icons.check, color: palette.primary),
)
```

Para componentes já cobertos pelo tema:

```dart
Theme.of(context).colorScheme.primary
Theme.of(context).textTheme.titleLarge
```

**Não adicionar** cores fixas como `Color(0xFF...)` em telas. Exceções intencionais estão listadas na seção 8.

---

## 4. Paleta e tokens

`AppPalette` expõe:

- `brightness`
- `primary`, `onPrimary`, `primaryHover`, `primaryActive`, `primarySoft`
- `secondary`, `onSecondary`
- `background`, `surface`, `surfaceElevated`, `surfaceSubtle`, `surfaceAlt`, `field`
- `border`, `borderStrong`
- `textPrimary`, `textSecondary`, `textMuted`
- `success`, `successSoft`, `warning`, `warningSoft`
- `danger`, `dangerSoft`, `onDanger`, `info`, `infoSoft`
- `backgroundGradient`, `cardGradient`, `primaryGradient`
- `shadow`
- `systemOverlayStyle` (barra de status/navegação Android)
- `isDark`

Todos os campos participam de `copyWith` e `lerp`, permitindo transições suaves.

---

## 5. Integração no MaterialApp

```dart
final appearance = ref.watch(appearanceProvider);
final spec = appearance.spec;

MaterialApp.router(
  theme: spec.theme(Brightness.light),
  darkTheme: spec.theme(Brightness.dark),
  themeMode: appearance.mode,
  themeAnimationDuration: AppTokens.durationSlow,
  themeAnimationCurve: AppTokens.curveStandard,
  builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: context.palette.systemOverlayStyle,
    child: child ?? const SizedBox.shrink(),
  ),
)
```

### Componentes cobertos pelo `ThemeData`

- AppBar, Drawer, NavigationRail, NavigationBar e BottomNavigationBar
- Cards, divisores, listas e ícones
- Inputs, TextFields, Dropdowns e PopupMenus
- FilledButton, OutlinedButton, TextButton e IconButton
- Diálogos, bottom sheets, snackbars e tooltips
- Chips, badges, switches, checkboxes, rádios e sliders
- Progresso, scrollbar, tab bar e seleção de texto
- Barra de status e navegação Android

---

## 6. Persistência

Chaves utilizadas em `SharedPreferences`:

| Chave | Valores |
|---|---|
| `app_theme_id` | `original`, `blackGold`, `oceanBlue`, `forestGreen`, `purplePremium`, `cleanLight` |
| `theme_mode` | `light`, `dark`, `system` |

Implementação:

- `sharedPreferencesProvider` é injetado no `ProviderScope` raiz.
- `main.dart` carrega as preferências antes do `runApp`, evitando flash de tema.
- `AppearanceController` restaura o tema e o modo de forma síncrona.
- A seleção de um tema aplica o brilho recomendado; o tema Original preserva o modo atual.
- O usuário pode alterar o modo depois pelo toggle em **Configurações** ou pelos chips em **Personalizar aparência**.
- Nenhum dado existente é apagado.

---

## 7. Interface de personalização

**Caminho no app:** menu hambúrguer → **Personalizar aparência**  
**Rota:** `/aparencia`  
**Atalho adicional:** Configurações → Aparência → Personalizar aparência

A tela contém:

- Grid responsivo (1, 2 ou 3 colunas).
- Nome e descrição de cada tema.
- Miniatura real com sidebar, header, card, botão, badge e textos.
- Amostras de cor: primária, secundária, fundo e superfície.
- Indicador “Em uso”.
- Seleção instantânea com feedback tátil.
- Controle Claro / Escuro / Sistema.
- Semântica acessível (`Semantics(selected/button/label)`).
- Áreas de toque ≥ 44 px e suporte a `SafeArea`.

---

## 8. Exceções intencionais de cores fixas

As cores abaixo **não** acompanham o tema por razões funcionais:

| Local | Motivo |
|---|---|
| `pix_dialog.dart` — QR Code | Precisa de fundo branco e módulos pretos para leitura |
| Overlays sobre imagens | Preto/branco para legibilidade sobre fotos do usuário |
| Marketplace | Cores oficiais de OLX, Facebook e Enjoei |
| `public_store_page.dart` | Cor própria da loja continua como destaque de marca |
| Preview da vitrine em Minha loja | Simulação da vitrine pública, já adaptada ao tema |

---

## 9. Acessibilidade e UX

- Contraste mínimo de 4,5:1 para textos e botões nos novos temas.
- Botões com `onPrimary` calculado por tema.
- Tema Preto e Dourado usa texto escuro sobre dourado, preservando legibilidade.
- Transições de tema com 300 ms e curva `easeOutCubic`.
- Barra de status e navegação Android ajustadas automaticamente.
- Layouts responsivos, sem overflow em telas pequenas.
- Estados de seleção claros e acessíveis.

---

## 10. Testes

### Testes automatizados

```powershell
flutter analyze
flutter test
```

Cobertura adicionada:

- Catálogo com 6 temas únicos.
- Registro da `AppPalette` em todos os `ThemeData`.
- Igualdade entre `ColorScheme`, `scaffoldBackgroundColor` e paleta.
- Contraste WCAG dos novos temas.
- Persistência e restauração.
- Preservação do modo no tema Original.
- Renderização dos 6 cards e troca instantânea na tela de aparência.

### Validação no emulador

- AVD: **Pixel_8_Fresh**
- Dispositivo: `emulator-5554`
- Android 12 / API 31
- Build: debug com `APP_ENV=demo`
- Testado: login, dashboard, menu, aparência, os 6 temas, produtos, vendas, fiado, relatório, minha loja, configurações e cadastro.
- Persistência validada por reinício do app.
- Sem registros de `RenderFlex overflow`.

---

## 11. Como adicionar um novo tema

1. Adicione um novo valor em `AppThemeId` (`lib/core/theme/app_theme_spec.dart`).
2. Crie uma nova `AppThemeSpec` com:
   - `id`, `name` e `description`;
   - `preferredBrightness`;
   - paletas `light` e `dark` via helper `_palette`.
3. Inclua a spec em `AppThemeCatalog.all`.
4. A tela de aparência passa a listar o tema automaticamente.
5. Rode `flutter analyze` e `flutter test`.
6. Valide contraste e navegação nas telas principais.

Não é necessário alterar telas individuais: todos os componentes consomem `context.palette` e o `ThemeData` central.

---

## 12. Boas práticas para novos componentes

- Prefira `Theme.of(context)` para textos, ícones e componentes Material.
- Use `context.palette` para cores de marca, superfícies e gradientes.
- Evite `Colors.white`/`Colors.black` como cor de texto ou fundo de componente.
- Não use `AppColors` — a classe foi removida.
- Mantenha contraste adequado em claro e escuro.
- Teste o componente nos temas Clean Light, Preto e Dourado e Original.
- Preserve `const` quando a cor não for dinâmica.

---

## 13. Resultado final

- 6 temas completos com variantes clara/escura.
- Troca instantânea, animada e persistente.
- 299 referências estáticas de cor migradas.
- Cobertura global em telas, diálogos, formulários, gráficos, menus e autenticação.
- `flutter analyze`: sem problemas.
- `flutter test`: 22 testes aprovados.
- Validação visual e funcional realizada no Pixel 8 Fresh.
