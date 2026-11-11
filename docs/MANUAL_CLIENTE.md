# Manual do Cliente — BriquePRO

Bem-vindo ao BriquePRO. Este guia cobre o acesso, a configuração das integrações e as principais rotinas do sistema.

## 1. Acesso ao sistema

- **Web:** https://startupcortex-hallen.github.io/Brique-web/
- **Android:** instale o APK release fornecido pela equipe.
- Faça login com o e-mail e a senha cadastrados.
- No primeiro acesso, a loja é criada automaticamente ou já vem preparada pela equipe.
- No celular, use o menu lateral (ícone no canto superior esquerdo) para navegar.
- No desktop, use a barra lateral sempre visível.
- O sino no topo mostra notificações do Radar e do sistema.
- O cartão do usuário no menu permite sair da conta.

Perfis:

- **Administrador:** acessa o painel administrativo, usuários, lojas, planos, pagamentos, integrações e auditoria.
- **Cliente:** usa a operação da própria loja: produtos, vendas, fiado, OS, garantias, documentos, Radar e ferramentas.

## 2. Painel administrativo e integrações

O painel só aparece para usuários com perfil de administrador.

1. Abra o menu lateral e escolha **Painel admin**.
2. Use a aba **Integrações** para ver o que está configurado.
3. Toque em **Configurar secrets**.
4. Preencha apenas os campos que deseja alterar. Os valores são write-only: não voltam a ser exibidos.

Secrets do Radar:

| Secret | Uso |
|---|---|
| `RAPIDAPI_KEY` | Chave gratuita da RapidAPI (OLX: 1.000/mês; Facebook: 200/mês) |
| `RADAR_MAX_RESULTS` | Limite de resultados por fonte (30 em produção) |
| `APIFY_TOKEN` | Fallback legado (opcional) |
| `OLX_ACTOR_ID` | Actor ID da OLX (fallback legado) |
| `FACEBOOK_ACTOR_ID` | Actor ID do Facebook (fallback legado) |

Boas práticas:

- Nunca compartilhe o token no WhatsApp, e-mail ou código.
- Se uma chave for exposta, gere outra na RapidAPI e atualize no painel.
- Se uma fonte não estiver configurada, ela falha de forma explícita; o sistema não inventa anúncios.
- O Facebook usa um cache de localidade por cidade/UF. Novas cidades podem levar alguns segundos na primeira execução para resolver a localidade.

## 3. Radar de oportunidades

### Criar uma busca

1. Abra **Buscas Programadas** no menu lateral.
2. Toque em **Nova busca**.
3. Informe:
   - **Nome:** identificação interna, por exemplo `iPhone 15 — Barreiras`.
   - **Termo:** palavra-chave real, por exemplo `bicicleta` ou `iPhone 15`.
   - **Marketplace:** OLX, Facebook, Enjoei ou **Todas as fontes**.
   - **Faixa de preço:** mínimo e máximo, em reais.
   - **Localização:** estado e cidade. Para OLX, Facebook e Todas, a cidade é obrigatória.
4. Escolha o modo:
   - **Automática:** executa no intervalo configurado.
   - **Manual:** só executa quando você toca em “Executar agora”.
5. Escolha a frequência: 15, 30, 60 ou 120 minutos.
6. Ative a busca e toque em **Criar busca**.

### Como o filtro de cidade funciona

- O Radar aplica filtro rígido por cidade, ignorando maiúsculas, minúsculas e acentos.
- A OLX aceita estado na busca e a cidade é validada no retorno.
- O Facebook usa a localidade da cidade no Marketplace e também valida a cidade de cada anúncio.
- O Enjoei usa cidade/estado e mantém o mesmo filtro defensivo no app.
- Anúncios de outras cidades são descartados; se sobrar zero, aumente a região ou revise a cidade.

### Executar e acompanhar

- Toque no menu da busca e escolha **Executar agora**.
- Enquanto roda, aparece **Varrendo fontes conectadas...**.
- O sistema consulta as fontes em paralelo. Se uma fonte falhar, as outras continuam e o resultado parcial é exibido.
- Cada busca mostra a última execução e o total de achados.
- A busca pode ser pausada, editada ou excluída. Ao excluir, as oportunidades daquela busca são removidas.

## 4. Gestão de oportunidades

Abra **Melhores oportunidades** ou **Ver oportunidades** em uma busca.

