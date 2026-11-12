# Academy — Banco de dados

## Migrations

Aplique em ordem no projeto Supabase existente (`tbckigurtfwpgnuhrapr`):

1. `supabase/migrations/20261112000000_academy_schema.sql`
2. `supabase/migrations/20261112001000_academy_functions.sql`
3. `supabase/migrations/20261112002000_academy_storage.sql`

Seed opcional de homologação:

```sql
-- Execute no SQL Editor depois das migrations.
-- Conteúdo: 3 categorias, 3 cursos, módulos, aulas, materiais, vídeos demo e 1 quiz.
\i supabase/seed/academy_demo_seed.sql
```

> O seed cria dados públicos de demonstração. Não execute em produção com dados reais.

## Tabelas

| Tabela | Papel |
| --- | --- |
| `academy_categories` | Categorias do catálogo |
| `academy_instructors` | Instrutores e vínculo opcional com `auth.users` |
| `academy_courses` | Curso, preço, status, carga horária e destaque |
| `academy_modules` | Módulos ordenáveis por curso |
| `academy_lessons` | Aulas, duração, prévia gratuita e publicação |
| `academy_lesson_materials` | Materiais complementares (link, PDF ou arquivo privado) |
| `academy_video_assets` | Metadados do vídeo no provedor (nunca o binário) |
| `academy_orders` | Pedidos de teste e pedidos futuros (Pix/cartão) |
| `academy_enrollments` | Matrícula do aluno, origem, progresso e status |
| `academy_lesson_progress` | Posição, tempo assistido e conclusão por aula |
| `academy_reviews` | Avaliações moderadas por curso |
| `academy_favorites` | Favoritos do aluno |
| `academy_quizzes` | Questionários por curso/aula |
| `academy_quiz_questions` | Perguntas, pontos e explicação |
| `academy_quiz_options` | Alternativas e resposta correta |
| `academy_quiz_attempts` | Tentativas e notas |
| `academy_certificates` | Certificados emitidos e revogação |
| `academy_audit_logs` | Auditoria das operações administrativas |

## Relacionamentos principais

```
academy_categories 1─N academy_courses
academy_instructors 1─N academy_courses
academy_courses 1─N academy_modules 1─N academy_lessons
academy_lessons 1─N academy_lesson_materials
academy_lessons 1─1 academy_video_assets (ativo)
academy_courses 1─N academy_enrollments N─1 auth.users
academy_enrollments 1─N academy_lesson_progress
academy_courses 1─N academy_quizzes 1─N academy_quiz_questions 1─N academy_quiz_options
academy_enrollments 1─1 academy_certificates
```

## Regras de integridade

- UUIDs em todas as tabelas.
- `academy_courses.slug` único.
- `academy_enrollments (user_id, course_id)` único — impede matrícula duplicada.
- `academy_lesson_progress (enrollment_id, lesson_id)` único.
- `academy_reviews (course_id, user_id)` único.
- `academy_quiz_attempts` guarda apenas as alternativas escolhidas, nunca o gabarito.
- `academy_certificates.code` único.
- Cursos são **arquivados/excluídos logicamente** (`deleted_at` + `status=archived`), preservando pedidos e certificados.
- Um vídeo ativo por aula por meio de índice parcial `ux_academy_video_lesson_active`.
- `updated_at` automático via trigger `set_updated_at`.

## RPCs

| Função | Uso |
| --- | --- |
| `academy_catalog(...)` | Catálogo publicado com busca, categoria, preço, nível e destaque |
| `academy_course_detail(slug)` | Curso, currículo sanitizado, avaliações, quiz, matrícula e acesso |
| `academy_my_courses()` | Cursos do aluno com progresso, próxima aula e certificado |
| `academy_my_certificates()` | Certificados válidos do aluno |
| `academy_verify_certificate(code)` | Verificação pública sem dados sensíveis |
| `academy_record_progress(...)` | Atualiza posição e recalcula progresso no banco |
| `academy_toggle_favorite(course_id)` | Favoritar/desfavoritar |
| `academy_quiz(quiz_id)` | Quiz sanitizado, sem resposta correta |
| `academy_is_admin()` | Administrador da plataforma |
| `academy_manages_course(course_id)` | Admin ou instrutor autorizado |
| `academy_has_course_access(course_id)` | Matrícula ativa ou admin |

## Índices principais

- Catálogo: `status + deleted_at`, `featured + status`, `category_id`, `instructor_id`, `lower(title)`.
- Currículo: `course_id + sort_order`, `module_id + sort_order`.
- Aluno: `user_id + updated_at`, `course_id + status`, `enrollment_id`.
- Vídeos: status e aula ativa.
- Comercial: pedidos por usuário/curso/status, certificados por usuário/código.
- Auditoria: `created_at desc`.

## Observações de migração

- Nenhuma tabela existente foi substituída; `profiles`, `stores`, `plans`, `subscriptions` e `audit_logs` permanecem intactos.
- A Academy usa `profiles` para nome/e-mail e `auth.users` para identidade.
- O bucket `academy-materials` é privado, com limite de 50 MB e tipos de arquivo permitidos.
- Vídeos grandes nunca são gravados no Supabase Storage.
