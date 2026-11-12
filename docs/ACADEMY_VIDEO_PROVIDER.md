# Academy — Provedor de vídeo

## Avaliação de provedores (documentação oficial, novembro/2026)

| Provedor | Início gratuito | Limites/planos publicados | Observações |
| --- | --- | --- | --- |
| **Kinescope** | Plano Free “free forever”, sem cartão | 100 min de armazenamento, 200 GB de tráfego/mês, 20 min de live HD, 2 membros. Super a partir de €10/mês + pay-as-you-go (tráfego €0,03/GB, storage €0,03/GB, processamento €0,01/min) | Player próprio, HLS/DASH, API REST, webhooks e autorização por backend. DRM Widevine/FairPlay nos planos pagos. |
| **Mux** | 100 mil minutos de delivery grátis/mês + US$ 20 de crédito mensal | Input 1080p basic grátis; storage US$ 0,003/min/mês; delivery US$ 0,001/min após os 100 mil minutos grátis | Excelente API e player, mas o custo cresce com biblioteca e entrega. Não é “grátis para sempre”. |
| **Bunny Stream** | Teste de 14 dias, sem cartão | Mínimo de US$ 1/mês; encoding grátis; storage a partir de US$ 0,01/GB; CDN a partir de US$ 0,005/GB; player incluído | Melhor custo para escalar e URLs HLS com token/expiração. |
| **Panda Video** | Teste de 14 dias com 100 GB de banda | Bronze R$ 97,90/mês (200 GB storage, 500 GB banda); Silver R$ 197,90; Gold R$ 497,90 | Forte para infoprodutores brasileiros, DRM/marca d'água e suporte em português. Sem plano gratuito permanente. |

> Preços e limites mudam. Confirme nas páginas oficiais antes de contratar:
> - https://kinescope.io/pricing
> - https://www.mux.com/pricing
> - https://bunny.net/pricing/stream/
> - https://pandavideo.com.br/planos

## Decisão

**Provedor inicial: Kinescope**, porque é o único com plano gratuito permanente (100 min/200 GB) e API/player suficientes para lançar a Academy sem custo inicial.

**Evolução recomendada: Bunny Stream** quando precisar de URLs HLS assinadas com expiração no plano gratuito, ou quando o volume justificar o custo por GB. A arquitetura já suporta a troca por secret, sem alterar o Flutter.

Mux e Panda ficam mapeados no adaptador (`_shared/video_providers.ts`) para evolução, mas não são habilitados nesta versão para evitar cobrança/limites inesperados.

## Arquitetura desacoplada

```
academy_video_assets
  provider           -> kinescope | bunny | mux | panda | external
  provider_video_id  -> ID no provedor
  status             -> pending | uploading | processing | ready | failed | deleted
  thumbnail_url
  duration_seconds
  metadata           -> dados não sensíveis do provedor
```

Interface TypeScript (`_shared/video_providers.ts`):

- `createUpload`
- `getVideo`
- `getPlayback`
- `deleteVideo`

O Flutter só conhece o ticket de upload e a URL de playback. Nunca recebe `KINESCOPE_API_TOKEN`, `BUNNY_STREAM_API_KEY` ou `service_role`.

## Configuração Kinescope

Secrets das Edge Functions:

```powershell
npx supabase secrets set `
  VIDEO_PROVIDER=kinescope `
  KINESCOPE_API_TOKEN=... `
  KINESCOPE_PROJECT_ID=... `
  KINESCOPE_AUTH_SECRET=... `
  KINESCOPE_AUTH_BASIC_USER=... `
  KINESCOPE_AUTH_BASIC_PASSWORD=... `
  KINESCOPE_WEBHOOK_USER=... `
  KINESCOPE_WEBHOOK_PASSWORD=... `
  ACADEMY_WEBHOOK_SECRET=... `
  --project-ref tbckigurtfwpgnuhrapr
```

No painel Kinescope:

1. Crie um projeto para a Academy.
2. Gere um API token.
3. Configure o webhook `media.update.status` para:
   `https://tbckigurtfwpgnuhrapr.supabase.co/functions/v1/academy-video-webhook`
   com usuário/senha iguais aos secrets `KINESCOPE_WEBHOOK_*`.
4. Opcional (DRM/player embed): configure o backend de autorização:
   `https://tbckigurtfwpgnuhrapr.supabase.co/functions/v1/academy-video-auth`
   com Basic Auth `KINESCOPE_AUTH_BASIC_*`.
5. Restrinja domínios no painel para o domínio do app.

### Limitações do plano Free

- Não inclui DRM.
- Para URLs realmente expiráveis e protegidas por token, use Bunny Stream ou um plano pago.
- No plano Free, a proteção efetiva é: curso/matrícula validados no backend, URLs entregues somente após autorização, domínios restritos e player embed com `drmauthtoken` quando o DRM estiver habilitado.

## Configuração Bunny Stream

```powershell
npx supabase secrets set `
  VIDEO_PROVIDER=bunny `
  BUNNY_STREAM_LIBRARY_ID=... `
  BUNNY_STREAM_API_KEY=... `
  BUNNY_STREAM_PULL_ZONE=https://video.seudominio.com `
  BUNNY_STREAM_TOKEN_KEY=... `
  --project-ref tbckigurtfwpgnuhrapr
```

- O Bunny gera HLS e MP4 com `token` e `expires` assinados.
- O upload usa TUS direto do app para o Bunny, com assinatura de curta duração gerada no backend.
- A troca de Kinescope para Bunny não exige mudança no Flutter.

## Fluxo de upload

1. Admin seleciona a aula e o arquivo.
2. `POST academy-api { action: "admin.video.create_upload" }`.
3. Backend cria o vídeo no provedor e a linha em `academy_video_assets`.
4. App envia o arquivo direto ao provedor:
   - Kinescope: `POST` binário no endpoint retornado;
   - Bunny: `PATCH` TUS com assinatura.
5. App chama `admin.video.refresh`.
6. Webhook atualiza status/duração/thumbnail.
7. `video.playback` libera a reprodução somente com acesso válido.

## Exclusão

- `admin.video.delete` remove no provedor e marca `status=deleted`.
- O índice parcial permite enviar um novo vídeo para a mesma aula.
- Assets externos (seed) apenas mudam de status.

## Player

- HLS no mobile; MP4 fallback no Web (Chrome não reproduz HLS nativamente).
- Player customizado com play/pause, tela cheia, velocidade, retomada, próxima/anterior, buffering e materiais.
- O player de tela cheia usa `SystemChrome` e retorna a posição ao sair.
