# Academy — Deploy

## 1. Banco

No SQL Editor do projeto `tbckigurtfwpgnuhrapr`, aplique na ordem:

1. `supabase/migrations/20261112000000_academy_schema.sql`
2. `supabase/migrations/20261112001000_academy_functions.sql`
3. `supabase/migrations/20261112002000_academy_storage.sql`

Ou via CLI:

```powershell
npx supabase db push --project-ref tbckigurtfwpgnuhrapr
```

Opcional em homologação:

```powershell
# SQL Editor
# execute supabase/seed/academy_demo_seed.sql
```

## 2. Edge Functions

```powershell
npx supabase functions deploy academy-api --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
npx supabase functions deploy academy-video-webhook --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
npx supabase functions deploy academy-video-auth --project-ref tbckigurtfwpgnuhrapr --no-verify-jwt
```

`supabase/config.toml` já define `verify_jwt` para as três funções.

## 3. Secrets

```powershell
npx supabase secrets set `
  APP_ENV=prod `
  PAYMENT_MODE=disabled `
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

Para Bunny:

```powershell
npx supabase secrets set `
  VIDEO_PROVIDER=bunny `
  BUNNY_STREAM_LIBRARY_ID=... `
  BUNNY_STREAM_API_KEY=... `
  BUNNY_STREAM_PULL_ZONE=https://video.seudominio.com `
  BUNNY_STREAM_TOKEN_KEY=... `
  --project-ref tbckigurtfwpgnuhrapr
```

> `PAYMENT_MODE=simulation` é apenas para desenvolvimento/homologação. Com `APP_ENV=prod`, o backend bloqueia simulações. Use `disabled` até integrar Pix/cartão.

## 4. Webhook do provedor

Kinescope → `media.update.status`:

```
https://tbckigurtfwpgnuhrapr.supabase.co/functions/v1/academy-video-webhook
```

Configure usuário/senha do Basic Auth iguais aos secrets `KINESCOPE_WEBHOOK_*`.
Também é possível enviar o header `x-webhook-secret` com `ACADEMY_WEBHOOK_SECRET`.

Bunny envia payload compatível; use o mesmo endpoint com `ACADEMY_WEBHOOK_SECRET`.

## 5. Autorização de playback (Kinescope DRM)

```
https://tbckigurtfwpgnuhrapr.supabase.co/functions/v1/academy-video-auth
```

Configure no Kinescope em **Settings → DRM/Auth** com o Basic Auth `KINESCOPE_AUTH_BASIC_*`.
O endpoint valida o JWT HS256 emitido por `academy-api` (`KINESCOPE_AUTH_SECRET`) e a matrícula do aluno.

## 6. Storage

O bucket `academy-materials` é criado pela migration:

- privado;
- limite de 50 MB;
- PDF, imagens, documentos, planilhas, ZIP e texto;
- escrita apenas para administradores/instrutores autorizados;
- download por URL assinada de 1 hora.

Não altere para público.

## 7. Administrador

```sql
update public.profiles
set is_platform_admin = true
where email = 'seu@email.com';
```

Acesse `/admin/cursos`.

## 8. App Flutter

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Para Web:

```powershell
.\scripts\build_web.ps1
```

Adicione ao `.dart_tool/dart_defines.json` ou `.env` público apenas:

- `SUPABASE_URL`
- `SUPABASE_ANON_KEY`
- `PUBLIC_APP_URL` (usado no QR do certificado)

Nunca adicione tokens de vídeo, `service_role` ou `PAYMENT_MODE` ao app.

## 9. Configuração de URLs no Supabase Auth

Em **Authentication → URL Configuration**:

- Site URL: URL pública do app;
- Redirect URLs: URL pública + `briquepro://reset-password`.

A verificação pública de certificado usa `/certificado/:code` (hash router) e não exige login.

## 10. Checklist de produção

- [ ] Migrations aplicadas.
- [ ] Edge Functions publicadas.
- [ ] Secrets configurados.
- [ ] Webhook testado com vídeo real.
- [ ] `APP_ENV=prod`.
- [ ] Pagamento simulado bloqueado.
- [ ] RLS testada com dois alunos diferentes.
- [ ] Bucket privado.
- [ ] Backup do banco ativo.
- [ ] Limites do provedor monitorados.
- [ ] Certificado verificado pelo QR público.

