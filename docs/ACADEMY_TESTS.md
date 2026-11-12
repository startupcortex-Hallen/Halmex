# Academy — Testes

## Comandos obrigatórios

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

## Testes automatizados existentes

### `test/academy_test.dart`

- Parsing de catálogo, curso, módulos, aulas e progresso.
- Formatação de carga horária/duração.
- Repositório demo:
  - catálogo com 3 cursos;
  - filtro de gratuitos;
  - matrícula gratuita;
  - conclusão de todas as aulas;
  - progresso 100%;
  - emissão e verificação de certificado.
- Curso pago usando checkout simulado (`payment_mode=simulation`).
- Quiz sem exposição do gabarito antes do envio e correção 100%.
- Cards e certificado renderizados nos 6 temas globais sem exceção.
- Link público de verificação de certificado.

### Testes de tema existentes

`test/app_theme_test.dart` e `test/appearance_page_test.dart` continuam cobrindo:

- catálogo de temas;
- `AppPalette` no `ThemeData`;
- contraste;
- persistência;
- troca instantânea.

## Matriz manual recomendada

### CRUD administrativo
- [ ] Criar categoria.
- [ ] Criar instrutor.
- [ ] Criar curso em rascunho.
- [ ] Criar módulo e duas aulas.
- [ ] Reordenar módulos/aulas.
- [ ] Criar material com link externo.
- [ ] Criar material no bucket privado e abrir por URL assinada.
- [ ] Publicar curso.
- [ ] Despublicar e confirmar que o catálogo oculta.
- [ ] Arquivar.
- [ ] Excluir logicamente.
- [ ] Ver ações em Auditoria.

### Vídeo
- [ ] Fazer upload de vídeo pequeno.
- [ ] Confirmar `uploading/processing`.
- [ ] Confirmar webhook/polling mudando para `ready`.
- [ ] Confirmar duração e thumbnail.
- [ ] Reproduzir no player.
- [ ] Excluir vídeo no admin e confirmar remoção no provedor.

### Aluno
- [ ] Curso gratuito: matrícula e acesso imediato.
- [ ] Curso pago: checkout simulado, pedido de teste e liberação.
- [ ] Curso pago sem matrícula: aulas bloqueadas e playback negado.
- [ ] Prévia gratuita sem matrícula.
- [ ] Play/pause, tela cheia, velocidade e retomada.
- [ ] Próxima/anterior.
- [ ] Progresso salvo ao sair e voltar.
- [ ] Conclusão de 100% e certificado.
- [ ] Verificação pública do certificado por código.
- [ ] Certificado revogado retorna inválido.
- [ ] Favoritos no catálogo.

### RLS
Com dois usuários distintos:

```sql
-- Usuário A não deve ver progresso/matrículas do usuário B
select * from public.academy_lesson_progress;
select * from public.academy_enrollments;
```

- [ ] Usuário sem matrícula não consegue inserir em `academy_enrollments`.
- [ ] Usuário não consegue ler `academy_quiz_options` diretamente.
- [ ] Usuário não consegue inserir certificado.
- [ ] Instrutor só vê cursos/alunos autorizados.
- [ ] Admin acessa tudo via Edge Function.

### Checkout e segurança
- [ ] Alterar `price_cents` no cliente não altera o valor do pedido.
- [ ] Repetir checkout não duplica matrícula.
- [ ] `PAYMENT_MODE` diferente de `simulation` bloqueia curso pago.
- [ ] `APP_ENV=prod` bloqueia simulação.

### Temas
- [ ] Catálogo nos 6 temas.
- [ ] Detalhe do curso nos 6 temas.
- [ ] Player nos 6 temas.
- [ ] Dashboard admin nos 6 temas.
- [ ] Certificado nos 6 temas.
- [ ] Modais/forms/dropdowns nos 6 temas.
- [ ] Modo claro e escuro.

## Resultado da última execução local (12/11/2026)

- `flutter pub get`: OK.
- `flutter analyze`: sem issues.
- `flutter test`: 31 testes verdes (Academy + temas + regras existentes).
- `flutter build apk --release`: OK — `build/app/outputs/flutter-apk/app-release.apk` (71,6 MB).
- `flutter build web --release`: OK — `build/web`.
- Observação: o build Android emitiu aviso do daemon Kotlin sobre cache incremental entre discos (`C:` e `D:`), mas concluiu o APK com sucesso.