Cada card mostra:

- Foto real do anúncio.
- Título.
- Preço atual.
- Média de preço dos resultados da fonte.
- Percentual de diferença para a média.
- Cidade/UF.
- Tempo desde a descoberta.
- Origem: OLX, Facebook ou Enjoei.

Filtros:

- Por fonte.
- Por título ou localização.
- Ordem: mais relevantes, mais recentes ou menor valor.
- Status: novas, salvas, descartadas ou todas.

Ações:

- **Salvar:** marca o anúncio para consultar depois.
- **Descartar:** remove das novas oportunidades; pode ser reaberto depois.
- **Ver anúncio:** abre o link original no marketplace.
- **Importar para o estoque:** informe o custo de compra e o preço de venda; o anúncio vira um produto com foto, descrição, custo e preço sugerido.

## 5. Ferramentas do dia a dia

### Calculadora
- Abra **Calculadora** no menu.
- Simule custo, despesas, preço de venda, lucro e margem.
- Use antes de fechar uma compra ou definir preço.

### Otimizador de anúncios
- Abra **Otimizador de anúncios**.
- Informe produto, plataforma e detalhes.
- Gere uma descrição otimizada para vender melhor.
- Quando a IA não está configurada, o sistema usa um modelo local, sem custo externo.

### Validador de IMEI
- Abra **Validador de IMEI**.
- Digite o IMEI de 15 dígitos.
- O sistema valida o dígito verificador (Luhn).
- Com `INFOSIMPLES_TOKEN` configurado, a consulta oficial é habilitada; sem o token, o app informa que a consulta oficial não está configurada.

### Gerador de QR Code PIX
- Abra **Gerar QR Code PIX**.
- Informe chave, valor, nome do recebedor e cidade.
- Gere o código PIX copia-e-cola/QR Code para receber pagamentos.

## 6. Rotina recomendada

1. Configure as integrações uma vez.
2. Crie buscas específicas por produto e cidade.
3. Use o modo automático para monitorar e manual para oportunidades pontuais.
4. Abra as oportunidades diariamente, salve as boas e descarte as ruins.
5. Importe o anúncio para o estoque somente depois de confirmar preço, custo e estado do item.
6. Use a calculadora para validar a margem antes de comprar.

## 7. Solução de problemas

**Não apareceram resultados**
- Confira a cidade e o estado.
- Aumente a faixa de preço ou simplifique o termo.
- Veja se a fonte está configurada em **Painel admin > Integrações**.
- Para o Facebook, aguarde a primeira resolução de localidade da cidade.
- Tente executar novamente; os marketplaces podem limitar temporariamente as consultas.

**Erro de uma fonte específica**
- As demais fontes continuam funcionando; o erro é mostrado isoladamente.
- Verifique o token e o ID do ator no painel.
- Tokens expirados ou sem saldo retornam erro explícito.

**Não consigo abrir o anúncio**
- O anúncio pode ter sido removido pelo marketplace.
- Copie o link e tente abrir diretamente no navegador.

**Esqueci a senha**
- Use **Esqueceu sua senha?** na tela de login.
- Se o e-mail não chegar, peça ao administrador para redefinir o acesso.

## 8. Segurança

- Não compartilhe tokens, senhas ou chaves PIX.
- A chave da RapidAPI fica apenas no servidor; ela não é gravada no APK.
- Ao trocar de operador, remova o acesso antigo no painel administrativo.
- Em caso de suspeita de vazamento, rotacione imediatamente os secrets da RapidAPI e da assinatura.

## 9. Minha loja, link público e senha

- Em **Minha loja**, ative a loja pública, preencha o identificador, a cidade e o WhatsApp e salve.
- Depois de salvar, use **Copiar link**, **Compartilhar** ou **Abrir vitrine** no cartão de link público.
- O link usa o formato `#/loja/seu-identificador` e funciona no navegador e no celular.
- Para trocar a senha, use **Esqueceu sua senha?** na tela de login. O link de recuperação abre a tela de nova senha no app.
- Notificações internas aparecem no sino. Telegram depende de configuração do servidor; push, e-mail e WhatsApp automáticos ainda não estão disponíveis.
- Se o checkout do plano aparecer como **Checkout em configuração**, fale com o suporte; a assinatura ainda não foi liberada para venda.
