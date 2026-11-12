# Academy — Arquitetura

## Visão geral

A Academy é um módulo real do HALMEX, integrado ao mesmo app Flutter, ao mesmo projeto Supabase e ao sistema global de temas. Não existe `ThemeData` paralelo: todas as telas usam `AppPalette`, `ColorScheme` e os componentes de `lib/shared/widgets`.

```
Flutter (features/academy)
  ├─ catálogo, detalhes, meus cursos, player, checkout, certificados
  ├─ painel administrativo (/admin/cursos)
  └─ providers Riverpod + repositório abstrato
          │
          ├── SupabaseAcademyRepository (produção)
          └── DemoAcademyRepository (modo demonstração)

Supabase
  ├─ migrations: academy_schema + academy_functions + academy_storage
  ├─ RPCs SECURITY DEFINER sanitizadas
  ├─ RLS em todas as tabelas
  ├─ Edge Function academy-api (aluno + operações privilegiadas)
  ├─ Edge Function academy-video-webhook (status do provedor)
  └─ Edge Function academy-video-auth (autorização DRM/playback Kinescope)
          │
          └── Provedor de vídeo desacoplado
                kinescope | bunny | mux* | panda* | external
                (* mapeados, não habilitados nesta versão)
```

## Camadas Flutter

| Camada | Arquivo |
| --- | --- |
| Modelos | `lib/core/models/academy.dart` |
| Contrato de dados | `lib/core/repositories/academy_repository.dart` |
| Implementação real | `lib/core/repositories/supabase_academy_repository.dart` |
| Modo demo | `lib/core/repositories/demo_academy_repository.dart` |
| Providers | `lib/core/providers/academy_providers.dart` |
| Páginas do aluno | `lib/features/academy/presentation/` |
| Painel administrativo | `lib/features/academy/presentation/academy_admin_page.dart` |
| Rotas | `lib/core/router/app_router.dart` |
| Menu | `lib/features/shell/presentation/app_sidebar.dart` |

## Rotas

| Rota | Tela |
| --- | --- |
| `/cursos` | Home da Academy |
| `/cursos/catalogo` | Catálogo com busca/filtros |
| `/cursos/curso/:slug` | Detalhes do curso |
| `/cursos/curso/:slug/checkout` | Checkout simulado |
| `/cursos/:slug/player?lesson=...` | Player e área da aula |
| `/cursos/meus` | Meus cursos e progresso |
| `/cursos/certificados` | Certificados do aluno |
| `/certificado/:code` | Verificação pública (sem login) |
| `/admin/cursos` | Administração de cursos |

## Fluxo de matrícula

1. O aluno escolhe o curso.
2. Curso gratuito: `academy-api → course.checkout` cria a matrícula com `source=free`.
3. Curso pago:
   - o app abre o checkout de demonstração;
   - o botão chama `course.checkout`;
   - o backend **relê o preço no banco** e valida `PAYMENT_MODE`/`APP_ENV`;
   - cria `academy_orders` com status `paid` e `payment_mode=simulation`;
   - cria `academy_enrollments` no backend;
   - devolve pedido, matrícula e a flag `demo`.
4. O cliente nunca envia preço, status de pagamento ou matrícula.
5. Em produção, `PAYMENT_MODE=simulation` é bloqueado pelo backend.

## Fluxo de vídeo

1. O admin escolhe uma aula e um arquivo.
2. `admin.video.create_upload` cria o vídeo no provedor e um registro `academy_video_assets` com status `uploading`.
3. O app envia o arquivo **direto ao provedor** (Kinescope binário ou Bunny TUS), sem passar pelo Storage do Supabase.
4. O webhook do provedor atualiza status, duração, thumbnail e erros.
5. Ao assistir, `video.playback` valida matrícula/curso publicado e devolve HLS/MP4 temporário ou URL assinada.
6. O player salva posição a cada 10 segundos e marca a aula como concluída ao finalizar.

## Progresso e certificados

- `academy_record_progress` valida matrícula ativa e recalcula o percentual no banco.
- O certificado só é emitido por `certificate.issue` após todas as aulas publicadas estarem concluídas.
- O código `ACD-XXXX-XXXX` é gerado no backend e pode ser verificado publicamente em `/certificado/:code`.

## Temas

Todas as telas herdam os seis temas globais existentes:

- Original;
- Preto e Dourado;
- Ocean Blue;
- Forest Green;
- Purple Premium;
- Clean Light.

Não há cores hardcoded de identidade no módulo. Os estados de sucesso/erro/aviso usam `AppPalette.success`, `danger`, `warning` e `info`.
