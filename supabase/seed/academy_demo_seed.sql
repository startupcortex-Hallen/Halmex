-- Seed opcional da Academy para homologação/desenvolvimento.
-- Não execute em produção com dados reais de alunos.

insert into public.academy_categories (id, name, slug, description, icon, sort_order, active)
values
  ('a1000000-0000-4000-8000-000000000001', 'Comece a vender', 'comece-a-vender', 'Fundamentos para iniciar sua operação de revenda.', 'rocket', 1, true),
  ('a1000000-0000-4000-8000-000000000002', 'Gestão do negócio', 'gestao-do-negocio', 'Estoque, precificação, finanças e atendimento.', 'briefcase', 2, true),
  ('a1000000-0000-4000-8000-000000000003', 'Marketing e vendas', 'marketing-e-vendas', 'Conteúdo, fotografia e anúncios que vendem.', 'megaphone', 3, true)
on conflict (id) do nothing;

insert into public.academy_instructors (id, name, slug, title, bio, avatar_url, active, sort_order)
values (
  'a2000000-0000-4000-8000-000000000001',
  'Equipe HALMEX',
  'equipe-halmex',
  'Especialistas em revenda',
  'Time que ajuda revendedores a comprar melhor, vender com margem e organizar a operação.',
  null,
  true,
  1
)
on conflict (id) do nothing;

insert into public.academy_courses (
  id, category_id, instructor_id, title, slug, subtitle, description, cover_url,
  level, price_cents, is_free, status, featured, workload_minutes, certificate_enabled, published_at
)
values
  (
    'a3000000-0000-4000-8000-000000000001',
    'a1000000-0000-4000-8000-000000000001',
    'a2000000-0000-4000-8000-000000000001',
    'Do zero ao primeiro lucro',
    'do-zero-ao-primeiro-lucro',
    'A base para começar a revender com segurança.',
    'Aprenda a escolher produtos, calcular margem, comprar bem e realizar sua primeira venda com lucro. Um curso gratuito para quem está começando.',
    'https://images.unsplash.com/photo-1516321318423-f06f85e504b3?auto=format&fit=crop&w=1200&q=80',
    'beginner',
    0,
    true,
    'published',
    true,
    45,
    true,
    now()
  ),
  (
    'a3000000-0000-4000-8000-000000000002',
    'a1000000-0000-4000-8000-000000000002',
    'a2000000-0000-4000-8000-000000000001',
    'Gestão de estoque para revenda',
    'gestao-de-estoque-para-revenda',
    'Controle entradas, saídas, custos e capital parado.',
    'Um método prático para organizar o estoque, evitar prejuízo e tomar decisões com base em números reais.',
    'https://images.unsplash.com/photo-1553413077-190dd305871c?auto=format&fit=crop&w=1200&q=80',
    'intermediate',
    9700,
    false,
    'published',
    true,
    90,
    true,
    now()
  ),
  (
    'a3000000-0000-4000-8000-000000000003',
    'a1000000-0000-4000-8000-000000000003',
    'a2000000-0000-4000-8000-000000000001',
    'Fotografia de produtos com celular',
    'fotografia-de-produtos-com-celular',
    'Fotos melhores, anúncios mais atrativos e mais vendas.',
    'Use apenas o celular para produzir fotos limpas, iluminadas e prontas para marketplaces.',
    'https://images.unsplash.com/photo-1516035069371-29a1b244cc32?auto=format&fit=crop&w=1200&q=80',
    'beginner',
    0,
    true,
    'published',
    false,
    35,
    true,
    now()
  )
on conflict (id) do nothing;

insert into public.academy_modules (id, course_id, title, description, sort_order)
values
  ('a4000000-0000-4000-8000-000000000001', 'a3000000-0000-4000-8000-000000000001', 'Primeiros passos', 'Entenda o mercado e escolha seu produto.', 1),
  ('a4000000-0000-4000-8000-000000000002', 'a3000000-0000-4000-8000-000000000001', 'Primeira venda', 'Compre, precifique e venda.', 2),
  ('a4000000-0000-4000-8000-000000000003', 'a3000000-0000-4000-8000-000000000002', 'Controle de estoque', 'Organize o que entra e o que sai.', 1),
  ('a4000000-0000-4000-8000-000000000004', 'a3000000-0000-4000-8000-000000000002', 'Indicadores', 'Números que mostram onde está o lucro.', 2),
  ('a4000000-0000-4000-8000-000000000005', 'a3000000-0000-4000-8000-000000000003', 'Luz e enquadramento', 'A base de uma foto de produto.', 1)
