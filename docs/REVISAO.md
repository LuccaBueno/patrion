# Revisão geral do Patrion (05/12/2026)

Revisão do `main` em `707ee5d` (1.7.0 mais a correção do "Hoje"). Nenhum código foi alterado.

## Como foi feita e o que foi conferido

- Leitura do código: motor financeiro (`domain/finance`, `domain/portfolio`), sincronização (`domain/sync`, `application/sync`, `data/sync`), segurança (`infrastructure/security`, `core/crypto`), fontes de dados (`infrastructure/market`, `application/market`), telas principais, CI, workflow de release e instalador. Os 62 mil linhas não foram lidos linha a linha: priorizei os pontos críticos pedidos.
- Comandos executados neste PC em 05/12/2026:
  - `dart format --output=none --set-exit-if-changed .`: 326 arquivos, **0 alterados**.
  - `flutter analyze`: **No issues found!**
  - `flutter test`: **737 passaram, 8 pulados** (capturas manuais), 0 falhas, em cerca de 2 min 43 s.
  - `flutter build windows`: **não executado** nesta revisão (não foi pedido).
- **Não executei o app.** Os itens de UX vêm da leitura do código, não de conferência visual. Os itens de desempenho são estimativas pela complexidade do código: **não medi** tempos.
- Busca por `double` com dinheiro: fora de `presentation/` não há nenhum `double`, `toDouble` nem `double.parse`. Em `presentation/`, os `toDouble()` estão só em gráficos (`dashboard_charts.dart`, `wealth_chart.dart`, `hypo_widgets.dart`, `benchmarks_tab.dart`, `asset_price_chart.dart`, `date_axis.dart`) e numa barra de progresso da cota (`data_sources_screen.dart:703`). Isso respeita a regra 6 e a D-03.
- Busca por relógio real: `domain/` e `application/` usam `Clock` injetado. Nos testes, só `single_instance_test.dart:58` usa `DateTime.now()`, e só para envelhecer um arquivo, o que é legítimo. Os diálogos usam o relógio real (item M-10).
- Chaves de API: todas vão em cabeçalho HTTP (brapi `Authorization: Bearer`, Finnhub `X-Finnhub-Token`, CoinGecko `x-cg-demo-api-key`, Twelve Data `Authorization: apikey`), nunca na URL. O log de rede grava só `host/path` (`market_http.dart:212`). Não há `LogInterceptor` no Dio. O arquivo de chaves é DPAPI com entropia própria e fica fora do banco, do save e dos backups (`api_key_store.dart`). Esses pontos estão corretos.
- `C:\dev\patrion-dados-b3\`: nenhum arquivo dessa pasta está versionado. O caminho só aparece citado em `docs/PROGRESS.md`.

---

## Crítico

### C-1. Dados reais da sua carteira em `docs/PROGRESS.md`, num repositório **público**

> **Resolvido** em 05/12/2026: além da anonimização no `main`, o histórico do Git foi reescrito com `git filter-repo` e enviado com push forçado. Foi aberto o ticket 5102773 no GitHub Support para limpar o cache (visualizações de commits antigos guardadas pelo GitHub).

- **Onde:** `docs/PROGRESS.md` (conferências visuais feitas com a cópia dos seus dados: participação de um ativo na carteira, operação de cripto, ganho total e percentuais, quebra de quantidades e preços médios por corretora, subtotais por corretora, proventos pagos e recebidos em 12 meses, patrimônio e aplicado), além de `CHANGELOG.md`, `docs/DECISIONS.md`, `docs/MUDANCAS.md` e alguns testes que repetiam esses números. `gh repo view` confirma `visibility: PUBLIC`. **Situação:** anonimizado no commit "docs: anonimiza dados da carteira"; os dados continuam no histórico do Git.
- **Problema:** a regra 7 do CLAUDE.md e o seu pedido proíbem dado real no repositório. Ficaram públicos corretoras, quantidades, preços médios, patrimônio por corretora, proventos e a concentração da carteira. Isso também está em todo o histórico do Git, então apagar no `main` não resolve.
- **Impacto:** exposição pública da sua situação patrimonial, ligada ao seu nome de usuário do GitHub.
- **Correção sugerida** (precisa da sua decisão, porque reescreve o histórico e exige `push --force`):
  1. Anonimizar o `PROGRESS.md` (trocar por "carteira de teste", sem valores, corretoras nem quantidades) num commit.
  2. Limpar o histórico com `git filter-repo --replace-text` (ou BFG) e fazer `push --force` do `main` e das tags. Releases e tags apontam para commits antigos e precisam ser recriadas, ou ao menos as tags movidas.
  3. Alternativa mais simples: tornar o repositório privado. Isso quebra o link `releases/latest/download` do README e o verificador de atualizações, que consulta a API do GitHub sem token (`github_release_feed.dart:32`). Para manter isso funcionando, use um repositório público só para Releases.
  4. Acrescentar ao CLAUDE.md uma regra explícita: "PROGRESS.md e commits nunca citam valores, quantidades, corretoras ou ativos da carteira real; use 'banco de teste'". Os relatórios das próximas fases devem segui-la.

> Nenhum outro item foi classificado como crítico. Não encontrei perda de dados, `double` com dinheiro nem vazamento de chave. Os itens abaixo são erros de número ou riscos que dependem de cenário.

---

## Importante

### I-1. "Hoje" (variação do dia) conta como ganho a compra feita hoje

> **Resolvido** em 05/12/2026 (`DayMove` e `DayActivity`; FORMULAS §2.4 e §3.1; testes em `test/domain/portfolio/day_change_test.dart`).

- **Onde:** `lib/domain/portfolio/dashboard_metrics.dart:130-160` (`dayChange`, linha 147) e `lib/domain/portfolio/holdings.dart:98` (`dayChangeAmount`).
- **Problema:** a conta é `quantidade atual × (cotação − fechamento anterior)`. A quantidade comprada hoje não estava na carteira ontem, e a vendida hoje não aparece mais. Exemplo: fechamento de ontem R$ 28, compra hoje de 100 cotas a R$ 30, cotação atual R$ 30. O "Hoje" mostra +R$ 200, mas o ganho real é zero.
- **Impacto:** o número mais visível do Painel fica errado em todo dia com operação, e também na Carteira e em Maiores altas e baixas.
- **Correção:** separar a quantidade de ontem (posição até a véspera) da movimentação do dia. Somar `qtd_véspera × (cotação − fechamento_anterior)` com `qtd_comprada_hoje × (cotação − preço_da_compra)` e com `qtd_vendida_hoje × (preço_da_venda − fechamento_anterior)`. A base fica `qtd_véspera × fechamento_anterior + custo das compras de hoje`. Documentar no FORMULAS §2.4 e testar com compra e venda no dia.

### I-2. Ordem das operações no mesmo dia depende da ordem de digitação

> **Resolvido** em 05/12/2026 (`OperationType.sameDayRank`, `Operation.chronological`, `DayTrade`; a importação da B3 usa a mesma ordem; FORMULAS §1.1 e §1.5; DECISIONS D-68; testes em `test/domain/portfolio/same_day_order_test.dart` e `b3_import_plan_test.dart`). A apuração por CPF continua em I-3.

- **Onde:** `lib/domain/portfolio/entities.dart:240` (`Operation.chronological`: data e depois `id`), usado em `portfolio_calculator.dart:117-122`.
- **Problema:** no mesmo dia, a ordem é a do UUID v7, ou seja, a de criação. Se a venda foi lançada antes de uma compra do mesmo dia (por exemplo, uma compra esquecida e lançada depois), a venda sai do estoque antigo. Isso muda o preço médio e o lucro realizado, ou dispara um falso "venda maior que a posição". Day trade (compra e venda no mesmo dia) também fica misturado com o estoque.
- **Impacto:** preço médio e lucro realizado diferentes conforme a ordem de digitação. Para o IR, day trade tem apuração e alíquota próprias (20%) e não altera o preço médio do swing trade.
- **Correção:** definir uma regra determinística no dia, independente do `id`. Por exemplo: entradas (compra, bonificação, transferência de entrada), depois eventos, depois saídas. Melhor ainda: casar compras e vendas do dia como day trade antes de mexer no estoque. Registrar a regra no FORMULAS §1 e testar "venda lançada antes da compra no mesmo dia".

### I-3. Lucro realizado por conta não bate com o apurado para o IR (preço médio por CPF)

> **Resolvido** em 06/12/2026 (`PositionScope.taxpayer`, `TaxLedger`, `RealizedReport` e `Realization`; aba Realizado do Painel com "Por CPF (IR)" e "Por corretora"; FORMULAS §1.6; DECISIONS D-70; testes em `test/domain/tax/tax_ledger_test.dart` e `test/presentation/realized_tab_test.dart`). O day trade continua casado por corretora, como a IN RFB 1.585/2015 define, e é somado no CPF. Alíquotas, isenção e compensação de prejuízos ficam para a N-2.

- **Onde:** `lib/domain/portfolio/portfolio_calculator.dart:182-227` (posição por `(conta, ativo)`) e `holdings.dart:46` (o preço médio consolidado só aparece na tela).
- **Problema:** a Receita usa um único preço médio por ativo para o CPF, somando todas as corretoras. O app baixa o custo pela conta. Exemplo: 100 cotas a R$ 10 na corretora A e 100 a R$ 20 na B. Ao vender 100 na B, o app usa custo R$ 2.000; o IR usa R$ 1.500 (preço médio de R$ 15).
- **Impacto:** o "lucro realizado" do app não serve para preencher o IR nem calcular DARF. É a base que falta para as funcionalidades N-1 e N-2.
- **Correção:** manter a visão por conta e acrescentar um "livro fiscal" consolidado por ativo e CPF em `domain/tax/`, com preço médio único, separação swing/day trade e prejuízos acumulados por categoria.

### I-4. Desdobramentos, grupamentos e bonificações da B3 não são sugeridos

> **Resolvido** em 05/12/2026 (`CorporateActionMatch` e `CorporateActionService`; cartão "Eventos pendentes" no Painel e na página do ativo, com "Lançar" abrindo o editor preenchido, sem lançar nada sozinho; FORMULAS §12.1; DECISIONS D-69; testes em `test/domain/portfolio/corporate_actions_test.dart` e `test/presentation/pending_events_test.dart`). Ficou de fora o alerta de salto na série não ajustada.

- **Onde:** os eventos são baixados (`b3_events_provider.dart:311`), mas `passive_income.dart:143-149` (`typeOf`) só sugere proventos em dinheiro. A evolução patrimonial usa o fechamento **não ajustado** (`wealth_history.dart:311`, `closeOn`), e o único aviso está no gráfico do ativo (`asset_price_chart.dart:314`).
- **Problema:** se você não lançar um desdobramento (por exemplo, um 1:2 de um ativo da B3), a quantidade fica errada e o patrimônio cai pela metade no dia, com um TWR de cerca de −50% falso. O mesmo vale para bonificação e grupamento.
- **Impacto:** quantidade, patrimônio, TWR, renda passiva sugerida e "Comparar com" errados a partir do evento.
- **Correção:** usar o mesmo fluxo dos proventos pendentes: "Eventos não lançados: desdobramento 1:2 de ATIVO1 em <data> [Lançar]", com a proporção da B3 e, na bonificação, o custo atribuído. Acrescentar um alerta quando a série não ajustada tem um salto que bate com um evento guardado.

### I-5. Pasta de dados copiada para outro PC duplica o `device_id`

> **Resolvido** em 06/12/2026 (impressão do computador em `dev_settings`, `WindowsMachineFingerprint`; `DeviceIdentityStore.loadOrCreate` troca o `device_id` quando o banco vem de outro PC, mantendo o último HLC; DECISIONS D-72; SINCRONIZACAO.md; testes em `test/data/sync/device_copy_test.dart`). Uma pasta copiada antes desta versão não é detectada (ver D-72).

- **Onde:** `lib/data/sync/device_identity_store.dart:24-57`. O `device_id` só fica no banco e não há detecção de cópia (não encontrei nenhuma verificação de nome do PC ou equivalente).
- **Problema:** se a pasta `%APPDATA%\Patrion` (ou o ZIP portátil com dados) for copiada para o segundo PC, os dois passam a ter o mesmo `device_id`. Daí:
  - o save do outro PC é tratado como "deste PC" (`save_service.dart:434`), e nenhum conflito é perguntado;
  - duas edições diferentes podem gerar o mesmo HLC (mesmo ms, contador e dispositivo), e `merge_planner.dart:293` (`cmp == 0 → return`) as considera iguais, de modo que as versões nunca convergem.
- **Impacto:** divergência silenciosa entre os PCs, justamente no cenário de "montar o segundo PC copiando a pasta".
- **Correção:** guardar em `dev_identity` uma impressão do PC (nome do computador e `MachineGuid` do registro, só localmente). Se ela mudar na abertura, gerar um `device_id` novo, como já faz o `adopt` na restauração. Documentar em `SINCRONIZACAO.md` que o caminho certo é instalar e importar o save.

### I-6. Ativo com classe diferente nos dois PCs não é unificado

> **Resolvido** em 06/12/2026 (`Asset.keyOf`: `símbolo|mercado` nos mercados com ticker, com a classe na chave só no manual e no Tesouro; cadastro recusa o mesmo ticker com outra classe; DECISIONS D-73; testes em `test/application/sync/asset_class_merge_test.dart`, inclusive um save da 1.7.1 com o ticker em duas classes).

- **Onde:** `lib/domain/sync/natural_keys.dart:43` (chave `símbolo|mercado|classe`) e `registry_service.dart:243-247`, que permite o mesmo símbolo e mercado com classe diferente no mesmo banco.
- **Problema:** a importação da B3 cria ativos com classe **estimada** pelo código (`b3_import_service.dart:198-226`). Se um PC tem `BOVA11` como ETF e o outro como Ação (estimada), a mesclagem cria dois ativos `BOVA11`.
- **Impacto:** posição duplicada, cotação consultada duas vezes (gasta cota) e proventos sugeridos em dobro.
- **Correção:** usar `símbolo|mercado` como chave natural nos mercados com ticker (B3, EUA, cripto) e tratar a classe como dado comum, em que vence o maior HLC. Isso não muda o schema, só a regra de mesclagem, mas precisa de um teste de save entre versões. Manter a classe na chave só para `Market.manual` e renda fixa.

### I-7. Desempenho com muitos lançamentos: recálculos quadráticos e tabelas sem virtualização

> **Resolvido** em 06/12/2026 (`PortfolioEngine` e `PortfolioCalculator.statesAt` na evolução e nos proventos; `_everPriced` por conjunto; XIRR com fluxos agrupados por data e desconto por potências; retrato da carteira com a TIR, proventos e save (gerar, ler e planejar) em isolates; Operações com 100 linhas por página e busca com atraso de 200 ms; DECISIONS D-71; testes em `test/performance/large_portfolio_test.dart` e `test/application/isolates_test.dart`). Medido: evolução de 10 anos com 6,5 mil operações em menos de 1 s.

Não medi. A complexidade indica travamentos ou esperas longas a partir de alguns milhares de operações (por exemplo, a importação de anos de extratos da B3).

- `lib/domain/portfolio/wealth_history.dart:233-240`: `PortfolioCalculator.compute(operations: ops, until: d)` recalcula **todas** as operações, ordenando a cada vez, em cada dia com operação. São O(dias_com_operação × N log N): com 3.000 operações em 1.500 dias, cerca de 4,5 milhões de passos com `Decimal`. Roda em isolate, então não trava a tela, mas o gráfico pode demorar.
- `wealth_history.dart:208-221`: `_everPriced` faz `valuations.any(...)` para cada operação (O(N × V)).
- `lib/domain/portfolio/passive_income.dart:180-185`: `stateAt(d)` recalcula a carteira inteira para cada data-com distinta. Roda no isolate principal.
- `lib/presentation/screens/operations/operations_screen.dart:241`: `DataTable` com todas as linhas dentro de `ListView(children:)`, sem virtualização. Cada tecla na busca reconstrói e mede todas as linhas.
- XIRR (`cash_flow.dart:71-113`) roda no isolate principal, chamado preguiçosamente pela tela (`portfolio_query.dart:203-236`). Cada avaliação calcula `exp` com 60 casas por fluxo: até 20 pontos da grade mais 200 iterações × N fluxos.
- Save: `InvsaveCodec.encode/decode`, o `jsonEncode` de todas as linhas (com anos de preços de mercado) e o `MergePlanner` rodam no isolate principal (`save_service.dart:180-216`, `261`, `432-457`). Além disso, `buildExport` decodifica o arquivo inteiro de novo só para ler o manifesto (`save_service.dart:216`).
- **Correção:**
  1. Calculadora incremental: aplicar as operações do dia sobre o estado da véspera, em vez de recomputar desde o início.
  2. Agrupar os fluxos do XIRR por data antes de resolver, o que reduz muito o N.
  3. Levar XIRR, renda passiva, encode/decode e plano do save para `Isolate.run`.
  4. Trocar o `DataTable` por uma lista virtualizada (`ListView.builder` ou `TableView` de `two_dimensional_scrollables`) ou paginar.
  5. Criar um teste de desempenho com cerca de 5.000 operações e 10 anos de preços, com limite de tempo.

### I-8. Duas fontes de precisão para desdobramento

> **Resolvido** em 05/12/2026 (`Splits.apply` em `lib/domain/portfolio/splits.dart`, usada pelo motor e pela prévia; FORMULAS §1.3 e §15; testes em `test/domain/portfolio/splits_test.dart` e `b3_import_plan_test.dart`). A venda das frações de grupamento em leilão continua sendo lançada pelo usuário; os eventos pendentes (I-4) avisam da fração.

- **Onde:** `lib/domain/imports/b3_import_plan.dart:1240-1246` (`toDecimal(scaleOnInfinitePrecision: 10)`) contra `portfolio_calculator.dart:268-272` (`DecimalMath.divide`, 20 casas, meio para o par).
- **Problema:** a prévia da importação e o motor calculam a quantidade depois de um grupamento não inteiro com precisões diferentes.
- **Impacto:** a prévia pode apontar "venda maior que a posição" ou um saldo diferente do que a Carteira mostra depois, por resíduos como 0,0000000001.
- **Correção:** usar uma única função de domínio (`Splits.apply(q, from, to)`) nos dois lugares. Tratar frações de grupamento como venda de sobras (leilão de frações), com aviso.

---

## Melhoria

### Cálculos

- **M-1. `Twr.index` devolve `null` para a série inteira** (`lib/domain/finance/returns.dart:184-185`) quando um subperíodo começa em zero e termina com valor, por exemplo um ativo que entra sem fluxo. O `WealthSeries` tem a sua própria conta e não sofre disso. Quem usa `Twr` perde o TWR inteiro por um único dia. **Correção:** pular o subperíodo (fator 1) e sinalizar, como já faz `WealthSeries._computeTwr`.
- **M-2. Transferência de entrada sem a ponta de saída não gera fluxo na evolução** (`wealth_history.dart:450-461`: `transferIn` cai em `_Flow.none`). O motor soma quantidade e custo (`portfolio_calculator.dart:235-248`). Se alguma tela permitir uma entrada avulsa (custódia vinda de fora), o patrimônio salta sem aporte e o TWR mostra um ganho falso. **Correção:** tratar `transferIn` sem par como aporte (pelo `grossAmount` ou pelo valor do dia) e `transferOut` sem par como resgate. A confirmar se o diálogo permite a operação avulsa.
- **M-3. Provento "já registrado" por janela de datas** (`passive_income.dart:243-252`): qualquer provento do mesmo tipo e conta entre a data-com e o pagamento + 10 dias conta como registrado. Dois dividendos do mesmo tipo com a mesma data-com (por exemplo, um complementar) fazem o segundo sumir das sugestões. **Correção:** casar também pelo valor esperado (quantidade × valor por cota, com tolerância) ou guardar o id do evento na nota.
- **M-4. Arredondamento do bruto sugerido** (`passive_income.dart:92`, `roundHalfUp` com 2 casas): a B3 arredonda o crédito por cota e por conta de formas que variam. **Correção:** mostrar "≈" e deixar o valor editável. Já é editável; só falta o rótulo.
- **M-5. Data padrão dos diálogos usa o relógio real** (`operation_dialogs.dart:56`, `454`, `646`; `add_asset_dialog.dart:71`; `custody_dialog.dart:40`; `trade_dialog.dart:54`; `common.dart:399`). O resto do app usa o `wallClockProvider`. Testes de tela perto da meia-noite ou da virada do ano podem falhar. **Correção:** ler a data do `wallClockProvider`.
- **M-6. `today` calculado de três jeitos** (`LocalDate.fromDateTime(_clock.now())` em `portfolio_query.dart:336`, `.toLocal()` em `market_data_service.dart:161`, `LocalDate(now.year, …)` em `b3_import_service.dart:155`). Hoje funciona porque o `Clock` padrão é local, mas um relógio de teste em UTC daria o dia errado depois das 21h. **Correção:** criar um único `LocalDate.today(Clock)` em `core/time`.

### Save e sincronização

- **M-7. Nenhum limite para HLC do futuro** (`lib/core/sync/hlc.dart:112-132`). Um save de um PC com o relógio muito adiantado puxa o relógio de todos os PCs para a frente, para sempre. Um HLC perto de `maxMillis` faz `_increment` gerar 16 dígitos e quebra a ordem por texto; o `assert` só existe em debug. **Correção:** na prévia, avisar se o `maxHlc` do save estiver mais de 1 dia à frente do relógio local, e recusar valores acima de `maxMillis − margem`.
- **M-8. Duplicatas comparadas por texto** (`merge_planner.dart:538-545`): `quantity` e `unit_price` entram na chave como texto. "10.5" e "10.50" não seriam vistos como iguais. A confirmar se o conversor de `Decimal` já normaliza a escala. **Correção:** normalizar com `Decimal.parse(x).toString()` na chave.
- **M-9. Tombstones nunca são compactados.** O banco e o save crescem para sempre. Isso não incomoda agora, mas o save leva todos os tombstones e anos de preços. **Correção futura:** compactar tombstones com mais de N meses que todos os pares conhecidos já receberam (`sync_peers.lastHlcReceived`).
- **M-10. Parâmetros de KDF do arquivo aceitos até 4 GiB** (`lib/core/crypto/crypto_box.dart:48-56`). Um save adulterado pode travar a importação ou esgotar a memória ao pedir a senha. **Correção:** limitar a memória a cerca de 1 GiB e as iterações a cerca de 10 na leitura.
- **M-11. Cota da brapi contada por PC** (`market_data_service.dart:205-221`), mas a chave é a mesma nos dois PCs. Com dois PCs, a cota real esgota antes do aviso de 80%. O texto já diz "contadas neste computador". **Correção:** sincronizar o contador mensal por `shared_settings` (soma por dispositivo) ou reduzir o alvo quando houver mais de um par conhecido.

### Segurança e repositório

- **M-12. `.gitignore` não cobre extratos e o arquivo de chaves.** Faltam `*.xlsx` (os extratos da B3 são `.xlsx`; os testes os geram em código por `xlsx_builder.dart`), `patrion.apikeys.bin` ou `*.bin`, `patrion-dados-b3/` e `*.invsave.*`. Um `--data-dir .` ou um extrato salvo na raiz poderia ser commitado por engano. **Correção:** acrescentar essas linhas.
- **M-13. Conteúdo de erros inesperados vai para o log** (`market_data_service.dart:240`, `main.dart:46-50`). Os erros esperados são tratados, mas `error.toString()` de um erro inesperado (por exemplo, `FormatException` com um trecho da resposta ou uma asserção de widget com texto da tela) pode levar números da carteira para `patrion.log`. **Correção:** no handler global, gravar só o tipo e a pilha, e o texto só em build de debug.

### Qualidade, CI e release

- **M-14. Actions sem fixação por SHA** (`ci.yml:25,30`; `release.yml:30,35,76`). `subosito/flutter-action@v2` é de terceiros e roda com `contents: write` no release. `choco install innosetup` também não fixa a versão. **Correção:** fixar por SHA de commit, fixar a versão do Inno Setup e ativar o Dependabot para `github-actions`.
- **M-15. O release não confere o código gerado.** O CI roda `build_runner` e `git diff`, o `release.yml` não. Uma tag num commit que não passou pelo CI poderia sair com `.g.dart` desatualizado. **Correção:** copiar o passo, ou exigir CI verde no commit da tag com `gh run list --commit`.
- **M-16. Sem medição de cobertura.** O motor tem bons testes de casos (23 da calculadora, 20 de funções financeiras, os cenários S1 a S10 de save e os casos de referência), mas não há número de cobertura nem alvo para `domain/`. **Correção:** `flutter test --coverage` no CI com um limite mínimo para `lib/domain` e `lib/application/sync`. Faltam testes específicos para I-1, I-2, I-5, M-7 e um de desempenho (I-7).
- **M-17. Código morto não é verificado.** O `flutter analyze` não acusa membros públicos sem uso. **Correção:** rodar de vez em quando `dart run dart_code_linter:metrics check-unused-code lib` (ou DCM) e apagar o que sobrar.
- **M-18. `PROGRESS.md` com 1.311 linhas**, lido no início de toda sessão (CLAUDE.md), e com a seção "Próximo passo" desatualizada (ainda diz "Fechar a F7"). **Correção:** mover o histórico para `docs/PROGRESS_HISTORICO.md`, deixar no `PROGRESS.md` só o estado atual, as pendências e o próximo passo, e aplicar junto a anonimização de C-1.
- **M-19. Binários não assinados.** O SmartScreen assusta, e o verificador só abre a página (`update_widgets.dart:286`), o que é correto. **Correção opcional:** assinatura com certificado de código (Azure Trusted Signing tem custo baixo) e conferência do SHA-256 do instalador no app antes de abrir a página.

### UX (pela leitura do código; não conferido na tela)

- **M-20. "Hoje" parcial pouco explicado:** quando falta o fechamento anterior, o valor sai parcial (`dashboard_metrics.dart:51`). Vale mostrar "parcial: 3 de 12 ativos" no próprio cartão, não só no tooltip.
- **M-21. Busca em Operações sem atraso** (`operations_screen.dart:192`, `setState` a cada tecla) e sem paginação (I-7). **Correção:** atraso de 200 ms e lista virtualizada.
- **M-22. Prévia do save sem aviso de tamanho e tempo:** com dados de mercado, o arquivo pode ter dezenas de MB, e a prévia trava enquanto decodifica (I-7). **Correção:** indicador de progresso e mostrar "N registros de mercado (X MB)" antes de exportar, com a opção de não levar o mercado já visível.

---

## Novas funcionalidades (investidor pessoa física no Brasil)

Ordem sugerida pelo valor para você. As regras fiscais mudam: confira as regras do ano-base antes de implementar e registre a fonte no `DECISIONS.md`. O app deve rotular tudo como "auxílio ao preenchimento", nunca como orientação fiscal.

1. **N-1. Relatório para o IRPF (Bens e Direitos e rendimentos).** Depende de I-3.
   - **Parcial (07/12/2026, IR parte A, D-74):** tela Imposto (IR) com Bens e Direitos em 31/12, rendimentos por fonte pagadora, lucro isento de ações, renda variável por mês, "Copiar" e exportação em CSV e PDF. Faltam: valores em moeda estrangeira convertidos para reais, o IRRF de day trade e "dedo-duro" por fonte (parte B), a tela de conferência com o informe da corretora e o XLSX.
   - Posição em 31/12 de cada ano pelo **custo de aquisição** (preço médio único por CPF), com o grupo e o código da ficha (ações, FII, ETF, BDR, renda fixa, Tesouro, cripto e exterior, conforme a tabela da Receita do ano), o CNPJ da fonte pagadora ou custodiante e a discriminação pronta para copiar ("1.000 ações PETR4, custodiadas na corretora X, CNPJ…").
   - Rendimentos isentos (dividendos, rendimentos de FII), de tributação exclusiva (JCP, com o IRRF) e o IRRF de day trade e "dedo-duro", por fonte pagadora.
   - Exportação em PDF ou XLSX e uma tela de conferência com o informe de rendimentos da corretora.
2. **N-2. Apuração mensal de renda variável e DARF.**
   - Swing trade, day trade e FII separados, cada um com a sua alíquota, a isenção de vendas de ações até R$ 20 mil no mês (só swing trade, à vista), a compensação de prejuízos acumulados por categoria e o IRRF retido como crédito.
   - DARF com código, período, vencimento (último dia útil do mês seguinte) e valor, e um aviso quando o valor ficar abaixo do mínimo de recolhimento (acumula para o mês seguinte).
   - Cripto com as regras próprias (limite mensal de vendas e o tratamento de exterior pela Lei 14.754/2023, a conferir) e o lembrete das obrigações de informar.
3. **N-3. Eventos societários pendentes** (I-4): desdobramento, grupamento, bonificação (com o custo atribuído, que vai para o IR) e subscrição, sugeridos como os proventos. **Parcial (05/12/2026):** desdobramento, grupamento e bonificação já aparecem (I-4); faltam a subscrição e o custo atribuído vindo da fonte.
4. **N-4. Aporte inteligente e rebalanceamento.** Os alvos por classe já existem (aba Risco). Falta:
   - "Onde aplicar R$ X este mês" para chegar perto dos alvos **sem vender**, o que não gera IR;
   - alvos por ativo dentro da classe;
   - uma faixa de tolerância (por exemplo, ±5 p.p.) antes de sugerir algo.
5. **N-5. Alertas locais** (notificação do Windows e um cartão no Painel):
   - preço-alvo de compra ou venda;
   - data-com nos próximos dias para ativos da carteira;
   - proventos pagos e não lançados;
   - vencimento de renda fixa em 30 dias;
   - desvio de alocação acima da tolerância;
   - cota da brapi;
   - backup ou sincronização antigos;
   - DARF a vencer.
6. **N-6. Importação de notas de corretagem (PDF no padrão SINACOR)**, com corretagem, emolumentos, taxa de liquidação e IRRF por nota, e rateio dos custos pelas operações. Isso acerta o preço médio e o crédito de IRRF. Complementa a importação dos extratos da B3, que não traz os custos.
7. **N-7. Renda fixa pelo valor líquido de resgate:** IR regressivo pelo prazo, IOF nos primeiros 30 dias e come-cotas de fundos. Mostrar "valor bruto" e "valor líquido se resgatar hoje" lado a lado, e a isenção de LCI, LCA, CRI, CRA e debêntures incentivadas.
8. **N-8. Projeção de renda passiva dos próximos 12 meses:** proventos anunciados mais a média dos últimos 12 meses por ativo (rotulada como hipotética, regra 3), e o "yield on cost" por ativo.
9. **N-9. Relatório anual ou do período em PDF:** rentabilidade (TWR e TIR) contra CDI e IPCA, proventos, aportes, maiores contribuições e custos pagos. Serve para o seu arquivo e para conversar com um assessor.
10. **N-10. Reserva de emergência e objetivos:** marcar ativos como "reserva", com meta em meses de despesa e liquidez real (D+0, D+1, no vencimento), e ligar os objetivos dos simuladores à carteira real só como acompanhamento, sem misturar com o hipotético (regra 4).
11. **N-11. Tributação de dividendos a partir de 2026:** (07/12/2026: a Lei 15.270/2025 e a LC 224/2025 foram conferidas e entram como aviso nas regras de 2026, D-74; falta refletir na sugestão de proventos) confirmar a lei vigente (retenção sobre dividendos acima de um limite mensal por empresa, e o imposto mínimo para alta renda, da Lei 15.270/2025) e, se aplicável, refletir na sugestão de proventos (IRRF) e no relatório do IRPF.
