# Academy — Painel administrativo

## Acesso

- Rota: `/admin/cursos`
- Atalho no menu lateral (seção Administração) e no botão “Academia” do Painel admin.
- Exclusivo para `profiles.is_platform_admin = true`.
- O CRUD usa a Edge Function `academy-api`; o Flutter nunca recebe `service_role`.

## Abas

### Visão geral
Indicadores:
- cursos publicados/total;
- alunos únicos;
- matrículas ativas/concluídas;
- receita simulada total e dos últimos 30 dias;
- taxa de conclusão;
- certificados;
- avaliações e pendências;
- vídeos em processamento/falha;
- instrutores e categorias;
- matrículas recentes, cursos mais procurados e auditoria recente.

### Cursos
CRUD completo:
- criar/editar;
- slug automático;
- categoria, instrutor, nível, idioma;
- preço, gratuito, carga horária e certificado;
- destaque;
- status `draft`, `published`, `archived`;
- publicar/despublicar/arquivar;
- excluir logicamente (`deleted_at`);
- abrir “Conteúdo” para gerenciar módulos/aulas/materiais/vídeos.

### Categorias
Nome, slug, descrição, ícone, ordem e ativação. Exclusão disponível.

### Instrutores
Nome, slug, cargo, bio, avatar, e-mail, vínculo opcional com `auth.users`, ativação e ordem.

### Conteúdo
Selecione um curso e gerencie:
- módulos (criar, editar, excluir, reordenar);
- aulas (criar, editar, excluir, reordenar, publicar, prévia gratuita, duração);
- materiais (link externo ou caminho no bucket privado `academy-materials`);
- vídeo da aula (upload direto ao provedor, atualizar status);
- abrir configuração de perguntas pelo menu Questionários.

### Matrículas
- Lista aluno, curso, status, progresso e origem.
- Criar matrícula manual por e-mail de aluno cadastrado.
- Alterar status: ativa, concluída, cancelada, expirada.
- Excluir matrícula.
- Exportar CSV.

### Questionários
- CRUD de questionários por curso/aula.
- Nota mínima, máximo de tentativas, ativação e ordem.
- Editor de perguntas e opções com:
  - pergunta, explicação e pontos;
  - alternativas;
  - uma resposta correta por pergunta;
  - inclusão/exclusão.
- As respostas corretas não são enviadas ao aluno antes do envio.

### Certificados
- Lista código, aluno, curso, carga horária, data e status.
- Revogar/restaurar com auditoria.
- Excluir (uso administrativo).
- Exportar CSV.

### Avaliações
- Lista curso, aluno, nota, comentário e status.
- Publicar, ocultar e excluir.

### Vídeos
- Lista provedor, status, duração e aula/curso.
- Atualizar status manualmente (polling do provedor).
- Excluir no provedor.
- Enviar vídeo escolhendo a aula.

## Reordenação

Módulos, aulas, materiais, perguntas e opções têm setas “subir/descer”. O backend troca `sort_order` com o registro vizinho no mesmo pai.

## Auditoria

Cada criação, edição, exclusão, publicação, reordenação, matrícula, moderação e ação de vídeo grava `academy_audit_logs` com:
- ator;
- ação;
- entidade;
- antes/depois;
- IP e user-agent quando disponíveis.

## Boas práticas

- Crie as categorias/instrutores antes dos cursos.
- Use `draft` durante a montagem e publique apenas quando houver ao menos uma aula com vídeo pronto.
- Faça upload de vídeos no provedor e aguarde `ready` antes de divulgar o curso.
- Use prévia gratuita para aulas de demonstração.
- Revise avaliações pendentes antes de publicá-las.