on conflict (id) do nothing;

insert into public.academy_lessons (id, module_id, course_id, title, description, sort_order, duration_seconds, is_free_preview, is_published)
values
  ('a5000000-0000-4000-8000-000000000001', 'a4000000-0000-4000-8000-000000000001', 'a3000000-0000-4000-8000-000000000001', 'Boas-vindas ao curso', 'O que você vai aprender e como aproveitar melhor as aulas.', 1, 210, true, true),
  ('a5000000-0000-4000-8000-000000000002', 'a4000000-0000-4000-8000-000000000001', 'a3000000-0000-4000-8000-000000000001', 'Como escolher seu primeiro produto', 'Critérios para escolher um item com boa demanda e margem.', 2, 480, false, true),
  ('a5000000-0000-4000-8000-000000000003', 'a4000000-0000-4000-8000-000000000002', 'a3000000-0000-4000-8000-000000000001', 'Calculando lucro de verdade', 'Custos, taxas e margem líquida sem erro.', 1, 540, false, true),
  ('a5000000-0000-4000-8000-000000000004', 'a4000000-0000-4000-8000-000000000002', 'a3000000-0000-4000-8000-000000000001', 'Fechando a primeira venda', 'Atendimento, negociação e pós-venda.', 2, 450, false, true),
  ('a5000000-0000-4000-8000-000000000005', 'a4000000-0000-4000-8000-000000000003', 'a3000000-0000-4000-8000-000000000002', 'Planilha de estoque na prática', 'Como registrar entradas, saídas e custos.', 1, 600, true, true),
  ('a5000000-0000-4000-8000-000000000006', 'a4000000-0000-4000-8000-000000000003', 'a3000000-0000-4000-8000-000000000002', 'Giro e capital parado', 'Identifique produtos que travam seu dinheiro.', 2, 630, false, true),
  ('a5000000-0000-4000-8000-000000000007', 'a4000000-0000-4000-8000-000000000004', 'a3000000-0000-4000-8000-000000000002', 'Margem, markdown e ruptura', 'Indicadores para decisões rápidas.', 1, 570, false, true),
  ('a5000000-0000-4000-8000-000000000008', 'a4000000-0000-4000-8000-000000000005', 'a3000000-0000-4000-8000-000000000003', 'Luz natural x artificial', 'Monte um cenário simples com o que você tem.', 1, 420, true, true),
  ('a5000000-0000-4000-8000-000000000009', 'a4000000-0000-4000-8000-000000000005', 'a3000000-0000-4000-8000-000000000003', 'Fotos que convertem nos marketplaces', 'Ângulos, fundo e detalhes que o comprador procura.', 2, 510, false, true)
on conflict (id) do nothing;

