# Academy — Segurança

## Princípios

- O cliente nunca define preço, status de pagamento, matrícula ou gabarito.
- Toda operação privilegiada passa por Edge Function com `service_role` apenas no servidor.
- `service_role` não é exposta ao Flutter.
- RLS está ativa em todas as tabelas da Academy.
- Vídeos são acessados por URL temporária/assinada após validação de matrícula.

## RLS por tabela

| Tabela | Leitura | Escrita |
| --- | --- | --- |
| `academy_categories` | ativas ou admin | admin |
| `academy_instructors` | ativos, próprio instrutor ou admin | admin; instrutor atualiza o próprio perfil |
| `academy_courses` | publicados ou gestor do curso/admin | admin cria; admin/instrutor autorizado edita; admin exclui |
| `academy_modules` | gestor do curso | gestor do curso |
| `academy_lessons` | gestor do curso | gestor do curso |
| `academy_lesson_materials` | gestor do curso | gestor do curso |
| `academy_video_assets` | gestor do curso | gestor do curso |
| `academy_orders` | próprio aluno ou admin | somente backend |
| `academy_enrollments` | próprio aluno, admin ou instrutor do curso | somente backend |
| `academy_lesson_progress` | próprio aluno ou instrutor do curso | somente RPC `academy_record_progress` |
| `academy_reviews` | publicadas, próprias ou gestor | autor (com matrícula) e moderador |
| `academy_favorites` | próprio usuário | próprio usuário |
| `academy_quizzes` | gestor do curso | gestor do curso |
| `academy_quiz_questions` | gestor do curso | gestor do curso |
| `academy_quiz_options` | gestor do curso | gestor do curso |
| `academy_quiz_attempts` | próprio aluno, admin ou instrutor | somente Edge Function |
| `academy_certificates` | próprio aluno, admin ou instrutor | somente Edge Function |
| `academy_audit_logs` | admin | somente backend |

## Garantias implementadas

### Matrícula
- Não há policy de `INSERT` em `academy_enrollments`.
- `course.checkout` valida curso publicado e preço no banco.
- A matrícula é criada com `service_role` e auditada.
- A unique `(user_id, course_id)` evita duplicidade e corrida.

### Cursos pagos
- `academy_has_course_access` exige matrícula `active/completed` e não expirada.
- Aulas apenas com `is_free_preview=true` podem ser vistas sem matrícula.
- O player chama `video.playback`, que revalida o acesso no servidor.

### Pagamento simulado
- `PAYMENT_MODE` deve ser `simulation`.
- Se `APP_ENV`/`ENVIRONMENT` for `prod` ou `production`, o backend recusa a simulação.
- O pedido é criado como `paid` com `provider=simulation` e `checkout_payload.demo=true`.
- A interface exibe claramente “Pagamento simulado”.

### Vídeos
- Credenciais dos provedores ficam em secrets das Edge Functions.
- O upload é negociado pelo backend e enviado direto ao provedor.
- O bucket do Supabase não recebe vídeos grandes.
- Webhook valida Basic Auth/segredo configurado.
- `academy-video-auth` valida JWT HS256 de curta duração e a matrícula para autorização de DRM/playback Kinescope.

### Questionários
- O aluno não tem `SELECT` nas tabelas de perguntas/opções.
- `academy_quiz` devolve apenas pergunta e alternativas, sem `is_correct` e sem explicação.
- A correção ocorre em `quiz.submit` com `service_role`.
- A resposta devolve acertos por questão e explicação, nunca o ID da alternativa correta.

### Certificados
- Não há policy de escrita em `academy_certificates`.
- A emissão exige 100% das aulas publicadas concluídas.
- O código é aleatório e gerado no backend.
- A verificação pública retorna apenas nome, curso, carga horária, data e validade.
- Administradores podem revogar e restaurar certificados com auditoria.

### Auditoria
- Operações de admin registram `academy_audit_logs` com ator, ação, entidade, antes/depois, IP e user-agent.
- O painel exibe as ações recentes.

## Edge Functions

| Função | JWT | Papel |
| --- | --- | --- |
| `academy-api` | gateway não; validação interna por ação | checkout, quiz, certificado, playback, materiais e CRUD admin. A verificação pública de certificado é anônima; todas as demais ações exigem usuário/admin. |
| `academy-video-webhook` | não | receber status do provedor com segredo/Basic Auth |
| `academy-video-auth` | não | autorização de playback DRM chamada pelo provedor |

## Checklist de produção

- [ ] Aplicar as 3 migrations.
- [ ] Publicar as 3 Edge Functions.
- [ ] Configurar secrets de vídeo e webhook.
- [ ] Configurar `APP_ENV=prod`.
- [ ] Definir `PAYMENT_MODE` diferente de `simulation` ou desabilitar o checkout pago.
- [ ] Confirmar RLS ativa em todas as tabelas.
- [ ] Testar acesso cruzado entre dois alunos.
- [ ] Testar curso pago sem matrícula.
- [ ] Testar certificado revogado.
- [ ] Testar download de material sem matrícula.
- [ ] Nunca commitar `.env` ou chaves.