insert into public.academy_video_assets (id, course_id, lesson_id, provider, provider_video_id, status, thumbnail_url, duration_seconds, metadata)
values
  ('a6000000-0000-4000-8000-000000000001', 'a3000000-0000-4000-8000-000000000001', 'a5000000-0000-4000-8000-000000000001', 'external', 'demo-welcome', 'ready', null, 210,
    '{"playback_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4","mp4_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4"}'::jsonb),
  ('a6000000-0000-4000-8000-000000000002', 'a3000000-0000-4000-8000-000000000002', 'a5000000-0000-4000-8000-000000000005', 'external', 'demo-inventory', 'ready', null, 600,
    '{"playback_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4","mp4_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4"}'::jsonb),
  ('a6000000-0000-4000-8000-000000000003', 'a3000000-0000-4000-8000-000000000001', 'a5000000-0000-4000-8000-000000000002', 'external', 'demo-lesson-2', 'ready', null, 480,
    '{"playback_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4","mp4_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4"}'::jsonb),
  ('a6000000-0000-4000-8000-000000000004', 'a3000000-0000-4000-8000-000000000001', 'a5000000-0000-4000-8000-000000000003', 'external', 'demo-lesson-3', 'ready', null, 540,
    '{"playback_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4","mp4_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4"}'::jsonb),
  ('a6000000-0000-4000-8000-000000000005', 'a3000000-0000-4000-8000-000000000001', 'a5000000-0000-4000-8000-000000000004', 'external', 'demo-lesson-4', 'ready', null, 450,
    '{"playback_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerMeltdowns.mp4","mp4_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerMeltdowns.mp4"}'::jsonb),
  ('a6000000-0000-4000-8000-000000000006', 'a3000000-0000-4000-8000-000000000002', 'a5000000-0000-4000-8000-000000000006', 'external', 'demo-lesson-6', 'ready', null, 630,
    '{"playback_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/Sintel.mp4","mp4_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/Sintel.mp4"}'::jsonb),
  ('a6000000-0000-4000-8000-000000000007', 'a3000000-0000-4000-8000-000000000002', 'a5000000-0000-4000-8000-000000000007', 'external', 'demo-lesson-7', 'ready', null, 570,
    '{"playback_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/SubaruOutbackOnStreetAndDirt.mp4","mp4_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/SubaruOutbackOnStreetAndDirt.mp4"}'::jsonb),
  ('a6000000-0000-4000-8000-000000000008', 'a3000000-0000-4000-8000-000000000003', 'a5000000-0000-4000-8000-000000000008', 'external', 'demo-lesson-8', 'ready', null, 420,
    '{"playback_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4","mp4_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4"}'::jsonb),
  ('a6000000-0000-4000-8000-000000000009', 'a3000000-0000-4000-8000-000000000003', 'a5000000-0000-4000-8000-000000000009', 'external', 'demo-lesson-9', 'ready', null, 510,
    '{"playback_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/VolkswagenGTIReview.mp4","mp4_url":"https://storage.googleapis.com/gtv-videos-bucket/sample/VolkswagenGTIReview.mp4"}'::jsonb)
on conflict (id) do nothing;

insert into public.academy_lesson_materials (id, lesson_id, title, description, kind, url, sort_order)
values
  ('a7000000-0000-4000-8000-000000000001', 'a5000000-0000-4000-8000-000000000003', 'Planilha de precificação', 'Copie e adapte para os seus produtos.', 'link', 'https://docs.google.com/spreadsheets/', 1),
  ('a7000000-0000-4000-8000-000000000002', 'a5000000-0000-4000-8000-000000000005', 'Checklist de estoque', 'Rotina semanal de conferência.', 'link', 'https://docs.google.com/document/', 1)
on conflict (id) do nothing;

insert into public.academy_quizzes (id, course_id, lesson_id, title, description, passing_score, max_attempts, active, sort_order)
values
  ('a8000000-0000-4000-8000-000000000001', 'a3000000-0000-4000-8000-000000000001', 'a5000000-0000-4000-8000-000000000003', 'Quiz de precificação', 'Confira se você entendeu como calcular o lucro.', 70, 0, true, 1)
on conflict (id) do nothing;

insert into public.academy_quiz_questions (id, quiz_id, prompt, explanation, points, sort_order)
values
  ('a9000000-0000-4000-8000-000000000001', 'a8000000-0000-4000-8000-000000000001', 'Qual conta mostra o lucro líquido de uma venda?', 'Lucro líquido = preço de venda menos custos, taxas e despesas da venda.', 1, 1),
  ('a9000000-0000-4000-8000-000000000002', 'a8000000-0000-4000-8000-000000000001', 'Margem parada no estoque significa...', 'Capital parado é dinheiro investido em produto que não gira.', 1, 2)
on conflict (id) do nothing;

insert into public.academy_quiz_options (id, question_id, label, is_correct, sort_order)
values
  ('aa000000-0000-4000-8000-000000000001', 'a9000000-0000-4000-8000-000000000001', 'Preço de venda menos todos os custos e taxas', true, 1),
  ('aa000000-0000-4000-8000-000000000002', 'a9000000-0000-4000-8000-000000000001', 'Apenas preço de venda', false, 2),
  ('aa000000-0000-4000-8000-000000000003', 'a9000000-0000-4000-8000-000000000001', 'Custo do produto dividido por dois', false, 3),
  ('aa000000-0000-4000-8000-000000000004', 'a9000000-0000-4000-8000-000000000002', 'Dinheiro investido em itens que não vendem', true, 1),
  ('aa000000-0000-4000-8000-000000000005', 'a9000000-0000-4000-8000-000000000002', 'Lucro já recebido', false, 2)
on conflict (id) do nothing;
