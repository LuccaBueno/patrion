# Progresso

Atualizado pelo Claude ao final de cada fase ou sessão.

## Fase atual

**Versão 1.9.3** em 08/12/2026: "Atualizar agora" com a janela do instalador visível e o app reaberto na frente (D-84), página de apresentação no GitHub Pages (D-85) e README com funcionalidades e capturas; push, tag e Releases 1.9.2 e 1.9.3 publicadas, com sua autorização. **Versão 1.9.2** em 08/12/2026: correção do "Atualizar agora", que ficou parado em "fechando" no primeiro uso real (D-83); publicada por você e instalada pelo "Atualizar agora" (precisou fechar e abrir à mão; ver 1.9.3). **Versão 1.9.1** em 08/12/2026: ajustes do IR (D-82), publicada por você e instalada pelo "Atualizar agora" (na segunda tentativa). **Versão 1.9.0** em 08/12/2026: "Atualizar agora" (M-14 reativado sem assinatura, D-80), correção da versão oferecida (1.7.1 em vez da 1.8.0, D-81) e o IR (partes A e B). Push do `main` e tag `v1.9.0`; **Release publicada por você em 08/12/2026** (13:40 UTC) e conferida como "Latest" no GitHub. **IR parte B (apuração mensal, DARF e exterior) concluída** em 08/12/2026, no `main`, sem versão nova (CHANGELOG "Não lançado"), com os ajustes 1 a 3 da parte A, que você aprovou em 07/12/2026. **Aguardando o seu teste.** **Versão 1.8.0** em 06/12/2026: itens I-3, I-7, I-5 e I-6 da revisão corrigidos; push do `main` e tag `v1.8.0` (Release em rascunho, a publicar por você). C-1 resolvido por você (histórico reescrito com `git filter-repo`, push forçado e ticket 5102773 no GitHub Support para limpar o cache). Todos os itens críticos e importantes da revisão estão resolvidos; falta o seu teste manual da 1.8.0. **Itens I-1, I-2, I-4 e I-8 da revisão (`docs/REVISAO.md`) corrigidos** em 05/12/2026, no `main`, como versão 1.7.1 (tag `v1.7.1`; Release em rascunho, a publicar por você). **Fase 10 (projeções e simuladores) concluída** em 28/11/2026, como versão 1.7.0, aprovada por você (tag `v1.7.0`; Release em rascunho). Rascunhos da 1.5.0 e da 1.6.0 apagados a seu pedido (tags mantidas). Correção do "Hoje" no `main`, ainda sem versão. **Fase 9 (carteiras hipotéticas e backtest) concluída** em 28/11/2026, como versão 1.6.0. Próximo: F11 (importação CSV e melhorias do save), quando você pedir. **Release 1.5.0 em rascunho** em 20/11/2026 (tag `v1.5.0`; falta você publicar). **Importação dos extratos da B3 concluída** em 14/11/2026, como versão 1.5.0. Falta conferir o formato com os seus arquivos reais (`C:\dev\patrion-dados-b3\` ainda não existia em 20/11/2026). **Versão 1.4.2 publicada** (Release `v1.4.2` publicada em 11/11/2026; conferida em 14/11/2026). **Ajuste M-13 concluído** em 04/11/2026, como versão 1.4.1 (Release publicada). **Ajustes M-10 a M-12 concluídos** em 24/10/2026, como versão 1.4.0 (Release publicada em 04/11/2026). **Fase 8 concluída** em 23/10/2026, como versão 1.3.0 (sem tag nem Release). Escopo aprovado na SPEC §21, com IMA/IDkA e vacância/emissões de FII como "indisponível" e o lançamento dos proventos pagos. Próximo depois da importação: Fase 9 (carteiras hipotéticas e backtest), quando você pedir. A 1.2.0 (M-06 a M-09) e a 1.1.0 (M-01 a M-05) terminaram em 23/10/2026, sem tag nem Release. Pendência sua antiga: Windows Hello (F5B).

## Concluído

### Atualização que conclui sozinha e página de apresentação — versão 1.9.3 (08/12/2026)

1. **Diagnóstico** (1.9.1 → 1.9.2, 23:04 UTC; `patrion.log` e `atualizacao-1.9.2.log`): backup e início do instalador em 0,1 s. O fechamento ainda era o código da 1.9.1, que trava (D-83): o app foi fechado à mão 11,4 s depois, antes dos 30 s em que o instalador o fecharia. O instalador instalou em 1,5 s e registrou "Reabrindo", e a 1.9.2 iniciou 2 s depois. Em 0,4 s, "Outra instância pediu a janela": o app foi aberto à mão de novo. O instalador rodava sem janela (`/VERYSILENT`), e a janela reaberta por um processo em segundo plano não ganha o foco: nada aparecia, e parecia que não tinha reaberto.
2. **Implementado** (D-84): `/SILENT` (janela de progresso, sem perguntas); reabertura no `ssDone`, com a janela do instalador ainda aberta, e `AllowSetForegroundWindow`; o `DeinitializeSetup` só reabre se a instalação falhou; `--apos-atualizacao` põe a janela do app por um instante em "sempre visível" e registra "(reaberto pelo instalador)"; texto da etapa 3. Página `docs-site/index.html` com workflow `pages.yml` (D-85); capturas geradas por `test/site/site_shots_test.dart`, com banco em memória e dados fictícios; README com as funcionalidades e as capturas; fonte explícita nos rótulos da barra lateral.
3. **Arquivos:** `patrion.iss`, `update_installer.dart`, `launch_options.dart`, `window_setup.dart`, `main.dart`, `update_widgets.dart`, `app_theme.dart`, `pubspec.yaml` e `app_info.dart` (1.9.3+16); testes em `config_test.dart` (1 novo), `installer_test.dart`, `update_installer_test.dart` e `update_now_test.dart` (ajustados); `test/site/site_shots_test.dart`; `docs-site/`, `.github/workflows/pages.yml`, README, DECISIONS (D-84, D-85, D-80 marcada), DISTRIBUICAO, CHANGELOG.
4. **Testes:** `dart format` sem mudanças; `flutter analyze` sem problemas; `flutter test` com **904 passando** e 9 pulados; `flutter build windows --release` compilou. Página conferida no Edge (sem interface) em 1280 px e em 375 px. **Teste real** com instaladores de teste (AppId próprio, `C:\dev\pe2e-run`, desinstalados depois; o seu Patrion não foi tocado), tempos a partir do clique:
   - app com o código da 1.9.2 → instalador novo: backup 0,5 s; instalador iniciado 0,6 s; app fechado 0,7 s (o instalador esperou 0 ms); instalação de 1,1 a 2,2 s; reaberto 2,3 s; janela da versão nova em 4,2 s, com o foco e por cima das outras;
   - app com o código novo (`/SILENT`) → instalador novo: janela do instalador em 1,1 s; instalação de 1,2 a 2,7 s; reaberto 2,8 s; janela em 4,5 s, com o foco e por cima das outras.
   - Antes da reabertura no `ssDone` com `AllowSetForegroundWindow`, o cenário `/SILENT` reabria sem o foco.
5. **Limitações:** a atualização 1.9.2 → 1.9.3 ainda roda o código da 1.9.2 (`/VERYSILENT`, sem a janela de progresso), mas o fechamento já não trava e a reabertura na frente vem do instalador e do app novos (primeiro cenário). A janela "por cima" foi conferida neste PC; o Windows pode, em casos raros (jogo em tela cheia, outra janela "sempre visível"), só piscar o ícone na barra de tarefas.
6. **Pendências:** o seu teste do "Atualizar agora" 1.9.2 → 1.9.3 e, na próxima versão, o fluxo com a janela do instalador.

### Correção do "Atualizar agora" — versão 1.9.2 (08/12/2026)

1. **Diagnóstico** (logs em `%APPDATA%\Patrion\logs`, pasta de backups e código): a etapa que parou foi o **fechamento do app**. Na tentativa das 14:31 UTC, o backup `pre-atualizacao` foi criado e o instalador iniciado em menos de 1 s, mas o app não fechou (continuou atualizando cotações até ser fechado à mão). O instalador esperou os 60 s, saiu sem instalar e "reabriu" o app, que só trouxe a janela para frente (`Outra instância pediu a janela`, 14:32:21). A tentativa das 16:35, com o app recém-aberto, levou 4 s e instalou a 1.9.1. O log do instalador da primeira tentativa foi sobrescrito pelo da segunda (mesmo nome). Causa, reproduzida em teste: `db.close()` do Drift nunca termina com uma consulta observada **pausada**, e o Riverpod pausa as das telas invisíveis; o `exit(0)` vinha depois dele (D-83).
2. **Implementado** (D-83): `AppDatabase.closeForExit` (fecha só a conexão, 5 s) e `exit(0)` sempre; etapas com tempo-limite (backup 3 min, abrir o instalador 30 s, fechar 15 s) e "Etapa N de 3" com "Cancelar" em todas (desabilitado só nos segundos em que o banco já está fechando; cancelar encerra o instalador já aberto); o app passa `/APPPID`; o instalador espera 30 s e fecha o `patrion.exe` pelo PID ou, para apps 1.9.1 e anteriores, pelo caminho do `/RELAUNCH`; se nem assim, sai sem instalar e sem reabrir; log do instalador com data e hora no nome, mostrado nas falhas.
3. **Arquivos:** `app_database.dart`, `update_installer.dart`, `update_task.dart`, `update_widgets.dart`, `providers.dart`, `patrion.iss`, `pubspec.yaml` e `app_info.dart` (1.9.2+15); testes novos em `test/data/db_close_for_exit_test.dart` (2), `update_installer_test.dart` (4), `update_now_test.dart` (2) e `installer_test.dart` (2); DECISIONS (D-83, D-80 marcada em parte), DISTRIBUICAO, CHANGELOG.
4. **Testes:** `dart format` sem mudanças; `flutter analyze` sem problemas; `flutter test` com **903 passando** e 8 pulados; `flutter build windows --release` compilou. **Teste real** com instaladores de teste (AppId próprio, sem atalhos nem associação, em `C:\dev\pe2e-run`, dados em pastas próprias; depois desinstalados e apagados; o seu Patrion não foi tocado), builds com um patch só de teste que lê a "Release" de uma pasta local e, 10 s depois de abrir, cria uma consulta observada pausada e aciona "Atualizar agora":
   - **A** (app 1.9.97 com o código antigo → 1.9.99): o app fez o backup, iniciou o instalador, registrou "fechando" e **travou**, como no seu caso. O instalador novo esperou 30 s, fechou o `patrion.exe` pelo caminho, instalou em 1,2 s e reabriu na 1.9.99 com as mesmas pastas.
   - **B** (app 1.9.98 corrigido → 1.9.99): fechou na hora ("Esperou o app fechar por 0 ms"); reaberto na 1.9.99 cerca de 3,5 s depois.
   - **C** (app aberto que não fecha, com `/APPPID`): fechado pelo PID depois de 30 s (`taskkill` código 0), instalado e reaberto.
   - **D** (app aberto, sem PID e com outro caminho): não fechou nada, saiu em 40 s com código 1, "atualização cancelada, nada foi instalado", sem reabrir; o app aberto seguiu intacto.
   - Não testados no app real (só nos testes de tela): o "Cancelar" no backup e na abertura do instalador e a mensagem de "não conseguiu fechar".
5. **Limitações:** a atualização **1.9.1 → 1.9.2** roda o código da 1.9.1: se travar ao fechar, a tela fica em "Fazendo o backup e abrindo o instalador" por cerca de 30 s até o instalador novo fechar o app (cenário A). O "Cancelar" e as etapas só existem a partir da 1.9.2. O bloqueio e a restauração continuam com `db.close()`, depois de desmontar as telas.
6. **Pendências:** o seu teste da 1.9.1 → 1.9.2 e, depois, da 1.9.2 para a próxima versão.

### Ajustes do IR — versão 1.9.1 (08/12/2026)

1. **Conferido na 1.9.0:** dos quatro ajustes pedidos, nenhum estava completo. O saldo de IRRF era calculado, mas só aparecia como nota na aba "Apuração mensal e DARF" (não na parte da declaração anual nem na exportação); a opção por país não existia (só um texto "confira"); o mínimo de R$ 1,00 era aplicado por venda (limitação registrada na parte B); não havia teste específico da isenção só para ações (o código já estava certo).
2. **Implementado** (D-82; FORMULAS §20.1, §20.2 e §20.4): IRRF de 0,005% com o mínimo de R$ 1,00 pela soma do mês em cada corretora (Lei 11.033/2004, art. 2º, §§ 4º a 6º; a primeira versão, por dia, estava errada e foi corrigida depois de ler a lei); cartão "IRRF não compensado até dezembro" na aba Renda variável, com os meses, "Copiar" e tabela no CSV/PDF; países com acordo ou reciprocidade nas Configurações do IR (EUA marcado por padrão; configuração antiga fica com os EUA), com o imposto de outros países separado e sem dedução; teste da isenção só para ações.
3. **Arquivos:** `monthly_tax.dart` (`IrrfYear`, IRRF por nota, imposto do exterior por país), `tax_settings.dart` (`creditCountries`), `irpf_rules.dart` (`withholdingMinimum`), `irpf_export.dart`, `tax_screen.dart`, `tax_monthly_tab.dart`; testes em `test/domain/tax/monthly_tax_test.dart` (5 novos) e `test/presentation/tax_monthly_test.dart` (1 novo).
4. **Testes** (dados fictícios, datas fixas): `dart format` sem mudanças; `flutter analyze` sem problemas; `flutter test` com **893 passando** e 8 pulados; `flutter build windows --release` compilou. Não abri o `.exe` com dados.
5. **Fontes** (consultadas em 08/12/2026; lista com links na D-82): a Lei 11.033/2004 (Planalto) e o Perguntas e Respostas IRPF 2026 (PDF oficial) foram lidos. A IN RFB 1.585/2015 e o AD SRF 28/2000 não abriram no site de normas da Receita. O AD foi lido numa transcrição não oficial, e a vigência dele não foi confirmada.
6. **Pendências:** o seu teste; confirmar no navegador a vigência do AD SRF 28/2000 em normas.receita.fazenda.gov.br. Versão 1.9.1: push do `main` e tag `v1.9.1` (Release em rascunho, a publicar por você).

### M-14 reativado (atualizar com um clique) e versão pelo SemVer — versão 1.9.0 (08/12/2026)

1. **Implementado:**
   - **Por que o app ofereceu a 1.7.1** (D-81): o verificador consultava `/releases/latest`, e o GitHub marca como "Latest" a Release publicada por último. A 1.8.0 foi publicada em 06/12 e a 1.7.1 em 08/12 (11:35 UTC): a 1.7.1 virou "Latest". Agora o app lê `/releases?per_page=30` e escolhe a maior versão SemVer publicada (sem rascunhos; pré-lançamentos só com a opção). O link fixo do README ainda depende da "Latest" (ver pendências).
   - **Atualizar agora** (D-80), em Configurações > Sobre e no aviso do Início (no lugar de "Abrir página de download"): baixa `SHA256SUMS.txt` e `Patrion-instalador.exe` só de `https://github.com/LuccaBueno/patrion/releases/download/…`, com progresso (MB e %) e "Cancelar"; confere o SHA-256 (se não bater, apaga e mostra o erro); faz o backup `pre-atualizacao` em `%APPDATA%\Patrion\backups`; grava o pedido; inicia o instalador com `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS /WAITAPP /LOG=… /RELAUNCH=…`; fecha o banco e o app.
   - **Instalador** (`patrion.iss`): `/WAITAPP` espera até 60 s o app soltar o mutex; `DeinitializeSetup` reabre o app também em modo silencioso, com `--data-dir`/`--cache-dir` iguais. Continua por usuário, sem administrador. Marcador `patrion.instalado` só na instalação (a portátil mostra "Abrir página de download").
   - **Reabertura:** "Atualizado para a versão X" com as novidades (uma vez), ou "não foi concluída", com o log e "Abrir página de download".
   - **Notas formatadas:** Markdown próprio (`widgets/markdown_text.dart`), sem "##", "**" nem tabelas cruas; as seções fixas do modelo da Release não aparecem no app.
   - **Falhas** (sem internet, download incompleto, hash errado, instalador que não inicia, backup que falha): nada é instalado, a versão atual continua e a tela oferece "Abrir página de download".
   - `build_release.ps1` passa a gerar `Patrion-instalador.exe` e a pôr a soma dele no `SHA256SUMS.txt`; o workflow só publica.
2. **Arquivos:** novos `lib/application/updates/update_installer.dart`, `lib/infrastructure/updates/github_release_downloads.dart`, `lib/presentation/services/update_task.dart`, `lib/presentation/widgets/markdown_text.dart`, `installer/patrion.instalado`; alterados `github_release_feed.dart`, `update_widgets.dart`, `providers.dart`, `session_host.dart`, `main.dart`, `backup_metadata.dart` (`pre-atualizacao`), `app_info.dart`, `pubspec.yaml` (1.9.0+13), `patrion.iss`, `RELEASE_TEMPLATE.md`, `build_release.ps1`, `release.yml`. Testes novos: `test/application/updates/update_installer_test.dart`, `test/infrastructure/updates/github_release_downloads_test.dart`, `test/presentation/update_now_test.dart`, `test/presentation/widgets/markdown_text_test.dart`; alterados `github_release_feed_test.dart` e `installer_test.dart`. Docs: DECISIONS (D-80, D-81), SPEC §19, DISTRIBUICAO, ARQUITETURA, MUDANCAS, CHANGELOG e este arquivo.
3. **Testes** (servidor e arquivos falsos, sem baixar nada real; relógio fixo): `dart format` sem mudanças; `flutter analyze` sem problemas; `flutter test` com **887 passando** e 8 pulados (capturas manuais); `flutter build windows --release` compilou. Cobertos: maior versão SemVer (caso 1.7.1 x 1.8.0, 1.10.0 > 1.9.0, pré-lançamentos), só baixar das Releases do repositório, redirecionamentos, hash errado (apaga, não instala), download incompleto, cancelado, sem internet, backup antes do instalador, argumentos silenciosos, resultado na reabertura, notas sem "##" e versão portátil. **Teste real do instalador** (Inno Setup, com AppId, mutex e nome próprios, sem associação, em pasta temporária, depois desinstalado): com o "app" segurando o mutex, o instalador iniciado como o app faz esperou 2 s, instalou em modo silencioso e reabriu o `.exe` com `--data-dir "C:\pasta com espaco\dados"` e `--cache-dir`. O seu Patrion instalado não foi tocado. Não abri o `.exe` da 1.9.0 com dados.
4. **Limitações:**
   - O hash vem da própria Release: detecta download corrompido ou incompleto, não adulteração por quem controlar a conta do GitHub (sem assinatura, por sua decisão).
   - A atualização real entre duas versões publicadas só pode ser feita a partir da 1.9.0 (a 1.8.0 não tem o botão): o primeiro teste real é 1.9.0 → 1.9.1 ou outra versão futura.
   - Instalação "para todos os usuários" (administrador) feita antes: o instalador silencioso pode pedir o UAC.
   - Se o app não fechar em 60 s, o instalador sai sem instalar e reabre a versão atual (caminho não executado no teste real, só na lógica).
5. **Pendências:** o primeiro "Atualizar agora" real quando houver uma versão depois da 1.9.0. Publicação conferida em 08/12/2026: a 1.9.0 é a "Latest" (lista de Releases e API `releases/latest`), e o link do README (`releases/latest/download/Patrion-instalador.exe`) entrega um arquivo com o SHA-256 `5421ba59…65a88`, o mesmo do `Patrion-1.9.0-instalador.exe` no `SHA256SUMS.txt`. Ao publicar uma correção de versão antiga depois de uma mais nova, desmarcar "Set as the latest release".
6. **Como testar:** instale a 1.9.0 pelo instalador; em Configurações > Sobre confira "Versão instalada: 1.9.0" e "Mais recente publicada"; as notas sem "##". Sem internet, "Verificar agora" e "Atualizar agora" não travam. O teste real do botão fica para a próxima versão.

### IR: ajustes da parte A e parte B (08/12/2026; sem versão)

1. **Implementado** (um commit por item):
   - **Ajuste 1, exterior em reais** (`7244061`, D-75): as operações em moeda estrangeira são convertidas pela PTAX de venda do Banco Central na data de cada fato (P&R 474; Lei 14.754/2023, art. 15). O imposto pago lá fora usa a PTAX de compra (art. 4º, § 2º). O valor em US$ aparece junto. Sem PTAX guardada, o ativo fica na moeda original e o botão "Baixar PTAX" busca o período. Cripto em exchange de fora vira bem no exterior.
   - **Ajuste 2, tipo de ETF** (`5b948a2`, D-76): campo no cadastro do ativo; 07.06 (renda variável) ou 07.08 (renda fixa). **O código 07.09 não existe** na tabela do IRPF2026; o ETF de renda variável é o 07.06. O ETF de renda fixa sai da renda variável.
   - **Ajuste 3, day trade no limite** (`c82ee98`, D-77): opção em Configurações do IR (engrenagem), ligada por padrão.
   - **Parte B, motor** (`8a8d50d`, D-78): grupos comuns (15%), day trade (20%) e FII (20%), cada um com os seus prejuízos; isenção de ações com o prejuízo de mês isento compensando; IRRF lançado ou calculado, com saldo dentro do ano; DARF 6015 abaixo de R$ 10 acumulando; vencimento no último dia útil do mês seguinte; cripto no Brasil (R$ 35 mil, alíquotas progressivas, DARF 4600); exterior pela Lei 14.754/2023 (15% no ajuste, perdas para os anos seguintes, dedução do imposto pago lá fora).
   - **Parte B, telas** (`54055b7`, D-79): abas "Apuração mensal e DARF" (com "pago/não pago", "Copiar" e vencidos) e "Exterior"; prejuízos de antes do app nas configurações; menu "Exportar" no cabeçalho.
2. **Arquivos:** novos `lib/domain/tax/brl_conversion.dart`, `monthly_tax.dart`, `tax_settings.dart`; `lib/application/tax/darf_payments.dart`, `tax_settings_preferences.dart`; `lib/presentation/screens/tax/tax_monthly_tab.dart`. Alterados `irpf_rules.dart` (FII, cripto, DARF mínimo e exterior), `irpf_report.dart`, `irpf_service.dart`, `irpf_export.dart`, `tax_ids_preferences.dart`, `market_repository.dart` (`ptaxRates`), `market_data_service.dart` (`downloadPtax`), `providers.dart`, `tax_screen.dart` e `registry_dialogs.dart`. Testes novos: `test/domain/tax/brl_conversion_test.dart` (4), `monthly_tax_test.dart` (10), `test/application/tax/tax_ids_preferences_test.dart` (1), `test/presentation/etf_kind_test.dart` (1), `tax_monthly_test.dart` (2); outros em `irpf_report_test.dart` e `tax_screen_test.dart`. Docs: DECISIONS D-75 a D-79, FORMULAS §19.4 e §20, CHANGELOG e este arquivo.
3. **Testes** (dados fictícios, datas e relógio fixos): `dart format` sem mudanças; `flutter analyze` sem problemas; `flutter test` com **838 passando** e 8 pulados (capturas manuais); `flutter build windows --release` compilou. Não abri o `.exe` com dados.
4. **Limitações:**
   - IRRF calculado: o limite de R$ 1,00 do 0,005% é aplicado por venda (a retenção real é por nota).
   - Dia sem PTAX: vale a do último dia anterior com cotação (até 7 dias), a conferir.
   - Exterior: a dedução do imposto pago lá fora não verifica acordo ou reciprocidade com o país.
   - Cripto: a soma de "alienações em partes" para a faixa progressiva não foi feita (só importa acima de R$ 5 milhões).
   - Anos antes de 2025 usam as regras de 2025 para levar os prejuízos; o vencimento ignora feriados estaduais e municipais.
   - O texto literal da Lei 9.430/1996, art. 68, não foi lido (só o resumo da página do Planalto); a Ajuda do IRPF2026 confirma o mínimo de R$ 10,00.
   - O app não emite o DARF nem calcula multa e juros (Sicalc).
5. **Pendências:** o seu teste; o IRPF2027 da Receita, para confirmar as regras de 2026.
6. **Como testar:** `flutter run -d windows` (ou `build\windows\x64\runner\Release\patrion.exe`) numa **cópia** da pasta de dados; roteiro na resposta desta sessão.

### IR parte A — declaração anual (07/12/2026; sem versão)

1. **Implementado** (D-74; FORMULAS §19):
   - Tela **Imposto (IR)** no menu, com o aviso fixo "Confira com o informe da corretora e com a Receita" e a escolha do ano-calendário (2025 e 2026).
   - **Bens e Direitos** em 31/12, pela apuração por CPF: grupo e código, CNPJ pedido (emissora, fundo ou custodiante), código de negociação, discriminação pronta, situação em 31/12 do ano anterior e do ano, avisos (moeda estrangeira, código a conferir, valor abaixo do obrigatório). CNPJs editáveis e validados (inclusive o alfanumérico), guardados em `shared_settings` (`tax.cnpjs`), sem mudança de schema.
   - **Rendimentos** por fonte pagadora: dividendos (isentos, 09), FII (isentos, 99), JCP (exclusiva, 10) e "sem classificação automática", com bruto, imposto retido e líquido.
   - **Renda variável:** lucro isento de ações (linha 20) mês a mês, com o limite de R$ 20.000, e o resumo por mês em ações, day trade, FII, ETF, BDR, exterior e cripto.
   - "Copiar" em cada linha; exportação em CSV (UTF-8 com BOM, ponto e vírgula) e PDF (pacote `pdf` 3.13.1, aprovado na D-02).
   - Regras por ano num único arquivo (`lib/domain/tax/irpf_rules.dart`), conferidas em 07/12/2026 no programa IRPF2026 v1.5, no "Perguntas e Respostas IRPF 2026", na Lei 15.270/2025 e na LC 224/2025. 2026 fica marcado como provisório até a Receita publicar o IRPF2027.
2. **Arquivos:** novos `lib/domain/tax/irpf_rules.dart`, `irpf_report.dart`, `cnpj.dart`; `lib/application/tax/irpf_service.dart`, `irpf_export.dart`, `tax_ids_preferences.dart`; `lib/infrastructure/reports/irpf_pdf.dart`; `lib/presentation/screens/tax/tax_screen.dart`. Alterados `providers.dart`, `app_router.dart` (rota `/imposto-de-renda` e item "Imposto (IR)" no menu), `pubspec.yaml` e `pubspec.lock` (`pdf`). Testes novos: `test/domain/tax/irpf_report_test.dart` (13) e `test/presentation/tax_screen_test.dart` (1); `app_test.dart` com o item novo do menu. Docs: DECISIONS (D-74), FORMULAS §19, REVISAO (N-1 parcial, N-11), CHANGELOG e este arquivo.
3. **Testes** (dados fictícios, datas e relógio fixos): `dart format` sem mudanças; `flutter analyze` sem problemas; `flutter test` com **818 passando** e 8 pulados (capturas manuais); `flutter build windows --release` compilou. O teste de tela cobre CNPJ inválido e válido, "Copiar" (texto conferido), exportação CSV e PDF (arquivo começa com `%PDF-`) e o aviso de 2026. Não abri o `.exe` com dados: a conferência visual fica para você.
4. **Limitações:**
   - Valores em moeda estrangeira (ações, ETFs e REITs do exterior) ficam na moeda original, com aviso; a conversão pela cotação de cada compra não foi feita.
   - Caixa e saldo em conta corrente não entram nos bens.
   - Proventos de BDR, ETF, exterior e juros ficam "sem classificação automática"; JCP declarado e não pago e bonificações (linha 18) não são tratados.
   - O limite de R$ 20.000 soma as vendas de day trade (critério conservador, D-74), a conferir com o contador.
   - ETF de renda fixa aparece como ETF de ações (07.06) com aviso para usar 07.08; o app não distingue os dois.
   - Só os anos 2025 e 2026 estão na tabela.
5. **Pendências:** a sua aprovação da parte A; depois, a parte B (apuração mensal por categoria, compensação de prejuízos, IRRF, DARF com código, vencimento e histórico de pagamento).
6. **Como testar:** `flutter run -d windows` (ou `build\windows\x64\runner\Release\patrion.exe`) numa **cópia** da pasta de dados; roteiro na resposta desta sessão.

### Revisão: itens I-3, I-7, I-5 e I-6 — versão 1.8.0 (06/12/2026)

1. **Implementado** (um commit por item, nesta ordem de prioridade):
   - **I-3, apuração por CPF** (`e739115`): o motor ganhou `PositionScope`. "Por CPF" soma as contas num único estoque por ativo de renda variável e cripto (preço médio único, como a Receita); renda fixa, Tesouro, produtos bancários e caixa continuam por conta. O day trade continua casado dentro de cada corretora (IN RFB 1.585/2015, art. 65, § 1º) e é somado no CPF. Cada resultado vira um `Realization`; `RealizedReport` soma por moeda, mês, ativo e conta. Aba **Realizado** no Painel com "Por CPF (IR)" e "Por corretora", filtro de ano, totais (operações comuns e day trade) e tabelas por mês, por ativo (com o preço médio do CPF) e por corretora. Na página do ativo, o preço médio e o lucro por CPF aparecem na nota dos cartões quando diferem. FORMULAS §1.6; D-70.
   - **I-7, desempenho** (`442a1d8`): `PortfolioEngine` (motor incremental) na evolução patrimonial e nos proventos sugeridos; `_everPriced` por conjunto; XIRR com fluxos agrupados por data e desconto por potências de `(1+r)^(−1/365)`; retrato da carteira (já com as TIRs e o livro por CPF), proventos e save (gerar, ler e planejar a mesclagem) em `Isolate.run`; o save não decodifica mais o arquivo só para ler o manifesto; Operações com 100 linhas por página e busca com atraso de 200 ms. D-71.
   - **I-5, pasta copiada** (`e78198a`): impressão do computador (SHA-256 de `MachineGuid|nome`) em `dev_settings`; banco vindo de outro PC ganha `device_id` novo com o último HLC preservado; a restauração grava a impressão deste PC. Sem mudança de schema. D-72; SINCRONIZACAO.md.
   - **I-6, classe diferente nos dois PCs** (`368747f`): chave natural `símbolo|mercado` nos mercados com ticker (B3, NYSE, NASDAQ, OTC, cripto); vale a classe do registro alterado por último; o cadastro recusa o mesmo ticker com outra classe. Sem mudança de schema; a 1.7.1 lê o resultado. D-73.
2. **Arquivos:** novos `lib/domain/tax/realized_report.dart`, `lib/presentation/screens/performance/realized_tab.dart`, `lib/infrastructure/system/machine_fingerprint.dart`; alterados `portfolio_calculator.dart`, `wealth_history.dart`, `passive_income.dart`, `cash_flow.dart`, `entities.dart`, `invsave_codec.dart`, `natural_keys.dart`, `portfolio_query.dart`, `passive_income_service.dart`, `save_service.dart`, `registry_service.dart`, `device_identity_store.dart`, `app_session.dart`, `providers.dart`, `dashboard_screen.dart`, `asset_detail_screen.dart`, `operations_screen.dart`. Testes novos: `test/domain/tax/tax_ledger_test.dart` (8), `test/presentation/realized_tab_test.dart` (1), `test/performance/large_portfolio_test.dart` (6), `test/application/isolates_test.dart` (3), `test/data/sync/device_copy_test.dart` (4), `test/application/sync/asset_class_merge_test.dart` (4); `app_test.dart` e `sync_pc.dart` ajustados. Docs: FORMULAS (§1, §1.5, §1.6, §7), DECISIONS (D-70 a D-73), SINCRONIZACAO, BANCO, REVISAO, CHANGELOG ("Não lançado") e este arquivo.
3. **Testes** (dados fictícios, datas e relógios fixos): `dart format` sem mudanças; `flutter analyze` sem problemas; `flutter test` com **804 passando** e 8 pulados (capturas manuais); `flutter build windows --release` compilou. O `.exe` abriu numa pasta de dados vazia no scratchpad e o log não mostrou erro (não vi a tela). Medido no teste de desempenho (6.492 operações, 20 ativos, 3 contas, 10 anos de fechamentos): evolução patrimonial em 0,3 a 0,6 s (o recálculo antigo levaria cerca de 46 s, por amostragem); XIRR de 2,6 mil datas de 1,6 s para 0,26 s; retrato com as seis TIRs em cerca de 1,7 s, fora da tela; proventos em 0,2 s.
4. **Limitações:**
   - A apuração por CPF é um auxílio: sem alíquotas, isenção de R$ 20 mil, compensação de prejuízos nem IRRF (N-2). A regra do day trade por corretora deve ser conferida no ano-base.
   - A Carteira e o Painel (Visão geral) continuam por corretora; o CPF aparece na aba Realizado e nas notas da página do ativo.
   - Pasta copiada **antes** desta versão não é detectada (D-72); renomear o PC troca o `device_id` (inofensivo).
   - Ativos repetidos que já existam num banco só são unificados na próxima importação de um save.
   - A tabela de Operações é paginada, não virtualizada; a página do ativo também pagina.
   - C-1 (dados no histórico do Git) continua dependendo de decisão sua; não mexi.
   - Não conferi as telas no app real com dados: aba Realizado, paginação e o tempo percebido ficam para você.
5. **Pendências:** C-1 (decisão sua); as melhorias M-1 a M-22; N-1 e N-2 (IR), que agora têm a base do livro por CPF.
6. **Como testar:** `flutter run -d windows` (ou `build\windows\x64\runner\Release\patrion.exe`) numa **cópia** da pasta de dados; ver o roteiro no fim da resposta desta sessão e abaixo:
   - Painel → aba **Realizado**: com o mesmo ativo em duas corretoras e uma venda, "Por CPF (IR)" usa o preço médio somado e "Por corretora" o da corretora; troque o ano; confira que o total por corretora bate com o "Lucro realizado" da Visão geral.
   - Página de um ativo em duas corretoras com venda: a nota "Por CPF (IR)" nos cartões de preço médio e lucro realizado.
   - Operações: com mais de 100 lançamentos, "anterior/próxima", contagem, busca (espera ~0,2 s), filtros e ordenação voltando à página 1.
   - Painel e Renda passiva com muitos lançamentos: a tela não deve travar enquanto calcula.
   - Sincronizar: gerar um save, importar no outro PC e conferir a prévia (agora calculada fora da tela).
   - Cadastrar um ticker que já existe com outra classe: deve recusar com a mensagem de editar o existente.

### Revisão: itens I-1, I-2, I-4 e I-8 — versão 1.7.1 (05/12/2026)

1. **Implementado** (um commit por item):
   - **I-1, "Hoje"** (`a889c37`): cada posição guarda as compras e vendas do último dia com negociação (`DayActivity`). A variação do dia soma a quantidade da véspera × (cotação − fechamento anterior), as compras do dia a partir do preço pago e as vendas do dia até o preço de venda (`DayMove`). Um ativo vendido todo no dia continua no "Hoje". FORMULAS §2.4 e §3.1.
   - **I-2, ordem no mesmo dia e day trade** (`f539211`): no mesmo dia, as operações seguem o grupo do tipo (`OperationType.sameDayRank`: compras antes de vendas) e só depois a ordem de criação, no motor e na prévia da importação da B3. Compra e venda do mesmo ativo, na mesma conta e no mesmo dia, são apuradas como day trade pelos preços médios do dia, sem mexer no preço médio do estoque (`Position.dayTradePnl`, `PortfolioState.dayTrades`). FORMULAS §1.1 e §1.5; D-68.
   - **I-8, precisão do desdobramento** (`e0d76b3`): `Splits.apply` é a única conta da quantidade depois de desdobramento ou grupamento, usada pelo motor e pela prévia da B3 (antes, 20 contra 10 casas). FORMULAS §1.3 e §15.
   - **I-4, eventos pendentes** (`a238496`): desdobramentos, grupamentos e bonificações já baixados da B3 e não lançados aparecem no Painel e na página do ativo, com proporção, data ex, quantidade antes e depois e aviso de fração. "Lançar" abre o editor de operações preenchido; nada é gravado sem confirmação. FORMULAS §12.1; D-69.
2. **Arquivos:** novos `lib/domain/portfolio/splits.dart`, `corporate_actions.dart`, `lib/application/portfolio/corporate_action_service.dart` e `lib/presentation/screens/portfolio/pending_events_card.dart`. Alterados: `portfolio_calculator.dart`, `holdings.dart`, `dashboard_metrics.dart`, `portfolio_valuation.dart`, `entities.dart`, `operation_type.dart`, `b3_import_plan.dart`, `operation_dialogs.dart` (modelo de operação nova), `providers.dart`, Painel e página do ativo. Documentos: FORMULAS, DECISIONS (D-68 e D-69), CHANGELOG, REVISAO (itens marcados como resolvidos) e este arquivo.
3. **Testes** (dados fictícios, datas fixas; telas com o relógio falso de 17/10/2026): novos `test/domain/portfolio/day_change_test.dart` (10), `same_day_order_test.dart` (11, inclusive as 24 ordens de digitação de um dia), `splits_test.dart` (3), `corporate_actions_test.dart` (9) e `test/presentation/pending_events_test.dart` (2), além de 3 testes novos em `b3_import_plan_test.dart` (os dois de precisão falham com a conta antiga, conferido). `dart format` sem mudanças; `flutter analyze` sem problemas; `flutter test` com **775 passando** e 8 pulados (capturas manuais); `flutter build windows --release` compilou.
4. **Limitações:**
   - O day trade é apurado por conta; a Receita apura por CPF (I-3).
   - Ajuste posterior (mesmo dia): desdobramento, grupamento e bonificação valem antes das operações da data ex (quem compra na data ex não tem direito), no motor e na prévia da B3 (D-68). Um evento já importado no mesmo dia de uma compra do mesmo ativo pode precisar de correção da proporção.
   - Bonificação: o custo atribuído e a fração ficam com você (a fonte da B3 usada não traz o custo). A fração de grupamento também.
   - Sem alerta de salto na série não ajustada (parte da correção sugerida em I-4).
   - Não executei o app: a conferência visual do cartão "Eventos pendentes" e do "Hoje" ficou para você.
5. **Pendências:** os outros itens da revisão (C-1 a decidir, I-3, I-5, I-6, I-7 e as melhorias).
6. **Como testar:** `flutter run -d windows` (ou `build\windows\x64\runner\Release\patrion.exe`) numa cópia de teste dos dados:
   - compre hoje um ativo com cotação e confira que o "Hoje" do Painel não mostra ganho pela compra (só a diferença entre a cotação e o preço pago);
   - lance no mesmo dia uma venda e depois uma compra do mesmo ativo e confira que o preço médio fica igual ao de lançar na ordem inversa;
   - num ativo da B3 com desdobramento ou bonificação baixados em Fontes de dados e não lançados, confira o cartão "Eventos pendentes" no Painel e na página do ativo, clique em "Lançar", confira os campos e salve;
   - refaça uma prévia de importação da B3 com um grupamento já registrado e confira que não aparece saldo inicial residual.

### Rascunhos antigos, tag v1.7.0 e correção do "Hoje" (28/11/2026; sem versão nova)

- Você testou a 1.7.0 e aprovou. Com a sua autorização, apaguei as Releases em rascunho da 1.5.0 e da 1.6.0; as tags `v1.5.0` e `v1.6.0` continuam no GitHub. Criei a tag anotada `v1.7.0` em `335e670` (CI verde) e a enviei, o que disparou o workflow `Release`.
- **"Hoje" oscilando (uma queda forte e, minutos depois, uma pequena alta): era bug.** Na cópia de teste, um único ativo de cripto (ATIVO1) é quase toda a carteira. Ao reabrir em 28/11, a cotação da Binance de 28/11 chegou em segundos, mas o último fechamento guardado era de 19/11, porque os de 20 a 27/11 só chegaram com o histórico, minutos depois. A variação do dia comparava 28/11 com 19/11. Conferi com os dados guardados da cópia de 20/11.
- Correção (`MarketPricing.withReferences` e `isPreviousSession`; FORMULAS §2.4): o fechamento da variação do dia precisa ser o do pregão imediatamente anterior. Em cripto, é o dia anterior; na B3, o dia útil anterior pelo calendário; na NYSE e na Nasdaq, até 4 dias corridos antes. Sem ele, o ativo fica sem a variação do dia e o "Hoje" aparece como parcial. A correção vale também na Carteira, na página do ativo e em Maiores altas e baixas. Está em "Não lançado" no CHANGELOG e não entra na tag 1.7.0.
- **Testes:** `dart format` sem mudanças; `flutter analyze` sem problemas; `flutter test` com 737 testes passando (2 novos em `test/domain/market/previous_session_test.dart`, com as cotações de mercado do caso encontrado); `flutter build windows --release` compilou.

### Fase 10 — projeções e simuladores — versão 1.7.0 (28/11/2026)

1. **Implementado** (SPEC §13.7 e §14, sem redução; DECISIONS D-67; FORMULAS §17 e §18):
   - Aba **Projeção** na página da carteira hipotética:
     - prazo de 1, 3, 5, 10, 20 ou 30 anos, ou outro;
     - capital inicial e valores nominais ou em dinheiro de hoje;
     - composição, aportes e saques, rebalanceamento e proventos vindos da carteira.
   - Cenários pessimista, base e otimista editáveis, mais personalizados (até 5): retorno por classe ou por ativo, inflação, caixa, câmbio, proventos pagos, taxa de administração, custo por operação e IR no resgate. Começam com premissas de exemplo, marcadas como tal, e ficam guardados em `hypo_scenarios`.
   - Resultado da projeção: gráfico por cenário com o aplicado e uma tabela com final, real, ganho, custos, IR estimado e líquido.
   - Aba **Simuladores** em Simulações: juros compostos, aposentadoria e independência financeira, metas e comparador de investimentos. As premissas podem ser guardadas com nome e abertas depois.
   - CDI do último dia e IPCA de 12 meses guardados aparecem como referência, com data e fonte. Só entram na conta com "Usar".
   - Sem mudança de schema. Projeções não gravam em `hypo_runs`, porque a 1.6.0 no outro PC leria essas linhas como backtest (D-67).
2. **Arquivos:**
   - Novos: `lib/domain/projection/projection.dart`, `lib/domain/simulators/` (`annuity`, `compound_interest`, `retirement`, `goal`, `comparator`), `lib/application/projection/projection_service.dart`, `lib/application/simulators/` (`reference_rates`, `simulator_presets`), `lib/presentation/screens/projection/projection_tab.dart` e `lib/presentation/screens/simulators/` (hub, quatro telas, peças comuns).
   - Alterados: `hypo_repositories.dart` (repositório de `hypo_scenarios`), `hypo_portfolio_service.dart` (duplicar e excluir levam os cenários), `providers.dart`, `app_router.dart`, `hypo_list_screen.dart` (abas), `hypo_detail_screen.dart` (aba Projeção), `hypo_widgets.dart` (textos da faixa), `pubspec.yaml` (1.7.0+10), `app_info.dart`.
   - Testes novos: `test/domain/projection/projection_test.dart`, `test/domain/simulators/simulators_test.dart`, `test/application/projection/projection_service_test.dart` e `test/presentation/projection_simulators_test.dart`.
   - Docs: `SPEC.md`, `DECISIONS.md` (D-67), `FORMULAS.md` (§17 e §18), `BANCO.md`, `CHANGELOG.md`, `README.md`.
3. **Testes (resultados reais):**
   - `dart format` sem mudanças; `flutter analyze` sem problemas.
   - `flutter test` com **735 testes passando** (8 capturas manuais puladas), 46 deles novos: 18 da projeção, 19 dos simuladores, 4 de serviço (com a carteira real intocada) e 5 de tela.
   - `flutter build windows --release` compilou, com o `patrion.exe` na versão 1.7.0+10.
   - **CI verde** ([run 46106315637](https://github.com/LuccaBueno/patrion/actions/runs/46106315637), commit `e709d14`: formatação, análise, testes e build release).
   - **No app real** (build release no scratchpad com a cópia dos dados; o seu banco não foi tocado), em 1280 × 800 e tema escuro:
     - aba Simuladores;
     - juros compostos: R$ 225.801,28 para 10.000 + 1.000/mês a 10% em 10 anos, que bate com a conta à mão;
     - aposentadoria: necessário de R$ 2.384.221,09 para 10.000/mês por 30 anos a 3% reais;
     - metas e comparador: tabela inteira em 1280 px, com o maior líquido em destaque;
     - projeção de uma carteira hipotética de teste ("CARTEIRA H1"): base de R$ 28.394,21 = 10.000 × 1,11¹⁰.
   - O CDI e o IPCA reais da cópia apareceram com data e fonte.
   - Achados e corrigidos na conferência:
     - a dica de referência quebrava em três linhas;
     - o IPCA mensal aparecia como "01/10/2026";
     - a linha "Aplicado" quase sumia no tema escuro;
     - a página da carteira tinha duas faixas de aviso;
     - rótulos do comparador saíam cortados;
     - o diálogo de nome descartava o campo durante a animação (achado pelo teste).
4. **Problemas e limitações:**
   - IR simplificado: só no resgate final, sem IR das vendas do rebalanceamento e dos proventos, IOF, come-cotas nem a isenção de R$ 20 mil.
   - As premissas de exemplo são genéricas e precisam ser revisadas.
   - A aposentadoria é só em termos reais.
   - O tema claro não foi conferido por captura.
   - O gráfico da aposentadoria usa datas no eixo, não idades (a idade aparece nos números).
   - Na cópia de teste, o "Hoje" do Painel oscilou muito entre atualizações (uma queda forte e, depois, uma pequena alta) logo depois de reabrir com cotações de 8 dias antes. Parece ser a comparação com um fechamento antigo antes de a atualização terminar; não investiguei, porque é fora desta fase.
5. **Pendências:** publicar os rascunhos da 1.5.0 e da 1.6.0; tag e Release da 1.7.0 quando você pedir; F11 (resto: CSV e melhorias do save); Windows Hello (F5B).
6. **Como testar:** roteiro no relatório desta sessão.

### Release v1.6.0 em rascunho (28/11/2026)

- CI verde no `bbd9008` ([run 46102253460](https://github.com/LuccaBueno/patrion/actions/runs/46102253460)). A tag anotada `v1.6.0` foi criada e enviada com a sua autorização. O workflow `Release` terminou com sucesso ([run 46103046039](https://github.com/LuccaBueno/patrion/actions/runs/46103046039)).
- **Release em rascunho** com `Patrion-1.6.0-instalador.exe`, `Patrion-1.6.0-portatil.zip`, `Patrion-instalador.exe` e `SHA256SUMS.txt`: <https://github.com/LuccaBueno/patrion/releases/tag/untagged-2b904b80a3648e8e835a>. Falta a sua revisão e publicação.
- A tag `v1.5.0` já existia, com a Release em rascunho de 20/11/2026 (não mexi).
- O `dist\` local não foi regenerado nesta sessão; os arquivos publicados são os do workflow.

### Fase 9 — carteiras hipotéticas e backtest — versão 1.6.0 (20 a 28/11/2026)

1. **Implementado** (SPEC §13.1 a §13.6 e §13.9 a §13.11, sem redução; DECISIONS D-66; FORMULAS §16):
   - Menu **Simulações**: lista (com as arquivadas à parte), editor, página da carteira com as abas Composição, Backtest e Execuções, e Comparar.
   - Carteiras por percentual, valor ou quantidade; premissas (custos, frações, proventos reinvestidos ou retirados, IR do JCP, caixa); rebalanceamento periódico ou por banda; aportes e saques fixos, reajustados pelo IPCA ou em % do patrimônio; índices de comparação.
   - Motor de backtest puro, em `Decimal`, num isolate, sem look-ahead, com eventos e proventos guardados, câmbio pela PTAX e avisos de lacunas.
   - Execuções guardadas em `hypo_runs` (schema 5, migração só cria a tabela), com parâmetros, dados usados e impressão digital; "Refazer e conferir".
   - "Ativo fora da lista" (inclui no catálogo e baixa o histórico em segundo plano).
   - Nesta sessão: a cópia de uma carteira abre sem o resultado da original (regressão corrigida com `ValueKey` por carteira); o botão do canto dos cartões das simulações ("Ativo fora da lista", "Adicionar") fica alinhado à direita.
   - **Rolagem pela roda do mouse no editor:** conferida no app real e **não era defeito do app**. A ferramenta de teste da sessão anterior mandava a roda para a janela, mas o Flutter no Windows usa a posição do cursor real, que estava fora dela; até o Painel deixava de rolar assim. Com a janela de teste posicionada embaixo do cursor, a roda rolou o editor sobre o campo do ativo, o percentual e o título. Ficou um teste de regressão (`hypo_screens_test.dart`: a roda rola o editor sobre qualquer campo).
2. **Arquivos:** `lib/domain/hypothetical/`, `lib/application/hypothetical/`, `lib/data/repositories/hypo_repositories.dart`, `lib/data/db/` (tabela `hypo_runs`, schema 5, `drift_schemas/patrion/drift_schema_v5.json`), `lib/presentation/screens/hypothetical/`, `providers.dart`, `app_router.dart`, `registry_screen.dart`; testes `test/domain/hypothetical/backtest_test.dart`, `test/application/hypothetical/hypo_services_test.dart`, `test/presentation/hypo_screens_test.dart`, migração v5; `pubspec.yaml` (1.6.0+9), `app_info.dart`, `CHANGELOG.md`, `SPEC.md`, `DECISIONS.md`, `FORMULAS.md`, `BANCO.md`.
3. **Testes (resultados reais):** `dart format` aplicado; `flutter analyze` sem problemas; `flutter test` com **689 testes passando** (8 capturas manuais puladas); `flutter build windows --release` compilou. **No app real** (build release no scratchpad, com a cópia dos seus dados da sessão anterior; o seu banco não foi tocado), 1280 × 800, tema escuro: Composição de "CARTEIRA H1 (cópia)" (ATIVO2 com N cotas e ATIVO3 com M cotas), editor com a roda funcionando, backtest de 04/01/2021 a 27/11/2026 com os números, proventos, custos e as negociações teóricas.
4. **Problemas e limitações:** a fonte da B3 só traz 12 meses de rendimentos de FII (antes disso, aviso); IR sobre vendas não calculado; o caixa hipotético não rende; `hypo_scenarios` fica para a F10.
5. **Pendências:** tag e Release da 1.6.0 (pedidas nesta sessão); Fase 10.
6. **Como testar:** roteiro no relatório desta sessão.

### Release v1.5.0 em rascunho (20/11/2026)

- Estado no início da sessão: `main` igual a `origin/main` (`6e7baa0`), sem nada para enviar; CI verde ([run 43632086824](https://github.com/LuccaBueno/patrion/actions/runs/43632086824)).
- **Extratos reais da B3:** `C:\dev\patrion-dados-b3\` continua não existindo; a conferência do formato fica como pendência sua.
- `dist\` regenerado numa cópia limpa do `6e7baa0` (`C:\temp\p150`): `patrion.exe` 1.5.0+8, ZIP só com `Patrion\patrion.exe`, somas SHA-256 conferidas (instalador `48fc58f6…`, ZIP `1ee6a652…`). A remoção dos arquivos da 1.4.1 do `dist\` foi bloqueada de novo; eles continuam lá ao lado dos da 1.5.0.
- Tag anotada `v1.5.0` em `6e7baa0`, enviada com sua autorização. Workflow `Release` com sucesso ([run 44819317908](https://github.com/LuccaBueno/patrion/actions/runs/44819317908)) e **Release em rascunho** criada com `Patrion-1.5.0-instalador.exe`, `Patrion-1.5.0-portatil.zip`, `Patrion-instalador.exe` e `SHA256SUMS.txt`: <https://github.com/LuccaBueno/patrion/releases/tag/untagged-44ddf6501660294696b1>. Falta sua revisão e publicação.

### Importação dos extratos da B3 — versão 1.5.0 (14/11/2026)

1. **Implementado** (SPEC §17.1; DECISIONS D-65; FORMULAS §15):
   - Operações → **Importar da B3**: escolha de vários `.xlsx` de uma vez. O tipo de cada arquivo (Negociação, Movimentação ou Posição) é reconhecido pelo cabeçalho.
   - A prévia mostra os arquivos, o aviso de compras sem custos, os custodiantes (casados pelo nome ou a criar, com troca por um já cadastrado), os ativos novos, os saldos iniciais a substituir e os propostos, a conferência com a Posição, os lançamentos (novos e já registrados) e os não importados com o motivo. Nada é gravado antes de "Importar" e da confirmação.
   - Mapeamento aprovado, com os seus três ajustes:
     - Posição: saldo inicial com a diferença, na data do primeiro lançamento importado, com o preço a informar.
     - Eventos sem posição conhecida antes não entram.
     - Aviso de compras sem custos.
   - Duplicatas por contagem; linhas repetidas entre arquivos do mesmo tipo contam uma vez. Importar o mesmo arquivo de novo não grava nada.
   - Gravação: backup automático (`pre-importacao-b3`), uma transação, origem `csv_import` e conferência final da carteira (posição negativa cancela tudo).
   - IDs UUID v7 monotônicos, para a ordem do mesmo dia seguir a ordem gravada.
2. **Arquivos:**
   - Novos: `lib/domain/imports/` (`b3_statements.dart`, `b3_import_plan.dart`), `lib/infrastructure/imports/xlsx_reader.dart`, `lib/application/imports/b3_import_service.dart`, `lib/presentation/screens/imports/b3_import_screen.dart`.
   - Alterados: `core/ids/id_generator.dart`, `domain/backup/backup_metadata.dart`, `presentation/providers.dart`, `router/app_router.dart`, `operations_screen.dart`, `services/file_dialogs.dart` (`pickFiles`), `pubspec.yaml` (`xml` 7.1.0 direto; versão 1.5.0+8), `app_info.dart`.
   - Testes: `test/domain/imports/` (parser e prévia), `test/infrastructure/imports/xlsx_reader_test.dart`, `test/application/imports/b3_import_service_test.dart`, `test/presentation/b3_import_screen_test.dart`, `test/helpers/xlsx_builder.dart` (planilhas fictícias), `id_generator_test.dart`.
   - Docs: `SPEC.md`, `DECISIONS.md`, `FORMULAS.md`, `MUDANCAS.md`, `CHANGELOG.md`.
3. **Testes (resultados reais):** `dart format` aplicado; `flutter analyze` sem problemas; `flutter test` com **653 testes passando** (8 capturas manuais puladas); `flutter build windows --release` compilou, com o `patrion.exe` na versão 1.5.0+8. **CI verde** ([run 43630865961](https://github.com/LuccaBueno/patrion/actions/runs/43630865961), commit `5be4a14`; formatação, análise, testes e build release). Novos: 12 do leitor e parser, 18 da prévia, 6 do serviço com banco, 2 da tela e 1 dos ids.
4. **Problemas e limitações:**
   - **Formato não conferido com arquivos reais:** `C:\dev\patrion-dados-b3\` não existia durante a sessão. Os nomes de colunas e tipos são os do leiaute público da Área do Investidor. Se algo divergir, o arquivo aparece como "não reconhecido" ou o lançamento cai em "não importado", sem gravar errado.
   - O grupamento é esperado como **débito** da quantidade retirada; outro formato vai para "não importados".
   - Sem o extrato de Posição, não dá para saber se o histórico está completo: eventos usam a posição calculada e há um aviso na prévia.
   - O JCP entra pelo valor líquido (o extrato não traz o bruto).
   - Quando um evento fica de fora por histórico incompleto, o saldo inicial proposto (na data do primeiro lançamento) já está na quantidade de depois do evento.
   - Tesouro Direto, renda fixa, opções, subscrições, aluguel, frações, incorporação e cisão não são importados.
   - Não conferi a tela no app real, por captura.
5. **Pendências:** conferir com os seus arquivos reais; tag e Release da 1.5.0 quando você pedir; Fase 9; importação CSV genérica (resto da F11); Windows Hello (F5B).
6. **Como testar:** roteiro na resposta desta sessão.

### Conferência da 1.4.2 (14/11/2026)

- Release `v1.4.2` **publicada** em 11/11/2026 (não é rascunho nem pré-lançamento; marcada como "Latest"), com `Patrion-1.4.2-instalador.exe`, `Patrion-1.4.2-portatil.zip`, `Patrion-instalador.exe` e `SHA256SUMS.txt`. As Releases 1.4.0 e 1.4.1 também estão publicadas.
- O link `releases/latest/download/Patrion-instalador.exe` redireciona para `releases/download/v1.4.2/Patrion-instalador.exe` e entrega 14.433.667 bytes, com o mesmo tamanho e o mesmo SHA-256 (`df10a418…`) do `Patrion-1.4.2-instalador.exe`. O M-15 está cumprido.
- O README tem a seção "Baixar" no topo. A linha "Situação" ainda falava da 1.0.0 e foi atualizada.

### M-14 cancelado, correção do TWR e M-15 (10/11/2026; sem versão lançada)

1. **Implementado:**
   - M-14 desfeito (`ea518cc`, revert de `63654ee`) por decisão sua: o app continua só avisando da versão nova (D-64). O ambiente `release` do GitHub foi apagado; não havia segredo de assinatura.
   - Correção do TWR (`45dd101`) mantida; o D-63 e a entrada no CHANGELOG, que saíram com o revert, foram repostos.
   - M-15: o workflow `Release` publica também `Patrion-instalador.exe`; seção "Baixar" no topo do README; "About" do repositório apontando para `releases/latest` (feito com `gh repo edit`).
2. **Arquivos:** `.github/workflows/release.yml`, `README.md`, `CHANGELOG.md` (em "Não lançado"), `DECISIONS.md`, `DISTRIBUICAO.md`, `MUDANCAS.md`.
3. **Testes:** `dart format` sem mudanças; `flutter analyze` sem problemas; `flutter test` com 614 passando (8 capturas manuais puladas); `flutter build windows --release` compilou. O workflow de Release com a cópia ainda não rodou.
4. **Limitações:** o link do README só funciona depois da próxima Release **estável publicada**. Hoje a última publicada é a 1.4.1, que não tem a cópia, então o link dá 404.
5. **Pendências:** ~~decidir a versão e publicar~~ (saiu como 1.4.2, publicada em 11/11/2026); Fase 9.
6. **Como testar:** depois da próxima Release publicada, abra o link do README numa janela anônima e confira que ele baixa o instalador dessa versão.

### Ajuste M-13 — versão 1.4.1 (04/11/2026)

**Causa do BTC sem cotação:** no seu banco, o ativo estava como `market: B3`, `asset_class: crypto`. O "Adicionar ativo" gravava tudo na B3, e o cadastro completo, para onde ele mandava a cripto, abria com mercado B3 e não mudava ao escolher a classe Cripto. As fontes de cripto só atendem o mercado Cripto, as da B3 não conhecem o código, e o app não avisa "sem fonte" para ativos da B3. A falha era silenciosa.

1. **Implementado** (DECISIONS D-61; FORMULAS §14; SPEC §7):
   - Reconhecimento de cripto pelo código (Binance e CoinGecko), com mercado Cripto, cotação automática e histórico desde a listagem do par. A Binance passou a ser fonte de cotação, sem chave.
   - Classe Cripto só nos mercados Cripto ou Manual; o cadastro completo muda o mercado sozinho.
   - Quantidade com até 8 casas, sem arredondar; mais casas são recusadas.
   - "Informar valor total pago" (ligado em cripto) e "valor total recebido" na venda, com o preço unitário visível antes de salvar. O valor bruto exato fica gravado.
   - Unidade "0,01234567 BTC" na Carteira, página do ativo, Operações, visão Cripto e mensagens.
   - Tipos de custódia ao criar um custodiante, sem tabela nova nem migração; sugestões de cripto primeiro; "Agrupar por custodiante" e "Por custodiante" no Painel, com o tipo.
   - Botão "Corrigir para cotação automática" em "Dados do ativo", com o motivo.
   - `wallClockProvider`: telas e serviços leem o relógio injetado; o teste da cota da brapi usa data fixa (pedido durante a sessão).
2. **Arquivos (resumo):** `domain/` (`codes`, `entities`, `tickers`, `trade_total` novo, `provider_catalog`); `application/` (`market_data_service`, `history_backfill`, `portfolio_query`, `quick_add_service`, `registry_service`); `infrastructure/market/` (`global_providers`, `market_setup`); `presentation/` (`providers`, `add_asset_dialog`, `trade_dialog`, `custody_dialog`, `broker_field`, `total_paid` novo, `portfolio_screen`, `asset_detail_screen`, `class_views`, `operations_screen`, `dashboard_screen`, `wealth_chart`, `data_sources_screen`, `registry_dialogs`, `formatters`, `labels`, `common`); testes `crypto_test` e `trade_total_test` (novos), `providers_test`, `quick_add_service_test`, `data_sources_screen_test`, `portfolio_width_test`, `app_harness`; `pubspec.yaml` (1.4.1+6), `app_info.dart`, `CHANGELOG.md`, `SPEC.md`, `DECISIONS.md`, `FORMULAS.md`, `FONTES_DE_DADOS.md`, `DESENVOLVIMENTO.md`, `DISTRIBUICAO.md`, `MUDANCAS.md`.
3. **Testes (resultados reais):** `dart format` sem mudanças; `flutter analyze` sem problemas; `flutter test` com **606 testes passando** (8 capturas manuais puladas); `flutter build windows --release` compilou e o `patrion.exe` tem a versão 1.4.1+6. **CI verde** ([run 41904497024](https://github.com/LuccaBueno/patrion/actions/runs/41904497024), commit `e43f9d3`; formatação, análise, testes e build release).
   - Simulação de datas com o código final: 606 testes passando em 30/11/2026 (23h59), 31/12/2026 (23h30), 01/01/2027 (0h30), 03/01/2027 (23h30), 29/02/2028 e 15/06/2030.
   - **No app real** (build release copiado para o scratchpad, com uma cópia dos seus dados e cotações reais; a cópia foi apagada e o seu banco não mudou), janela de 1280 × 800, tema escuro, conferido por captura da janela:
     - O BTC mostrou "cadastrada no mercado B3"; o botão corrigiu: cotação da Binance, gráfico de 1 ano e a operação mantida.
     - ETH pelo diálogo, com 0,01234567 e R$ 6.789,00: "Preço unitário calculado: R$ 549.909,40"; custodiante novo "Carteira própria" (Autocustódia); "0,01234567 ETH" na Carteira e em Operações; R$ 6.789,00 exatos.
     - "Agrupar por custodiante" e a aba "Custodiante" do Painel com o tipo. Para ver as partes de baixo, aumentei a janela até 1280 × 1061.
     - Achados e corrigidos nessa conferência: o campo do custodiante perdia o texto depois da primeira letra (com teste de regressão), e o nome longo da Binance encolhia a linha da fonte na Carteira.
4. **Problemas e limitações:**
   - **Cripto cadastrada antes da correção:** o botão corrige o cadastro, não a operação. Se a quantidade lançada estiver errada (por exemplo, 1 unidade em vez de uma fração), edite a operação.
   - Moeda sem par em real na Binance (só na CoinGecko) tem cotação, mas não histórico diário.
   - O preço abaixo de R$ 1 só tem casas extras no preço calculado do formulário; nas outras telas, uma cripto muito barata ainda aparece como R$ 0,00.
   - Na legenda da rosca, nomes longos cortam o tipo ("Carteira própria (Autocustó…"); o título mostra o nome inteiro quando é o maior custodiante.
   - O tipo de um custodiante já existente não muda pelo novo campo; uma corretora já cadastrada continua Corretora e o tipo se ajusta em Cadastros.
   - Na cópia de teste, apareceu um "No ano" de milhares por cento no Painel. A causa provável é uma compra de cripto bem abaixo do mercado numa carteira pequena; não investiguei. Vale olhar depois de acertar a operação.
   - O tema claro não foi conferido por captura nesta sessão.
   - O `dist\` local continua com a 1.4.0. **Resolvido:** regenerado com a 1.4.1 (ver abaixo).
5. **Pendências:** publicar o rascunho da Release 1.4.1; Fase 9; importação CSV (F11); Windows Hello (F5B), antiga.
6. **Como testar:**
   1. Abra o BTC, vá em "Dados do ativo", leia o motivo e clique em "Corrigir para cotação automática". A cotação e o gráfico devem aparecer em alguns segundos.
   2. Se precisar, edite a operação do BTC com a quantidade real.
   3. Em "Adicionar ativo", digite `eth` e saia do campo: nome "Ethereum", classe Cripto e a corretora vazia.
   4. Informe `0,01234567`, um valor total e o custodiante novo "Carteira própria", com tipo Autocustódia. Confira o preço unitário antes de salvar.
   5. Confira "0,01234567 ETH" na Carteira, na página do ativo e em Operações.
   6. Teste `0.01234567` com ponto e um número com 9 casas, que deve ser recusado.
   7. Em Comprar e Vender da cripto, teste o valor total com custos.
   8. Na Carteira, use "Agrupar por custodiante". No Painel, abra a aba "Custodiante" da distribuição.
   9. Em "Adicionar ativo", confira que `ativo1` continua igual, sem a opção de valor total.

### Release v1.4.1 em rascunho (04/11/2026)

- Você testou a 1.4.1 e aprovou. O M-13 já estava marcado como feito em `docs/MUDANCAS.md` desde `705523b`, então essa marcação não precisou de alteração. O item M-14, que está no arquivo sem commit, ficou de fora do commit e do push.
- Push do `main` em `bca83b8`; CI verde ([run 41910344234](https://github.com/LuccaBueno/patrion/actions/runs/41910344234)).
- `dist\` regenerado numa cópia limpa do `bca83b8` (`patrion.exe` 1.4.1+6, sem `patrion.em-uso-*.exe` no ZIP, somas SHA-256 conferidas). O build falhou no scratchpad porque um caminho chegou a 260 caracteres; a cópia foi feita em `C:\temp\p141` e apagada depois.
- O `dist\` ainda tem o instalador e o ZIP da 1.4.0: a remoção foi bloqueada nesta sessão. `RELEASE_NOTES.md` e `SHA256SUMS.txt` são da 1.4.1.
- Tag anotada `v1.4.1` em `bca83b8`. Workflow `Release` com sucesso ([run 41912134747](https://github.com/LuccaBueno/patrion/actions/runs/41912134747)) e Release em rascunho criada, com instalador, ZIP e `SHA256SUMS.txt`.
- Os arquivos do `dist\` local não são os mesmos da Release (mesmo commit, builds diferentes); os publicados são os do workflow.
- A Release 1.4.0 já estava publicada e não foi alterada.

### Release v1.4.0 em rascunho (04/11/2026)

- `docs/MUDANCAS.md`: M-10 a M-12 marcados como feitos na 1.4.0. `dist\` regenerado (instalador, ZIP, somas e notas), numa cópia limpa do commit `9b24602`, porque o Patrion estava aberto em `build\windows\x64\runner\Release` e essa pasta tem o `patrion.em-uso-1.3.0.exe`, que entraria nos pacotes.
- O primeiro workflow da tag falhou nos testes ([run 41884628399](https://github.com/LuccaBueno/patrion/actions/runs/41884628399): 582 passaram, 3 falharam). Causa: testes com o relógio real e dados fixos de outubro; o app não tinha defeito.
- Correção (só em `test/`, `lib/` igual ao que foi testado): `AppHarness` usa o relógio falso no retrato da carteira por padrão, com o parâmetro `today` para outra data; `performance_screen_test`, `portfolio_screens_test` e o aviso de sincronização antiga em `sync_backup_screens_test` ficaram com data fixa.
- Com sua autorização, a tag `v1.4.0` foi movida de `9b24602` para `4c3d106`.
- **Testes (resultados reais):** `dart format` sem mudanças; `flutter analyze` sem problemas; `flutter test` com 585 testes passando (8 capturas manuais puladas). Simulação de datas: a suíte inteira passou (585) em 30/11/2026, 01/12/2026, 31/12/2026 (12h e 23h30), 01/01/2027 (0h30 e 12h), 02/01/2027, 03/01/2027 (domingo, 23h30), 01/03/2027 (0h30), 29/02/2028, 31/12/2028 (23h59) e 15/06/2030.
- **Como a simulação foi feita:** numa cópia descartável, fora do repositório, `DateTime.now()` e `const Clock()` foram trocados por um relógio deslocado (variável `SIM_NOW`). O relógio do Windows não foi alterado. A cópia deixou de fora `market_http`, `single_instance` e `key_file_store`, que medem durações reais e não datas de calendário.
- **Workflow:** [run 41894176294](https://github.com/LuccaBueno/patrion/actions/runs/41894176294) com sucesso. Release **em rascunho**, com instalador, ZIP e `SHA256SUMS.txt`; falta sua revisão e publicação.
- **Limitações:**
  - O teste da cota da brapi ainda usava a data real. **Resolvido no M-13.**
  - Os arquivos do `dist\` local vêm de `9b24602` e não são os mesmos da Release (mesmo `lib/`, builds diferentes); os publicados são os do workflow.

### Ajustes M-10 a M-12 (desde 24/10/2026)

Cada item tem um commit; o relatório completo está logo abaixo.

**Versão 1.4.0 — relatório final dos ajustes M-10 a M-12 (24/10/2026)**

1. **Implementado:** M-10 (a tela não pisca mais e o cálculo só roda de novo com dados novos), M-12 (uma definição de ganho, datas reais, CDI/IPCA não publicados e TIR curta com motivo, saldo inicial como aporte, todo "indisponível" com motivo) e M-11 (Painel com abas; Desempenho fora do menu; Visão geral enxuta; olho para ocultar valores). Detalhes em cada item abaixo.
2. **Arquivos (resumo):** os de cada item; na versão, `pubspec.yaml` (1.4.0+5), `core/config/app_info.dart`, `CHANGELOG.md`, `docs/SPEC.md` (§8 e §16), `DECISIONS.md` (D-58 a D-60), `FORMULAS.md` (§3.1, §3.4 e §11), `ARQUITETURA.md`, `DISTRIBUICAO.md`.
3. **Testes (resultados reais):** `dart format` sem mudanças; `flutter analyze` sem problemas; `flutter test` com **585 testes passando** (8 capturas manuais puladas sem as variáveis); `flutter build windows --release` compilou e o `patrion.exe` tem a versão 1.4.0+5. **CI verde** ([run 40125160124](https://github.com/LuccaBueno/patrion/actions/runs/40125160124), commit `fe5d162`; formatação, análise, testes e build release).
   - **No app real** (build release copiado para o scratchpad, com uma cópia dos seus dados; seus dados intocados), janela de 1280 × 800, conferido por captura da própria janela (cliques enviados à janela do app de teste; não usei o seu mouse):
     - M-10: na aba Rentabilidade, 60 capturas durante um "Atualizar agora" completo: a área de conteúdo mudou uma única vez (chegou cotação nova e o percentual mudou) e nenhum quadro mostrou indicador de carregamento; 40 capturas com a tela parada, todas iguais.
     - M-12: o mesmo ganho total no topo, no título do gráfico em "Tudo" e na linha "Carteira toda"; degrau do aplicado visível; "No ano +X%, desde <data>, início dos registros"; CDI, retorno real e TIR "indisponível" com o motivo no tooltip; altas e baixas com "fechamento de 22/10/2026".
     - M-11: menu sem Desempenho; abas Visão geral, Rentabilidade, Comparação e Risco; a Visão geral termina na 2ª tela; o olho ocultou os valores no Painel (inclusive eixos), na Carteira e em Operações e continuou oculto depois de fechar e abrir o app; temas escuro e claro.
     - Corrigido depois da conferência: o CDI "0,00%" que restava na tabela mês a mês, o motivo errado de índice não publicado na Comparação e o texto do centro da rosca encostando no anel (conferidos de novo no build final).
   - Observação: no começo da sessão, a janela de teste ficou em branco enquanto os monitores estavam desligados por inatividade (o Flutter não desenha sem a composição do Windows); as capturas acima foram feitas com a tela ligada.
4. **Problemas e limitações:**
   - O título do gráfico em "Tudo" repete o ganho total do topo de propósito (pedido do M-12); com o período padrão de 1 ano (carteiras com mais histórico), não repete.
   - Com o olho ligado, as cores e setas de ganho/perda e os percentuais continuam visíveis (só os valores em dinheiro somem); campos de formulário mostram os valores ao editar.
   - "Cabe em 2 telas" foi medido em 1280 × 800 com seus dados e no cenário do teste (com vencimentos); avisos no topo (atualização, sincronização antiga) somam altura.
   - Na sua carteira (2 dias de histórico), TIR, CDI e retorno real ficam indisponíveis até haver 30 dias e índices publicados — agora com o motivo.
   - O build substituiu `build\windows\x64\runner\Release`. O seu Patrion estava aberto por ali; para compilar, renomeei o executável em uso para `patrion.em-uso-1.3.0.exe` (o app aberto continuou funcionando). Abrindo pelo `patrion.exe`, já roda a 1.4.0; o arquivo renomeado pode ser apagado depois de fechar o app.
5. **Pendências:** Fase 9 (hipotéticas e backtest); importação CSV (F11); Windows Hello (F5B), antiga.
6. **Como testar:** roteiro na resposta desta sessão.

**M-10 — Desempenho piscando (concluído)** (DECISIONS D-58)

- Causa: no Riverpod 3, um `FutureProvider` que recalcula por mudança de dependência fica em `AsyncLoading` (com o valor anterior), e o `AsyncBody` trocava a tela inteira por um indicador de progresso; o retrato da carteira era refeito a cada gravação de mercado, então a evolução e o risco recalculavam em sequência durante a atualização e o histórico em segundo plano. A tela piscava e as abas voltavam ao início.
- Correção: `AsyncBody` e o cartão do risco ficam com os dados anteriores enquanto recalculam; o retrato descarta releituras com os mesmos dados (`PortfolioSnapshot.dataKey`/`holdingsKey`); o tique de mercado só conta quando o conteúdo das tabelas `mkt_` muda (`MarketRepository.contentVersion`); evolução e renda passiva observam só a `holdingsKey` e o tique. Painel, Carteira e Renda passiva usam o mesmo `AsyncBody` e os mesmos provedores.
- Corrigido junto: Sharpe e beta de 1 ano indisponíveis no fim de semana (de sexta a sexta são 364 dias; mínimo agora 360) e o teste de risco que dependia da data de hoje.
- Testes: `performance_screen_test.dart` ("M-10": o cálculo roda 1 vez na abertura, nenhuma ao trocar aba/período ou ao regravar os mesmos fechamentos, 1 vez com um fechamento novo; nenhum indicador de progresso por 16 s de tela aberta), `risk_test.dart` (364 dias).

**M-11 — Painel único com abas (concluído)** (DECISIONS D-60; SPEC §8 e §16)

- Desempenho saiu do menu (Painel, Carteira, Renda passiva, Operações). O Painel tem as abas Visão geral · Rentabilidade · Comparação · Risco (`/`, `/painel/rentabilidade`, `/painel/comparacao`, `/painel/risco`; `/desempenho` redireciona); o período vale nas três abas de desempenho.
- Visão geral: patrimônio grande com o (i) e o **olho**; linha ganho total · hoje · total aplicado; lucro realizado, proventos (12 meses) e TIR (com "no ano"); evolução; distribuição | aportes; proventos | altas e baixas; vencimentos; câmbio. Saíram "Mais números" e "Maiores posições" (o que só existia lá foi para o (i)). Títulos sem repetir valores; notas longas no (i).
- Olho: "R$ ••••" em todo o app (inclusive eixos e tooltips), lembrado neste PC; oculto na abertura até ler a preferência.
- Medido: com a cópia dos seus dados, a Visão geral rola 556 px numa área de 621 px (cabe em 2 telas); no teste (com vencimentos e 1 ano de histórico), também.
- Arquivos: `dashboard_screen.dart` (abas e Visão geral), `performance/performance_tabs.dart` (antes `performance_screen.dart`), `wealth_chart.dart`, `dashboard_charts.dart`, `app_router.dart`, `app_shell.dart`, `app.dart`, `formatters.dart`, `common.dart` (`InfoIcon`), `appearance_service.dart`, `providers.dart`.
- Testes: `dashboard_tabs_test.dart` (novo: abas e redirecionamento, período compartilhado; cabe em 2 telas com a Segoe UI e nenhum valor em reais repetido; o olho oculta tudo no Painel, Carteira, Renda passiva e Operações e fica gravado), `app_test.dart` (menu) e ajustes nos testes do Painel.

**M-12 — Números e rótulos (concluído)** (DECISIONS D-59; FORMULAS §3.1 e §3.4)

- Uma definição de ganho: **patrimônio − total aplicado + proventos**, no cartão "Ganho total", no título do gráfico em "Tudo" e na Carteira (linha "Carteira toda" nova); parcial, e dito, quando há posição sem preço.
- Gráfico: "Ganho de R$ X desde dd/mm/aaaa, início dos registros" em "Tudo"; "ganho no período" com os aportes à parte nos outros; degrau do total aplicado no meio entre os dias.
- Saldo inicial conta como aporte na data informada (texto coerente); "Rentabilidade no ano" e a aba Rentabilidade dizem a data real de início; altas e baixas dizem a data do fechamento de referência.
- CDI e IPCA do período até o último dia publicado, com a data; sem nenhum dia publicado, "indisponível" com o motivo (não mais 0,00%). A evolução lê as séries mensais desde 2 meses antes (o IPCA do mês anterior ficava de fora). TIR só com 30 dias, com o motivo.
- Todo "indisponível" tem motivo (`UnavailableText` exige o texto; `StatCard` sem valor exige `unavailableReason`).
- Com a cópia dos seus dados (renderização com os widgets do app): o mesmo ganho no cartão e no título do gráfico (antes, o gráfico mostrava um "Ganho de" menor e o título um "cresceu" que somava os aportes); "TWR desde <data>, início dos registros".
- Testes: `dashboard_numbers_test.dart` (novo: ganho igual no cartão, no gráfico em "Tudo" e na Carteira; degrau; datas; aportes; TIR, CDI e IPCA com motivo), `performance_report_test.dart`, `dashboard_metrics_test.dart`, ajustes em `dashboard_wealth_test.dart` e `portfolio_list_test.dart`.

### Fase 8 — Classes, benchmarks, risco e renda passiva (desde 23/10/2026)

Cada parte tem um commit; o relatório completo sai no fim (com a 1.3.0).

**Parte 1 — Desempenho → Rentabilidade (concluída)** (DECISIONS D-53; SPEC §8, §16 e §21; FORMULAS §3.4)

- Tela **Desempenho** no menu (`/desempenho`, entre Carteira e Operações), com a aba Rentabilidade.
- Períodos 1M, 3M, 6M, YTD, 1A (padrão), 3A, 5A, 10A, Tudo e Personalizado (datas "De" e "Até"); só aparecem os que os dados sustentam.
- Cartões do período: rentabilidade (TWR), CDI do mesmo intervalo com "% do CDI" e a diferença em p.p., retorno real (descontado o IPCA, com o mês até onde ele foi publicado), taxa anual equivalente (CAGR, só acima de um ano) e TIR do período (o equivalente do período em menos de um ano).
- Tabela mês × ano (o ano mais recente em cima): TWR de cada mês, do ano (em destaque) e acumulado; CDI do ano e % do CDI; anos parciais marcados com "*". Numa janela estreita, a célula reduz um pouco a fonte em vez de cortar.
- Uma fonte só: o índice do TWR da evolução patrimonial do Painel (D-51). O cartão de número do Painel virou o widget comum `StatCard`.
- Arquivos: `domain/portfolio/performance_report.dart` (novo), `domain/finance/benchmark.dart` (`levelOn`, `growth`), `presentation/screens/performance/performance_screen.dart` e `returns_tab.dart` (novos), `widgets/stat_card.dart` (novo, saiu do Painel), `router/app_router.dart`, `dashboard_screen.dart`; testes `test/helpers/fonts.dart` (Segoe UI, saiu do teste de largura da Carteira).
- Testes: `performance_report_test.dart` (meses, ano, acumulado, CDI e % do CDI; ano parcial e ano que termina em 29/12; período com IPCA até o último mês publicado e retorno real; CAGR e TIR iguais sem aportes; TWR −1,00% × TIR −3,7093% a.a. de `CASOS_DE_TESTE.md` §6; períodos sustentados), `performance_screen_test.dart` (tabela com +33,33% em jun/2025 e acumulado +46,67%; 1A com +10,00%, CDI e retorno real indisponível sem IPCA; 3A e 10A ocultos; Tudo com CAGR; personalizado de 01/05 a 30/06/2025 com +33,33%; tabela em 1264 px com a Segoe UI sem cortes; sem operações, indisponível com o motivo), `app_test.dart` (menu com Desempenho). Suíte inteira: 539 passando.
- **Conferência visual (1280 × 800, cópia do banco de teste com 10 anos de dados reais):** 1A com o retorno, o % do CDI, o retorno real (IPCA até 09/2026) e a TIR; tabela de 2017 a 2026 inteira na largura. Corrigido depois da conferência: 2022 e 2023 marcados como parciais (o último pregão foi 29 e 30/12) e o recuo das abas.


**Parte 2 — Desempenho → Benchmarks (concluída)** (DECISIONS D-54; SPEC §12.5; FORMULAS §3.5; FONTES_DE_DADOS §1 e §2.5d)

- Aba **Benchmarks** no mesmo período da Rentabilidade (o seletor subiu para cima das abas e vale para as duas).
- Índices: CDI, Selic, IPCA, IGP-M, Ibovespa, **IFIX** (B3, novo), **Bitcoin** (Binance BTC/USDT × PTAX, novo, calculado), **S&P 500 e Nasdaq** (Yahoo, novos; a fonte continua desligada por padrão e a linha diz como ativar), **IMA e IDkA** indisponíveis com o motivo (ANBIMA).
- Tabela: fonte, moeda, período coberto, acumulado (em dólar embaixo, nos índices em dólar), ao ano (acima de um ano) e carteira − índice em p.p.; metodologia no ícone de cada índice; indisponível com o motivo embaixo. Gráfico em base 100 com a carteira e até 4 índices (cinzas e tracejados fixos, legenda, tooltip com o retorno de cada linha desde o início).
- Painel: "Comparar com" ganhou o IFIX.
- Corrigido junto: o Yahoo codificava o "^" dos índices duas vezes (a consulta de `^GSPC` falharia); e o Bitcoin não grava mais o candle do dia UTC em andamento como fechamento (regra 2; vale também para o histórico de cripto da Binance).
- Arquivos: `domain/finance/benchmark_comparison.dart` (novo), `benchmark.dart` (`of`, `inBrl`, `normalize`, `levelIn`), `domain/market/market_data.dart` (séries `ifix`, `btc_usd`, `sp500`, `nasdaq`), `provider_catalog.dart`, `infrastructure/market/providers/b3_index_provider.dart` (IFIX), `global_providers.dart` (`BinanceIndexProvider`, `YahooIndexProvider`, `pairHistory`), `market_setup.dart`, `application/portfolio/wealth_service.dart` (todas as séries e a PTAX do dólar), `presentation/screens/performance/benchmarks_tab.dart` (novo), `performance_screen.dart` (período compartilhado), `returns_tab.dart`, `dashboard/wealth_chart.dart`, `format/market_labels.dart` (pontos e US$); fixture `b3_ifix_2025.json` (resposta real).
- Testes: `benchmark_comparison_test.dart` (níveis pela unidade; conversão pela PTAX do dia; base 100; mesmo intervalo da carteira com +10 p.p.; IPCA que para antes; Bitcoin +21% em reais e +10% em dólar, CASOS §7; índice que começa depois, indisponível; ao ano), `providers_test.dart` (IFIX real de 2025; BTCUSDT; candle do dia fora; `^GSPC` codificado uma vez), `performance_screen_test.dart` (CDI contra a carteira; Ibovespa sem dados, IMA, IDkA e S&P 500 com o motivo; gráfico base 100 com carteira e CDI; desmarcar tira a linha). Suíte inteira: 552 passando.
- **No app real** (release numa pasta de dados de teste, cópia do banco com 10 anos; seus dados intocados): a atualização da abertura baixou o IFIX (2.685 pregões de 04/01/2016 a 22/10/2026, os mesmos dias do Ibovespa) e o Bitcoin (desde 17/08/2017). **Conferência visual (1280 × 800):** em 5A, a carteira contra CDI, Ibovespa, IFIX e Bitcoin em reais (e em dólar); tooltip no gráfico. Selic igual ao CDI: conferido na API do Banco Central, as duas séries publicam a mesma taxa diária no período (não é erro). Corrigido depois da conferência: o candle do dia do Bitcoin, o motivo de "indisponível" espremido na última coluna e o tooltip da linha da carteira.

**Parte 3 — Desempenho → Risco (concluída)** (DECISIONS D-55; SPEC §12.6; FORMULAS §11)

- Aba **Risco**, no período escolhido: volatilidade (a.a.), queda máxima com pico, fundo e recuperação, Sharpe (CDI) e beta (Ibovespa) da carteira; por ativo, volatilidade e queda máxima pelo preço ajustado; matriz de correlação dos 10 maiores ativos (negrito a partir de 0,7). Indisponível com o motivo abaixo dos mínimos (20 retornos, 60 em comum, 12 meses).
- **Posição de hoje:** concentração por ativo, classe, setor, país ou moeda (maior, cinco maiores, HHI e número efetivo); exposição cambial; liquidez (do cadastro ou a padrão da classe, rotulada); **alocação-alvo por classe** ("Definir alvos", soma 100%, vai no save) com o desvio em p.p. e em reais.
- Corrigido junto: gravar qualquer preferência sincronizada recalculava a carteira e a evolução inteiras (agora só o controle de caixa); e o diálogo dos alvos descartava os campos durante a animação de fechamento (achado no teste).
- Arquivos: `domain/finance/risk.dart` (novo), `application/portfolio/risk_service.dart` (novo), `wealth_service.dart` (valores atuais em reais e preço ajustado de cada ativo), `application/settings/portfolio_preferences.dart` (alvos), `portfolio_query.dart` e `data/repositories/portfolio_repositories.dart` (recalcular só com o caixa), `presentation/screens/performance/risk_tab.dart` (novo), `performance_screen.dart`, `providers.dart` (`riskReportProvider`, `allocationTargetsProvider`), `format/formatters.dart` (`fixed2`).
- Testes: `risk_test.dart` (volatilidade de ±1% = 19,61% a.a.; queda de 25% com recuperação; correlação 1 e −1; beta 1,5; Sharpe 1,9088; HHI 0,38; janela; mínimos), `performance_screen_test.dart` (volatilidade, sem queda, Sharpe com CDI, beta indisponível sem Ibovespa, concentração total num ativo, câmbio e liquidez 100%, alvos 80/20 com +20 p.p., −R$ 1.320,00 e +R$ 1.320,00, soma 110% recusada e 90/10 gravado). Suíte inteira: 560 passando.
- **Conferência visual (1280 × 800, banco de teste, 1A):** volatilidade, maior queda (início, fundo e recuperação), Sharpe e beta da carteira; volatilidade e queda não recuperada por ativo; correlação entre dois ativos; concentração no maior ativo e HHI com o número efetivo de posições. Corrigido depois da conferência: coeficientes com 2 casas fixas ("0,10", não "0,1") e a liquidez "Não informada" das ações do cadastro rápido.

**Parte 4 — Renda passiva (concluída)** (DECISIONS D-56; SPEC §12.7; FORMULAS §12)

- Tela **Renda passiva** no menu: recebido em 12 meses (líquido e bruto), média mensal, renda sobre o patrimônio e sobre o custo; **recebido, anunciado e projetado** separados (o projetado rotulado como hipotético); proventos por mês (24 meses); **próximos pagamentos** (data-com, pagamento, valor por cota com todas as casas da B3, quantidade e total estimado); por ano (por tipo) e por ativo.
- **Lançar proventos pagos**: o cartão no topo diz quantos proventos pagos pela B3 faltam registrar (e o total bruto); "Revisar e lançar" abre a prévia, um item por conta, com a quantidade na data-com pelas operações, para marcar ou desmarcar, e a alíquota do IR do JCP (padrão 15%). Grava numa transação, com a nota da data-com. **Saldo inicial depois da data-com:** não sugere e explica por ativo, como você pediu.
- Arquivos: `domain/portfolio/passive_income.dart` (novo), `application/portfolio/passive_income_service.dart` (novo), `presentation/screens/income/income_screen.dart` (novo), `router/app_router.dart` (`/renda` e o item do menu), `providers.dart`.
- Testes: `passive_income_test.dart` (quantidade na data-com por conta; comprado depois da data-com fora; já registrado pela data ou pela nota; outra conta ainda falta; vendido antes; saldo inicial depois da data-com não sugerido e o seguinte sugerido; anunciado com a quantidade de hoje; amortização fora; totais por tipo, ano, ativo e 12 meses), `income_screen_test.dart` (1 provento pendente de R$ 30,00, anunciado R$ 80,00 no calendário, prévia com 100 × R$ 0,3 e 15%, lançamento grava bruto R$ 30,00, IR R$ 4,50 e a nota, e o cartão some; saldo inicial explicado), `app_test.dart` (menu). Suíte inteira: 568 passando.
- **Conferência visual (1280 × 800, banco de teste com os proventos reais da B3):** N proventos pagos não registrados (com o total bruto), com a quebra por corretora na prévia (ATIVO1 com N cotas na Corretora A e M cotas na Corretora B); anunciados de dois ativos para os meses seguintes; o recebido em 12 meses. Corrigido depois da conferência: o valor por cota com 2 casas (agora as da B3) e o campo do IR esticado na prévia.

**Parte 5 — Visões por classe na Carteira (concluída)** (DECISIONS D-57; SPEC §12.1 a §12.4 e §16; FORMULAS §13)

- Seletor acima da lista: Todos, FIIs, Renda fixa, Cripto e Internacional, cada um só quando a carteira tem a classe.
- **FIIs:** cotação, VP/cota (mês do informe da CVM), P/VP, DY de 12 meses, liquidez diária e segmento; recebido, anunciado e estimado (hipotético); rendimento por cota mês a mês; amortizações; vacância e emissões indisponíveis com o motivo.
- **Renda fixa:** agrupada em prefixados, pós-fixados e inflação: condições, vencimento, aplicado, saldo informado (com a data), projeção bruta pelo indexador (até o último índice publicado), valor de mercado (Tesouro), rentabilidade a.a. (TIR) e % do CDI.
- **Cripto e internacional:** custo, preço médio, cotação e valor em reais; no internacional, o retorno na moeda, o câmbio e o total em reais.
- Arquivos: `domain/portfolio/class_views.dart` (novo), `application/portfolio/class_views_service.dart` (novo), `presentation/screens/portfolio/class_views.dart` (novo), `portfolio_screen.dart`, `providers.dart` (`classViewsProvider`).
- Testes: `class_views_test.dart` de domínio (P/VP 1,0526, DY 9,6%, 12 meses, volume dos últimos 30 pregões; prefixado de 12% = R$ 1.120,00; 110% do CDI dia a dia, parando no último publicado; IPCA + 6%; indisponível sem condições ou sem CDI; % do CDI 1,2; internacional +10% / +10% / +21%), `presentation/class_views_test.dart` (ATIVO2 com P/VP 1,10, DY 8,00%, VP de 08/2026, liquidez, segmento e estimado R$ 11,00; CDB 110% do CDI com projeção até 19/10/2026; AAPL com R$ 6.050,00, +10%, +10% e +21%). Suíte inteira: 577 passando.
- **Conferência visual (1280 × 800, banco de teste):** o FII da carteira de teste (ATIVO2) com VP/cota e o mês de referência, P/VP, DY, liquidez média e rendimentos por cota. Corrigido depois da conferência: os rendimentos com 2 casas no mínimo. O banco de teste não tem renda fixa, cripto nem internacional: essas visões foram conferidas nos testes.

**Parte 6 — Painel e acabamento (concluída)**

- Faixa compacta de **câmbio e indicadores** no rodapé do Painel (item 8 do M-04): dólar, euro, CDI anualizado, IPCA em 12 meses, Selic, Ibovespa, IFIX e Bitcoin, com data e fonte no tooltip; o clique leva a Fontes de dados (onde fica o cartão completo).
- Documentação: SPEC §16 e §21 (F8 concluída), FORMULAS §3.4, §3.5 e §11 a §13, FONTES_DE_DADOS (IFIX, Bitcoin, IMA/IDkA, vacância e emissões), DECISIONS D-53 a D-57, ARQUITETURA (telas), CHANGELOG 1.3.0, DISTRIBUICAO (nome do instalador). Versão 1.3.0+4 (`pubspec.yaml`, `app_info.dart`).
- Arquivos: `presentation/screens/dashboard/market_strip.dart` (novo), `dashboard_screen.dart`; teste em `dashboard_wealth_test.dart` (USD R$ 5,4321, CDI 10,60% a.a. e o clique abrindo Fontes de dados).

**Versão 1.3.0 — relatório final da Fase 8 (23/10/2026)**

1. **Implementado:** Desempenho com Rentabilidade (mês × ano, CDI, real, CAGR, TIR), Benchmarks (9 índices + IMA/IDkA indisponíveis, base 100) e Risco (volatilidade, queda máxima, Sharpe, beta, correlação, concentração, câmbio, liquidez e alocação-alvo); Renda passiva com o lançamento dos proventos pagos da B3 (regra do saldo inicial como pedida); visões por classe na Carteira (FIIs, renda fixa com projeção pelo indexador, cripto, internacional); faixa de câmbio e indicadores no Painel. Novos índices guardados: IFIX, Bitcoin, S&P 500 e Nasdaq. Detalhes em cada parte acima.
2. **Arquivos (resumo):** os de cada parte; na versão, `pubspec.yaml` (1.3.0+4), `core/config/app_info.dart`, `CHANGELOG.md`, `docs/SPEC.md`, `FORMULAS.md`, `FONTES_DE_DADOS.md`, `DECISIONS.md` (D-53 a D-57), `ARQUITETURA.md`, `DISTRIBUICAO.md`.
3. **Testes (resultados reais):** `dart format` sem mudanças; `flutter analyze` sem problemas; `flutter test` com **578 testes passando** (5 capturas manuais puladas sem as variáveis); `flutter build windows --release` compilou e o `patrion.exe` tem a versão 1.3.0+4; o release abriu numa pasta de dados de teste ("Iniciando Patrion 1.3.0" e a atualização da abertura no log). **CI verde** ([run 39973575592](https://github.com/LuccaBueno/patrion/actions/runs/39973575592), commit `cc54c3e`; versões, código gerado, formatação, análise, testes e build release).
4. **Problemas e limitações:**
   - IMA, IDkA, vacância e emissões de FII: indisponíveis, como aprovado.
   - S&P 500 e Nasdaq dependem do Yahoo (não oficial, desligado por padrão): ligando a fonte, a próxima atualização baixa os 10 anos.
   - Bitcoin em reais é calculado (BTC/USDT × PTAX), com o USDT tratado como dólar.
   - A projeção da renda fixa é bruta (sem IR, IOF e custos) e para no último índice publicado; o IR do JCP lançado usa a alíquota que você confirma na prévia (padrão 15%).
   - Os proventos da B3 vêm de endereços internos do site (como desde a 1.2.0) e são renovados a cada 30 dias; anunciados muito recentes podem demorar a aparecer.
   - O banco de teste não tem renda fixa, cripto nem internacional: essas visões foram conferidas nos testes, não com dados reais.
   - Conferência visual: as telas foram renderizadas com os mesmos widgets, a Segoe UI e dados reais em 1280 × 800; o app real foi aberto (log), mas não capturei a janela (a captura do Flutter sai em branco) nem cliquei nele.
   - Os builds desta sessão substituíram `build\windows\x64\runner\Release`: abrir o Patrion por ali roda a 1.3.0, que baixa o IFIX e o Bitcoin dos últimos 10 anos na primeira abertura (alguns segundos). Se você abriu a build entre a parte 2 e a correção do candle aberto, o Bitcoin de 23/10 pode ter ficado gravado com o valor parcial; a atualização seguinte o sobrescreve com o fechamento.
5. **Pendências:** tag e Release v1.3.0 (só quando você pedir); confirmação manual de eventos suspeitos e importação CSV (F11); Windows Hello (F5B), antiga.
6. **Como testar:** roteiro na resposta desta sessão; resumo: Desempenho (períodos, tabela, Benchmarks, Risco e "Definir alvos"), Renda passiva ("Revisar e lançar", JCP, saldo inicial), Carteira (visões por classe) e o rodapé do Painel.

### Ajustes M-06 a M-09 (desde 23/10/2026)

Cada item tem um commit; o relatório completo sai no fim (com a 1.2.0).

**M-08 — Histórico completo de cotações em segundo plano (concluído)** (DECISIONS D-48, altera D-35; SPEC §5; FONTES_DE_DADOS §1)

- Ano inicial padrão de 10 anos (era 5). `HistoryBackfillService` baixa o COTAHIST anual do ano mais recente ao mais antigo, um arquivo por ano para todos os ativos da B3 com cotação automática (inclusive posições encerradas), com os proventos e eventos (renovados a cada 30 dias) e o histórico dos ativos de fora da B3. Cada ano lido fica registrado por ticker em `dev_settings`: fechar o app no meio perde só o ano em andamento. Roda depois da atualização automática da abertura, depois de cadastrar um ativo (rápido ou completo) e pelo botão "Baixar histórico completo".
- Arquivos anuais numa fila própria do HTTP (`lane`), com progresso do download: a atualização diária e o "Atualizar agora" não esperam. Sobras de downloads interrompidos são apagadas no início e no fim.
- Progresso no rodapé do menu ("Baixando histórico de ATIVO1… 2019", com barra) e, em Fontes de dados, a seção "Histórico de cotações" com, por ativo, desde quando há fechamentos e o botão "Baixar histórico completo".
- Arquivos: `application/market/history_backfill.dart` (novo), `market_data_service.dart` (`downloadCotahistYear`, `usesBatchHistory`, `hasHistorySource`, `hasEventsSource`), `market_ports.dart`, `settings/market_preferences.dart`, `infrastructure/market/market_http.dart`, `providers/b3_cotahist_provider.dart` (`cleanAnnual`), `presentation/services/market_refresh.dart` (`HistoryBackfillController` e o gatilho da abertura), `screens/market/history_widgets.dart` (novo), `data_sources_screen.dart`, `shell/app_shell.dart`, `add_asset_dialog.dart`, `registry_dialogs.dart`, `providers.dart`.
- Testes: `history_backfill_test.dart` (10 anos do mais recente ao mais antigo e uma vez só; sem rede no meio para e continua de onde parou; ano corrente relido depois de 10 dias; ano lido antes de terminar é relido; ativo novo com um arquivo para os dois; ano inicial escolhido; "Baixar histórico completo"; chamada durante a execução; sem ativos), `data_sources_screen_test.dart` (seção por ativo), `market_data_service_test.dart` (indicadores desde 10 anos).
- **No app real** (build release copiado para o scratchpad, pasta de dados de teste; seus dados intocados), carteira de exemplo com cinco ativos da B3 (ATIVO1 a ATIVO5): em cerca de um minuto, 2.685 pregões de 04/01/2016 a 22/10/2026 para cada um, os eventos (inclusive um desdobramento 1:2 de 2024) e a pasta de cache vazia no fim. O rodapé do menu mostrou "Baixando proventos e eventos de ATIVO1, ATIVO2, ATIVO3 e mais 2…" com a barra. **Retomada:** com 2016 a 2018 esquecidos no estado, matei o app no meio do download de 2017 (ZIP parcial no cache); na reabertura o log disse "2 anos", baixou 2017 e 2016 e o cache terminou vazio.
- Observação: o seu Patrion estava aberto a partir de `build\windows\x64\runner\Release` (sem `--data-dir`, com os seus dados). Não mexi nele, mas o `flutter build` substituiu o `data\app.so` dessa pasta: ao reabrir esse executável, ele já roda o código novo (e baixa o histórico de 10 anos dos seus ativos).

**M-07 — Página do ativo em tela cheia (concluído)** (DECISIONS D-49, altera D-45; SPEC §16; FORMULAS §2.5)

- Clique na linha da Carteira abre `/carteira/ativo/:id` em tela cheia; "Voltar" volta à Carteira com a busca e a rolagem (a rota é filha da Carteira, que fica montada por baixo). O painel lateral foi removido.
- Cabeçalho fixo: ticker, nome, classe e corretoras; à direita, valor da posição, lucro (R$ e valorização %) e variação do dia; Comprar, Vender e um menu (editar, informar preço, outra operação, atualizar).
- Gráfico grande (~45% da altura) só com o mercado: fechamentos diários, períodos 1M, 6M, 1A (padrão), 5A, 10A e Tudo (desabilitado com "Histórico disponível desde mm/aaaa" quando falta dado), variação do período em destaque, máxima e mínima, tooltip com data, cotação e variação desde o início, eixo sem zero, rótulos no início de cada ano ou mês. Opção "Preço ajustado por proventos" (calculado a partir dos fechamentos e dos eventos da B3). Avisos de evento em ações no período e de saltos sem evento. Nada da carteira no gráfico.
- Cartões: total aplicado, preço médio, cotação atual, lucro não realizado, lucro realizado, proventos, % da carteira, por corretora. Abas: Operações, Proventos (por mês) e Dados do ativo (cadastro, dados de mercado com "Baixar histórico completo" e o ISIN da fonte, desempenho/TIR, renda fixa, preços informados).
- Arquivos: `domain/market/price_series.dart` (novo), `presentation/screens/portfolio/asset_price_chart.dart` (novo), `asset_detail_screen.dart` (reescrita), `portfolio_screen.dart`, `asset_panel.dart` (removido), `widgets/date_axis.dart` (novo), `format/formatters.dart` (`monthYear`, `monthShort`), `format/labels.dart` (eventos).
- Testes: `price_series_test.dart` (fator de cotação; desdobramento real do ATIVO1; dividendo; eventos acumulados e fora da série; grupamento; salto suspeito; período, máxima e mínima), `date_axis_test.dart`, `portfolio_list_test.dart` (página em tela cheia com lucro, total aplicado, variação do dia, % da carteira, gráfico sem a linha do PM, período 1A desabilitado com o motivo, +7,11% em 1 mês, tooltip; comprar e vender pela página; voltar mantém a busca), `portfolio_screens_test.dart` e `portfolio_width_test.dart` (página em 1264 px com a Segoe UI real, sem cortes). Suíte inteira: 513 passando.
- **Conferência visual (1280 × 800, banco de teste):** como o Flutter não aceita cliques por mensagem numa janela em segundo plano e eu não mexo no seu mouse, as telas foram renderizadas pelo próprio app (mesmos widgets) com a Segoe UI e os ícones reais, sobre uma cópia do banco de teste com 10 anos baixados do COTAHIST. ATIVO1: 1A com a variação, a máxima e a mínima com as datas; 5A com a queda do desdobramento e o aviso; 10A ajustado e sem a queda; tooltip "data · preço (ajustado) · variação desde o início"; cartões e abas (operações, proventos do ATIVO2 por mês, dados com 2.685 pregões). Corrigido depois da conferência: rótulos do eixo alinhados ao início do ano e o nome da fonte.

**M-09 — Painel com evolução patrimonial, TWR e índices (concluído)** (DECISIONS D-50 e D-51; SPEC §8 e §21, onde a antecipação de parte da F8 está registrada; FORMULAS §0, §3.2 e §3.3; FONTES_DE_DADOS §2.5d)

- Faixa no topo: patrimônio (variação do dia embaixo), total aplicado (aportes − resgates), ganho (R$ e %) e rentabilidade no ano (TWR).
- Evolução patrimonial em destaque (~metade da altura): área do patrimônio dia a dia, degraus do aplicado, marcadores de aporte, períodos 6M/1A/5A/Tudo, título em forma de resposta, tooltip com data, patrimônio, aplicado e ganho. "Comparar com" CDI, Ibovespa e IPCA: em R$ a simulação "mesmos aportes no índice" (rotulada como hipotética), em % o TWR contra os índices a partir de 0%, com a diferença em p.p. no tooltip. Notas quando o histórico é curto, quando um ativo entra sem preço ou fica fora, e até quando vai o IPCA.
- Distribuição numa rosca com seletor (ativo, classe, setor, corretora) e o total no centro; aportes (compras verdes, vendas cinza); proventos; altas e baixas; "Mais números" com os indicadores do M-04.
- Ibovespa diário pela B3 (estatísticas de índices), novo indicador `ibov` atualizado com os demais.
- Desempenho: divisão decimal só com inteiros e `rescale` compacto (antes, o TWR de 10 anos levava minutos; agora frações de segundo); TWR e simulações calculados uma vez, num isolate.
- Arquivos: `domain/portfolio/wealth_history.dart`, `domain/finance/benchmark.dart`, `application/portfolio/wealth_service.dart`, `infrastructure/market/providers/b3_index_provider.dart` (novos); `presentation/screens/dashboard/wealth_chart.dart` (novo), `dashboard_screen.dart`, `dashboard_charts.dart`; `core/money/decimal_math.dart`; `domain/market/market_data.dart` (`ibovespa`), `provider_catalog.dart`, `market_setup.dart`, `market_repository.dart` (`fxHistory`), `providers.dart`, `format/formatters.dart` (`signedNumber`).
- Testes: `wealth_history_test.dart` (patrimônio, aplicado e TWR com compra, segunda compra e venda total; proventos; custos; ativo comprado antes do histórico; ativo sem preço e valores da Carteira no último dia; dólar; CDI, IPCA e Ibovespa), `providers_test.dart` (Ibovespa com a resposta real da B3), `dashboard_wealth_test.dart` (faixa 6.600 / 4.500 / +2.100 (+46,67%) / +10,00% no ano; título "cresceu R$ 600,00 em 1 ano"; último ponto igual à Carteira; tooltip; CDI em R$ e em %; Ibovespa sem dados desabilitado; histórico curto explicado), testes do Painel do M-04 adaptados (aplicado R$ 7.891,00 e ganho +R$ 291,00 com um ativo sem preço fora). Suíte inteira: 527 passando.
- **Conferência visual (1280 × 800, banco de teste com 10 anos de COTAHIST, CDI, IPCA e Ibovespa reais):** patrimônio, aplicado, ganho e "no ano" coerentes entre si; em Tudo, "cresceu R$ X desde <primeira operação>"; comparação em % do início a 10/2026 com CDI, Ibovespa e IPCA (ordem de grandeza conferida). Corrigido depois da conferência: rótulos do eixo em R$ quebrando linha, eixo forçado a começar em zero, linhas dos índices pouco distinguíveis (agora tons e tracejados diferentes, também na legenda), título da distribuição espremido pelo seletor e um corte de 8 a 24 px nos cartões de gráfico (altura intrínseca).


**M-06 — Corretora escolhida na hora; Cadastros em Configurações (concluído)** (DECISIONS D-52, altera D-42 e D-43; SPEC §7 e §16)

- Campo "Corretora / custodiante" no "Adicionar ativo" e no Comprar: sugestões das corretoras usadas, a última (ou a do ativo) preenchida; nome novo cria a instituição e a conta "Principal" ao salvar ("Nova: cria "XP · Principal" ao salvar."). Na venda, só as corretoras com o ativo. Num banco vazio, ticker, quantidade, preço e "Nubank" bastam.
- Carteira: filtro Todas / Corretora A / Corretora B… (lembrado neste PC), linha única por ativo com a quebra por corretora (quantidade, PM e valor) na página do ativo, "Agrupar por corretora" com subtotais. Painel: a distribuição "Corretora" (M-09).
- Transferência de custódia na página do ativo ("Transferir de corretora"), mantendo custo e preço médio.
- Cadastros saiu do menu: Configurações → "Corretoras e ativos" (`/cadastros` redireciona); a barra da aba de ativos passou a quebrar linha na área mais estreita.
- Arquivos: `application/portfolio/registry_service.dart` (`accountForBroker`), `quick_add_service.dart` (`brokerName`), `application/settings/portfolio_view_preferences.dart` (novo), `presentation/screens/portfolio/broker_field.dart` e `custody_dialog.dart` (novos), `add_asset_dialog.dart`, `trade_dialog.dart`, `portfolio_screen.dart`, `asset_detail_screen.dart`, `router/app_router.dart`, `settings_screen.dart`, `registry/registry_screen.dart`, `operations_screen.dart`, `dashboard_screen.dart`, `providers.dart`.
- Testes: `brokers_test.dart` ("CorretoraA" e "corretorab" só pelo nome; compra de ATIVO1 na corretorab pela página com a corretora pré-preenchida; linha única com 150 cotas e quebra 100 × R$ 25,00 / 50 × R$ 26,00; filtro e a preferência gravada; subtotais R$ 2.400,00 e R$ 1.600,00; "Rico" novo; transferência com PM R$ 25,33), `quick_add_service_test.dart` (corretora pelo nome, sem diferença de maiúsculas, conta arquivada, nome vazio), `app_test.dart` (menu com 3 itens, seção nova, `/cadastros`), `add_asset_dialog_test.dart`. Suíte inteira: 529 passando.
- **Conferência visual (1280 × 800, banco de teste):** filtro e agrupamento (subtotais da Corretora A e da Corretora B), quebra de ATIVO1 (N cotas e PM na Corretora A; M cotas e PM na Corretora B) com "Transferir de corretora", os diálogos de compra (corretora nova) e de transferência, e a seção em Configurações. Corrigido depois da conferência: os dois campos da transferência com o mesmo rótulo (agora "De" e "Para").


**Versão 1.2.0 — relatório final dos ajustes M-06 a M-09 (23/10/2026)**

1. **Implementado:** M-08 (histórico de 10 anos em segundo plano, retomável), M-07 (página do ativo em tela cheia com gráfico só de mercado e preço ajustado calculado), M-09 (Painel com faixa de números, evolução patrimonial, TWR e comparação com CDI, Ibovespa e IPCA; Ibovespa pela B3) e M-06 (corretora escolhida na hora, filtro e grupos por corretora, transferência de custódia, Cadastros em Configurações). Detalhes em cada item acima. A antecipação de parte da F8 está registrada na SPEC §21.
2. **Arquivos (resumo):** os de cada item; na versão, `pubspec.yaml` (1.2.0+3), `core/config/app_info.dart`, `CHANGELOG.md` (seção 1.2.0), `docs/MUDANCAS.md` (situação), `docs/DISTRIBUICAO.md`. Decisões D-48 a D-52.
3. **Testes (resultados reais):** `dart format` sem mudanças; `flutter analyze` sem problemas; `flutter test` com **527 testes do repositório passando** (as capturas manuais ficam fora do repositório e pulam sem as variáveis); `flutter build windows --release` compilou e o `patrion.exe` tem a versão 1.2.0+3; o release abriu numa pasta de dados de teste ("Iniciando Patrion 1.2.0" no log, processo respondendo). **CI verde** ([run 39933204586](https://github.com/LuccaBueno/patrion/actions/runs/39933204586), commit `6868577`; versões, código gerado, formatação, análise, testes e build release).
4. **Problemas e limitações:**
   - Conferência visual: o app real foi visto na abertura e no download do histórico (capturas da janela do Patrion de teste); as telas novas foram conferidas renderizando o próprio app (mesmos widgets) com a Segoe UI e os ícones reais sobre uma cópia do banco com dados reais, em 1280 × 800. Não cliquei no app real porque o Flutter não aceita cliques enviados a uma janela em segundo plano e eu não uso o seu mouse. O tooltip com o mouse foi conferido nessas renderizações e nos testes; vale passar o mouse você mesmo.
   - Evento suspeito (salto sem desdobramento registrado na B3): o gráfico avisa, mas a confirmação manual do evento ainda não existe (fica para quando houver o cadastro de eventos do usuário, F11).
   - Ibovespa e proventos vêm de endereços internos do site da B3 (não documentados): se mudarem, a comparação fica com o que já está guardado ou indisponível.
   - Na evolução, ativos comprados antes do primeiro preço guardado entram no primeiro preço (com nota no gráfico); os proventos não entram nas linhas em R$ (entram no TWR).
   - O seu Patrion estava aberto a partir de `build\windows\x64\runner\Release` (sem `--data-dir`) quando o primeiro build desta sessão rodou; não mexi nele, mas os builds substituíram arquivos dessa pasta. Ao abrir de novo por ali, roda a 1.2.0 (e baixa o histórico de 10 anos dos seus ativos, alguns minutos na primeira vez).
5. **Pendências:** tag e Release v1.2.0 (só quando você pedir); confirmação manual de eventos suspeitos (F11); restante da F8; Windows Hello (F5B), antiga.
6. **Como testar (roteiro por item):** veja a resposta desta sessão; o resumo: Fontes de dados → "Histórico de cotações" (M-08); clique num ativo da Carteira (M-07); Painel (M-09); "Adicionar ativo" com uma corretora nova, compra em outra corretora, filtro e agrupamento, "Transferir de corretora" e Configurações → Corretoras e ativos (M-06).


### Ajustes de uso real antes da F8 (desde 22/10/2026)

Itens de `docs/MUDANCAS.md`. Cada item tem um commit; o relatório completo sai no fim (com a 1.1.0).

**M-01 — Adição rápida pelo ticker (concluído)** (DECISIONS D-42, SPEC §7)

- Formulário "Adicionar ativo" na Carteira (botão no topo) e em Cadastros ("Adicionar ativo" e "Cadastro completo"): ticker em maiúsculas, quantidade, preço, data e conta (última usada ou a única; sem conta, pede a corretora e cria a "Conta principal"). Modos "Posição que já tenho (saldo inicial)" (padrão na carteira vazia, com o aviso da TIR aproximada) e "Nova compra" (com custos opcionais). "Mais detalhes" recolhido.
- Ao sair do ticker, consulta o catálogo da B3 (COTAHIST diário, no cache, funciona offline) e a brapi (lista sem chave; com chave, nome completo, setor e a cotação, que já é guardada). Ativo já cadastrado: só a compra. Não encontrado ou sem conexão: aviso e cadastro manual (nome e classe). Ativo, conta e compra numa transação só.
- Arquivos: `application/portfolio/quick_add_service.dart`, `application/market/market_ports.dart` (`TickerInfo`), `market_data_service.dart` (`lookupTicker`), `infrastructure/market/providers/b3_ticker_catalog.dart`, `brapi_provider.dart` (`BrapiLookup`), `domain/market/tickers.dart`, `presentation/screens/portfolio/add_asset_dialog.dart`; `MessageCard` não estica mais na altura.
- Testes: `ticker_lookup_test.dart` (catálogo com linhas reais do COTAHIST de 21/10, offline, arquivo não publicado; brapi com e sem chave, 404, nomes), `quick_add_service_test.dart`, `market_data_service_test.dart` (junção das fontes, cota, offline, fonte desligada), `tickers_test.dart`, `add_asset_dialog_test.dart` ("ativo1", 100, 25,00; inexistente; já cadastrado; offline). Suíte inteira: 474 testes passando antes dos ajustes finais; analyze sem problemas.
- **No app real** (build release, pasta de dados de teste no scratchpad com a sua chave da brapi copiada; seus dados intocados), em 1280 × 800: um código digitado em minúsculas virou maiúsculas, e o nome e a classe (Ação) vieram da B3 e da brapi, e salvar criou o ativo e o saldo inicial numa tela só, já com cotação (brapi). Um FII veio como FII, com "Nova compra" e a conta preenchidas.

**M-02 — Menu e Configurações por seções (concluído)** (DECISIONS D-43, SPEC §16)

- Menu: Painel, Carteira, Operações e Cadastros em cima; Sincronizar (com marca quando a última sincronização tem 7 dias ou mais) e Configurações no rodapé, depois de um divisor.
- Configurações com seções e endereço próprio: Geral, Segurança, Fontes de dados, Backup, Sincronização e Sobre. Endereços antigos redirecionam; avisos abrem a seção certa. Painel e Carteira vazios oferecem "Adicionar ativo".
- Arquivos: `presentation/router/app_router.dart` (`Routes`, rodapé, redirecionamentos), `shell/app_shell.dart`, `screens/settings_screen.dart`, `dashboard_screen.dart`, `portfolio_screen.dart`, sessão e telas que apontavam para os endereços antigos.
- Testes: `app_test.dart` (menu, posição do rodapé, Sincronizar em 1 clique até "Salvar arquivo de save", todas as seções abrem, endereços antigos); testes de telas ajustados aos novos endereços. Suíte inteira: 476 passando; analyze sem problemas.
- **No app** (1280 × 800, pasta de teste): menu com 4 itens em cima e o rodapé; Sincronizar abre a seção com "Salvar arquivo de save"; Geral, Backup e Fontes de dados cabem sem rolagem lateral. O build release foi conferido depois: abre e redimensiona normalmente (uma captura em branco no meio da abertura era da minha ferramenta de captura, não do app).


**M-03 — Controle de caixa opcional (concluído)** (DECISIONS D-44, altera D-21; SPEC §8; FORMULAS §2)

- Configurações → Geral → "Controlar saldo em caixa", **desligado por padrão**, geral e sincronizado (`shared_settings`). Desligado: caixa fora dos totais, sem card "Caixa" nem aviso de caixa negativo, patrimônio = valor de mercado das posições. Ligado: o comportamento da 1.0.0. A TIR e o resultado não mudam. No saldo inicial do cadastro rápido, com o caixa ligado, "Não mexer no caixa" registra o depósito do mesmo valor.
- Arquivos: `domain/portfolio/portfolio_summary.dart` (`trackCash`), `application/settings/portfolio_preferences.dart`, `portfolio_query.dart`, `portfolio_repositories.dart` (recalcula quando a preferência muda), `providers.dart`, `settings_screen.dart`, `dashboard_screen.dart`, `add_asset_dialog.dart`. A lista de seções das Configurações passou a destacar só a seção escolhida.
- Testes: compra de R$ 3.729,60 sem depósito (patrimônio = posição, sem aviso; ligando, volta o caixa −3.729,60 com aviso), TIR igual com e sem o controle, retrato com o caixa ligado e desligado; os testes antigos de caixa do Painel rodam com a opção ligada e passam; teste de tela do padrão e do botão em Configurações. Suíte inteira: 479 passando.
- **No app (release, 1280 × 800):** a carteira de teste que mostrava patrimônio e caixa negativos passou a mostrar como patrimônio o valor da posição, sem card de caixa nem aviso.


**M-05 — Carteira como lista por ativo, com painel de detalhes (concluído)** (DECISIONS D-45, SPEC §16, FORMULAS §2.4)

- Lista com um item por ativo (contas somadas), do maior valor da posição para o menor: ativo (código, nome, "100 cotas"), valor da posição em destaque, preço médio, cotação atual (fonte e data embaixo, detalhe no tooltip), valorização % com cor, sinal e ícone, e "Detalhes". Sem cotação, "indisponível" e ordem pelo total aplicado; zero cotas no fim, em cinza. Cabe em 1280 px.
- Painel por cima da lista: lucro em R$ (não realizado + realizado), total aplicado, preço médio, cotação, variação do dia (R$ e %, desde o fechamento anterior guardado), % da carteira, proventos, gráfico (1S a Tudo) com a linha tracejada do preço médio, operações e "Comprar"/"Vender". Sem histórico, "indisponível" com o motivo e "Baixar histórico".
- Arquivos: `domain/portfolio/holdings.dart`, `domain/market/market_price.dart` (`PriceReference`, `PriceChange`, `withReferences`), `market_price_book.dart`, `market_repository.dart` (`closesSince`), `portfolio_query.dart`, `presentation/screens/portfolio/portfolio_screen.dart` (reescrita), `asset_panel.dart`, `trade_dialog.dart`; `fl_chart` 1.2.0 no `pubspec.yaml`.
- Testes: `holdings_test.dart` (ordem, valorização, lucro, % da carteira, contas somadas, câmbio na ordem, variação do dia e do mês, sem fechamento), `portfolio_list_test.dart` (5 ativos: ordem, valorização −4,32%, painel com lucro, total aplicado, variação −R$ 18,00 (−0,75%), gráfico com a linha do PM em 25; sem histórico, indisponível; comprar pelo painel reordena; vender tudo leva ao fim, em cinza), `portfolio_width_test.dart` refeito para a lista (Segoe UI real, 1264 px úteis). Suíte inteira: 486 passando; analyze sem problemas.
- **No app (release, 1280 × 800)**, carteira de teste com cinco ativos da B3 adicionados pelo formulário rápido: lista na ordem dos valores, cotações da brapi com fonte e data; painel de um dos ativos com lucro, variação do dia contra o fechamento de 21/10 (COTAHIST) e gráfico com a linha do preço médio. Corrigi depois da conferência os rótulos do eixo do gráfico (mínimo e máximo sobrepostos, última data cortada).


**M-04 — Painel com gráficos, itens 1, 2, 3, 6 e 7 (concluído)** (DECISIONS D-46, SPEC §8 e §21, FORMULAS §3.1)

- Início virou **Painel**. Destaques: patrimônio, resultado total (R$ e % sobre o aplicado) e variação do dia (R$ e %, parcial quando falta algum ativo). Roscas por ativo, classe, setor e instituição com legenda em texto. Aportes no mês e no ano, com barras de 12 meses (compras × vendas; o saldo inicial não conta). Proventos por mês e total de 12 meses. Maiores altas e baixas no dia ou no mês.
- Itens 4, 5 e 9 registrados na F8 (SPEC §21), como pedido; o item 8 (faixa de câmbio no rodapé) não estava na lista pedida e também ficou registrado na F8.
- Arquivos: `domain/portfolio/dashboard_metrics.dart`, `entities.dart` (`InitialBalance`), `presentation/screens/dashboard/dashboard_charts.dart` (rosca, barras, cores), `dashboard_screen.dart`.
- Testes: `dashboard_metrics_test.dart` (meses, saldo inicial fora, moeda, ano, variação do dia parcial e indisponível, altas e baixas), teste de tela do Painel em `portfolio_list_test.dart` (5 ativos: patrimônio igual à soma da Carteira, variação −R$ 18,00 parcial, roscas com os valores da Carteira, aportes do mês e do ano, proventos de 12 meses, altas/baixas no dia e no mês), `chart_labels_test.dart`. Suíte inteira: 491 passando.
- **No app (release, 1280 × 800):** destaques, quatro roscas (setores vindos da brapi), aportes e "nada registrado" nos proventos, altas e baixas. Corrigi depois da conferência os rótulos do eixo das barras (quebravam linha; agora "20 mil") e o mês atual sem rótulo.


**Verificação do "Atualizar agora" (pedido junto com os M-xx) — problema encontrado e corrigido** (DECISIONS D-47)

- Reproduzido no app real: pasta de dados nova no scratchpad, chave da brapi copiada (o arquivo protegido pelo DPAPI da sua conta), ATIVO4 cadastrado com "Cotação automática" pelo cadastro completo, sem operações. "Atualizar agora" registrava "Atualização da carteira: 0 ativos" e o ativo ficava sem preço.
- Causa: a atualização só cobria ativos com posição aberta; e a página do ativo só procurava o preço entre as posições.
- Correção: a atualização cobre também os ativos com preço de mercado ainda sem operações (posições encerradas continuam fora); o retrato guarda o preço de todos os ativos e a página do ativo o mostra. Depois: "1 ativos" no log e a cotação (brapi, com data e hora) na página do ATIVO4.
- Testes: `market_data_service_test.dart` (o ativo novo é consultado, o encerrado não; o teste falha no código antigo, conferido), `portfolio_screens_test.dart` (página do ativo sem operações mostra a cotação).
- Observação: durante a atualização automática da abertura (numa pasta nova ela baixa cinco anos de indicadores e leva cerca de um minuto), o botão "Atualizar agora" fica desabilitado ("Atualizando…"); o clique nesse intervalo não faz nada.

**Versão 1.1.0 — relatório final dos ajustes (23/10/2026)**

1. **Implementado:** M-01 (adição rápida pelo ticker), M-02 (menu e Configurações por seções), M-03 (caixa opcional, desligado por padrão), M-04 itens 1, 2, 3, 6 e 7 (Painel com destaques, roscas, aportes, proventos, altas e baixas), M-05 (Carteira como lista por ativo com painel de detalhes) e a correção do "Atualizar agora" (D-47). Detalhes de cada item acima.
2. **Arquivos (resumo):** os listados em cada item; na versão: `pubspec.yaml` (1.1.0+2), `core/config/app_info.dart`, `CHANGELOG.md` (seção 1.1.0), `README.md`, `docs/DISTRIBUICAO.md` (roteiro manual com o formulário rápido e o Sincronizar do rodapé), `docs/SOLUCAO_DE_PROBLEMAS.md` e `docs/ARQUITETURA.md` (telas e caminhos novos de Configurações).
3. **Testes (resultados reais):** `dart format .` sem mudanças; `flutter analyze` sem problemas; `flutter test` com **493 testes passando**; `flutter build windows --release` compilou, e o `patrion.exe` tem versão 1.1.0+2. O release abriu numa pasta de dados de teste e registrou "Iniciando Patrion 1.1.0" no log. **CI verde** ([run 39907635338](https://github.com/LuccaBueno/patrion/actions/runs/39907635338), commit `325f815`; format, analyze, testes e build release). As conferências visuais de cada item estão acima.
4. **Problemas e limitações:** do M-04, evolução do patrimônio, rentabilidade comparada, seletor de período e faixa de câmbio ficam para a F8. O dinheiro parado (M-03, item 4) entra como ativo da classe Caixa com saldo informado, que já existia (D-44); o controle de caixa é geral, não por conta. Durante a atualização automática da abertura, "Atualizar agora" fica desabilitado.
5. **Pendências:** tag e Release v1.1.0 (só quando você pedir); Windows Hello (F5B), antiga.
6. **Como testar:** `flutter run -d windows` ou o instalador gerado por `tool\release\build_release.ps1`. Confira: Carteira > "Adicionar ativo" com "ativo1", 100 e 25,00; a ordem da lista e o painel de "Detalhes" (gráfico com a linha do preço médio, Comprar e Vender); o Painel batendo com a Carteira; o patrimônio sem caixa negativo e, ligando Configurações > Geral > "Controlar saldo em caixa", o caixa de volta; o Sincronizar no rodapé até "Salvar arquivo de save"; e "Atualizar agora" com um ativo recém-cadastrado.


### Ajustes antes da tag v1.0.0 (19/10/2026)

Dois pedidos depois da Fase 7, incluídos na 1.0.0 (ainda sem tag): falhas do SGS e preço atual na Carteira (DECISIONS D-41).

**1. O que foi implementado**

- **Falhas do SGS — causa encontrada.** Consultei o SGS real várias vezes com as mesmas URLs. A mesma consulta alterna os dados, uma página HTML de erro **com status 200**, `{"erro":{}}` e 502 (instabilidade do BCB). Um período sem dados responde **404** "Value(s) not found". O IPCA de um mês ainda não publicado responde sempre `{"erro":{}}`. A janela de 5 anos (abaixo do limite de 10) e a Selic diária não eram o problema. As duas mensagens que você viu vinham daí:
  - "erro inesperado": nosso. A busca incremental pedia a partir do dia (ou mês) **seguinte** ao último dado guardado, quase sempre um período vazio, e o 404 do "sem dados" não era tratado. No log de hoje aparece `HttpStatusError(bcb_sgs, 404)` duas vezes. O log não dizia a série (agora diz); refazendo as consultas que o app faria hoje, dão 404 as de período vazio: IGP-M de outubro (ainda não publicado) e CDI e Selic depois do último dia publicado.
  - "página de erro" e "formato inesperado": do BCB (a página HTML com status 200), mais o `{"erro":{}}` do IPCA de outubro (nosso, pelo mesmo período vazio).
- **Correções:** a busca começa **no último dado guardado (incluído)**, então o período sempre tem dado e regravar é idempotente; o 404 "not found" vira lista vazia; respostas 200 inválidas são repetidas (1 s, 2 s, 4 s; 4 tentativas no SGS). Cada série segue independente, e as falhas de um provedor viram **um aviso só**, com as séries ("Séries não atualizadas: CDI e IGP-M. …"). O IPCA que vem do IBGE não conta como falha. O log passou a dizer a série (`bcb_sgs (CDI): dados`).
- **Preço atual na Carteira:** coluna "Preço médio / Atual" com o preço médio em cima e o preço unitário atual em negrito embaixo (ícone de desatualizado quando for o caso), com fonte, data, tipo e coleta no tooltip. Sem cotação, "indisponível" (também no CDB avaliado por saldo, que não tem preço unitário). O percentual fica só no resultado. Para caber em 1280 px: conta em duas linhas (instituição e conta), cabeçalho "Qtd." (tooltip "Quantidade") e espaçamento menor.
- **Detalhe do ativo:** "Preço atual" em destaque (fonte maior, negrito) ao lado do preço médio, com fonte e data embaixo e o detalhe no tooltip.

**2. Arquivos alterados (resumo)**

- SGS: `infrastructure/market/providers/bcb_providers.dart`, `market_http.dart` (`getText(retryIf:)`), `market_setup.dart`, `application/market/market_data_service.dart`.
- Carteira: `presentation/screens/portfolio/portfolio_screen.dart`, `asset_detail_screen.dart`, `presentation/format/market_labels.dart` (`MarketLabels.valuation`).
- Testes: `providers_test.dart` (404 "sem dados", página de erro repetida até vir o dado, página persistente vira erro), `market_data_service_test.dart` (busca a partir do último dado; falha de três séries não trava as outras, IPCA pelo IBGE, um aviso só), `portfolio_width_test.dart` (pior caso com cotação da brapi antiga, ícone e tooltip com fonte e data), `portfolio_screens_test.dart` (preço atual na carteira e no detalhe; "indisponível").
- Docs: DECISIONS D-41, FONTES_DE_DADOS §2.1, CHANGELOG (1.0.0: Alterado e Corrigido).

**3. Testes executados e resultados reais**

- `dart format --set-exit-if-changed .`: 200 arquivos, 0 alterados. `flutter analyze`: sem problemas. `flutter test`: **452 testes passando**. `flutter build windows --release`: compilou.
- **SGS real** com o adaptador corrigido: CDI, Selic, meta Selic, IPCA e IGP-M desde 01/01/2021 baixados sem falha (as retentativas apareceram no log e resolveram). Pedidos a partir de hoje: lista vazia, sem erro. Única falha restante: o IPCA pedido a partir de 01/10 (sempre `{"erro":{}}`), consulta que o app não faz mais.
- **App real (build release)** numa pasta de dados de teste fictícia (no scratchpad, seus dados intocados): a atualização automática gravou 8.100 registros **sem nenhuma falha** e sem aviso do SGS no log. Carteira na janela de 1280 × 720: tabela inteira visível, com folga até "Resultado". dois ativos pela brapi, um FII pelo COTAHIST, outro ativo e o CDB com "indisponível". Detalhe de um dos ativos com "Preço atual" em destaque ao lado do preço médio. Capturas só da janela do Patrion.
- **Não conferido no app real:** o tooltip ao passar o mouse (o mouse simulado não aciona o tooltip do Flutter, e não movi o seu cursor). O texto do tooltip está coberto pelos testes de widget.
- `tool/release/build_release.ps1`: regenerou `dist\Patrion-1.0.0-instalador.exe` (13,6 MB), `Patrion-1.0.0-portatil.zip` (16,3 MB), `SHA256SUMS.txt` e `RELEASE_NOTES.md` (com as duas mudanças). O `test_install.ps1` **não** foi rodado de novo: o instalador não mudou, só o app dentro dele.

**4. Problemas e limitações**

- O SGS continua instável do lado do BCB. Se ele falhar nas 4 tentativas, a série fica para a próxima atualização, com um aviso só.
- Com "Qtd." e a conta em duas linhas, nomes de instituição ou conta com mais de 150 px são cortados com "…" (o nome inteiro fica no tooltip).

**5. Pendências**

- As mesmas da Fase 7: seu teste em ambiente limpo, autorizar a tag `v1.0.0` e publicar a Release em rascunho.

**6. O que testar manualmente**

- Abra o app (ou instale o novo `dist\Patrion-1.0.0-instalador.exe` por cima) e use "Atualizar agora" em Fontes de dados: CDI, Selic, meta Selic, IPCA e IGP-M sem falha. Se o SGS falhar, deve aparecer um aviso só, com o nome das séries.
- Carteira em 1280 px: coluna "Preço médio / Atual" e "Resultado" visíveis sem rolar. Passe o mouse no preço atual: aparecem fonte, data, tipo e coleta.
- Detalhe de um ativo: "Preço atual" em destaque ao lado do preço médio.

### Fase 7 — Distribuição

Critério de pronto (SPEC §21): a versão v1.0.0 existe, com instalador testado em ambiente limpo.

- **v1.0.0 preparada:** `pubspec.yaml` 1.0.0+1, `CHANGELOG.md` com a seção `[1.0.0]`, instalador, ZIP e notas gerados e conferidos. A tag `v1.0.0` e a Release **não foram criadas** (só com o seu pedido).
- **Instalador testado neste PC** (26 de 26 verificações, `tool/release/test_install.ps1`), com pastas de instalação e de dados de teste: instalação, segunda instância com `.invsave`, recusa de atualizar com o app aberto, atualização 0.9.0 → 1.0.0 por cima, desinstalação mantendo os dados e sem sobras no registro. **Ambiente limpo: não testado** (o Windows Sandbox não está habilitado neste PC; ligá-lo pede administrador e reinicialização). Roteiro no item 6.

**1. O que foi implementado**

- **Instalador** (Inno Setup 6, `installer/patrion.iss`): por usuário em `%LOCALAPPDATA%\Programs\Patrion`, sem administrador (opção "para todos"); Menu Iniciar e atalho opcional na área de trabalho; atualização por cima (AppId fixo); pede para fechar o app aberto (mutex `PatrionAppMutex` criado pelo runner) e nunca o fecha à força; desinstalação sem apagar dados, com mensagem de onde eles ficaram; versão em "Aplicativos instalados"; associação do `.invsave`, removida na desinstalação.
- **Runtime do Visual C++** junto do app (CMake), para abrir num Windows sem o Redistributable.
- **ZIP portátil** com `LEIA-ME.txt` (onde ficam os dados, `--data-dir`, SmartScreen).
- **Avisos de terceiros** (pendência da F5B e da F6): textos do SQLCipher e do OpenSSL 4.0.3 (embutido no `sqlcipher.dll`) na tela Configurações > Sobre > "Licenças de terceiros", junto das licenças do Flutter; `AVISOS_DE_TERCEIROS.txt` no pacote, com as fontes de dados.
- **`.invsave` pelo Explorador:** o duplo clique abre a Sincronização com a prévia da importação (nada é aplicado sem "Aplicar"); com bloqueio, depois do desbloqueio.
- **Instância única por pasta de dados:** a segunda instância entrega o arquivo à janela aberta, que vem para a frente, e sai. Pastas diferentes (`--data-dir`) abrem juntas. No teste do app real apareceu um defeito que os testes unitários não pegavam: no build release, a trava se soltava logo depois da abertura (o AOT removia o campo e o coletor de lixo fechava o arquivo). Corrigido e registrado na D-39.
- **Verificador de atualizações:** Configurações > Atualizações (ao abrir, no máximo uma vez por dia, desligável; "Verificar agora"; versões de teste opcionais; notas; "Abrir página de download"; "Ignorar esta versão") e aviso no Início. Releases do GitHub sem token, SemVer, sem internet não atrapalha.
- **Workflow de release** (`.github/workflows/release.yml`): na tag `vX.Y.Z`, confere a versão, roda formatação, análise e testes, gera os arquivos e cria a Release em **rascunho** (`-beta`/`-rc` = pré-lançamento). "Run workflow" faz um ensaio sem Release.
- **Scripts:** `tool/release/build_release.ps1` (instalador, ZIP, SHA-256, notas), `release_notes.ps1`, `test_install.ps1` e `sandbox_test.ps1`.
- **Pedido extra:** na janela de 1280 px, a tabela da Carteira cabe inteira, até "Resultado" (classe embaixo do ativo, preço médio embaixo da quantidade, percentual embaixo do resultado). Medido com a Segoe UI: 906 px de tabela numa área de 975 px.
- **Docs:** `DISTRIBUICAO.md`, `SOLUCAO_DE_PROBLEMAS.md`, ARQUITETURA, DESENVOLVIMENTO, README, DECISIONS D-38 a D-40 e `url_launcher` na D-02.

**2. Arquivos criados ou alterados (resumo)**

- Novos: `installer/` (`patrion.iss`, `LEIA-ME-PORTATIL.txt`, `RELEASE_TEMPLATE.md`, `AVISOS_DE_TERCEIROS.txt`), `tool/release/*.ps1`, `.github/workflows/release.yml`, `assets/licenses/`, `lib/application/updates/update_checker.dart`, `lib/infrastructure/updates/github_release_feed.dart`, `lib/infrastructure/system/single_instance.dart`, `lib/presentation/services/open_requests.dart`, `lib/presentation/services/native_licenses.dart`, `lib/presentation/screens/updates/update_widgets.dart`, `docs/DISTRIBUICAO.md`, `docs/SOLUCAO_DE_PROBLEMAS.md`.
- Alterados: `lib/main.dart`, `core/config/` (versão, repositório, arquivos recebidos, pasta `instance`), `window_setup.dart`, Sincronização, Configurações, Início, `app.dart`, `session_host.dart`, `providers.dart`, Carteira, `windows/CMakeLists.txt`, `windows/runner/main.cpp`, `pubspec.yaml` (1.0.0, `pub_semver`, `url_launcher`, assets), `.gitignore` (`dist/`).
- Testes novos: largura da Carteira (com a Segoe UI), instância única, opções da linha de comando, verificador (7), adaptador do GitHub (5), telas de atualização e licenças (4), abertura do `.invsave`, regras do instalador (5).

**3. Testes executados e resultados reais**

- `dart format --set-exit-if-changed .`: 200 arquivos, 0 alterados.
- `flutter analyze`: sem problemas.
- `flutter test`: **447 testes passando**.
- `flutter build windows --release`: compilou.
- `tool/release/build_release.ps1`: gerou `Patrion-1.0.0-instalador.exe` (13,6 MB), `Patrion-1.0.0-portatil.zip` (16,3 MB), `SHA256SUMS.txt` e `RELEASE_NOTES.md`.
- `tool/release/test_install.ps1` neste PC (pastas de teste, dados reais intocados): **26 de 26**.
- CI no GitHub Actions (push `ebce697`): **verde** (run 39194666868). Ensaio do workflow de release ("Run workflow", run 39194693238): **verde** em 8 min; instalou o Inno Setup, gerou instalador, ZIP e somas e guardou o artefato `patrion-release-ensaio`, sem criar Release (a etapa da Release ficou como "skipped", como esperado).

**4. Problemas e limitações**

- **Sem teste em ambiente limpo ainda** (critério de pronto): o Windows Sandbox não está habilitado aqui.
- O teste de atualização usa um instalador "0.9.0" gerado do mesmo build (só o instalador tem outra versão): confere o mecanismo de atualização por cima, não uma migração real entre versões do app.
- O teste automático confere que o `.invsave` chega à janela aberta (pelo log); a prévia na tela foi conferida só no teste de widget. A largura da Carteira também foi medida em teste de widget (com a Segoe UI), não numa captura do app.
- Não assinado: aviso do SmartScreen (documentado). Sem atualização automática (Fase 15).
- O ZIP gerado no PowerShell 5.1 usa `\` nos caminhos internos (o Explorador do Windows abre normalmente); o do workflow usa o PowerShell 7.
- As notas da Release saem do CHANGELOG inteiro da 1.0.0, inclusive dois itens internos ("CI: actions/checkout…" e "Especificação: …"); dá para tirá-los antes de publicar.

**5. Pendências**

- Você: teste em ambiente limpo (roteiro abaixo) e autorizar a tag `v1.0.0`. Depois da tag, revisar a Release em rascunho e publicar.
- Você (antiga): Windows Hello (F5B). A chave da brapi (F6) já está cadastrada e testada.
- F8 em diante, conforme a SPEC.

**6. Como executar e o que testar manualmente**

Os arquivos estão em `dist\` (não versionados): `Patrion-1.0.0-instalador.exe`, `Patrion-1.0.0-portatil.zip`, `SHA256SUMS.txt`, `RELEASE_NOTES.md`. Para gerar de novo: `powershell -ExecutionPolicy Bypass -File tool\release\build_release.ps1`.

**Opção A — Windows Sandbox (recomendado):**

1. Ligue o recurso: Painel de Controle > Programas > "Ativar ou desativar recursos do Windows" > **Área Restrita do Windows** (pede reinicialização). Requer Windows 11 Pro (o seu é) e virtualização ligada na BIOS.
2. No PowerShell, na pasta do projeto: `powershell -ExecutionPolicy Bypass -File tool\release\sandbox_test.ps1`. O Sandbox abre e roda sozinho o teste automático (instalar 0.9.0, abrir, `.invsave` por duplo clique, atualizar com o app aberto, atualizar por cima, desinstalar). Espere o PowerShell do Sandbox terminar e veja `dist\sandbox\trabalho\resultado.txt` (deve dizer 26 de 26).
3. Ainda no Sandbox, faça o roteiro manual da opção B com o instalador em `Desktop\patrion-teste\`. O Sandbox é descartável: ao fechar, tudo some.

**Opção B — roteiro manual** (no Sandbox ou num PC sem Flutter; detalhes em `docs/DISTRIBUICAO.md`, "Testes de distribuição"):

1. **Instalar:** dois cliques em `Patrion-1.0.0-instalador.exe`. Confira o SmartScreen ("Mais informações" > "Executar assim mesmo"), que não pede administrador, a opção do `.invsave` marcada, o atalho no Menu Iniciar e o app abrindo no fim.
2. **Usar:** cadastre instituição e conta, registre um depósito e uma compra. Na Carteira, com a janela no tamanho padrão, a coluna "Resultado" aparece sem rolar para o lado.
3. **Fechar e reabrir:** os dados continuam. Configurações > Sobre mostra 1.0.0; "Licenças de terceiros" lista SQLCipher e OpenSSL.
4. **Offline:** sem rede, o app abre com o aviso "Sem conexão"; Configurações > Atualizações > "Verificar agora" mostra "Sem conexão" e nada trava.
5. **Save:** Sincronização > "Salvar arquivo de save". Feche o app e dê dois cliques no arquivo: o app abre na Sincronização com a prévia. Repita com o app aberto: a janela vem para a frente com a prévia, sem abrir outra. (Entre duas instalações: leve o arquivo ao outro PC ou Sandbox.)
6. **Atualizar sem perder dados:** com o app aberto, execute o instalador de novo: ele pede para fechar o app. Feche, continue; os dados continuam. (Com uma versão mais nova no futuro, o mesmo vale.)
7. **Desinstalar sem perder dados:** "Aplicativos instalados" > Patrion > Desinstalar. A mensagem final mostra `%APPDATA%\Patrion`. Confira que a pasta continua com `patrion.db`, `backups\` e `logs\`, que o atalho sumiu e que o `.invsave` não abre mais com o Patrion. Reinstale: a carteira volta como estava.
8. **Portátil:** extraia o ZIP, abra `Patrion\patrion.exe`; ele usa os mesmos dados da instalada (não abra as duas juntas: a segunda só traz a primeira para a frente).

**Neste PC (com Flutter)**, sem tocar nos seus dados: `powershell -ExecutionPolicy Bypass -File tool\release\test_install.ps1 -OldInstaller <instalador 0.9.0> -NewInstaller dist\Patrion-1.0.0-instalador.exe -WorkDir C:\temp\teste -DataDir C:\temp\teste\dados -InstallDir C:\temp\teste\app` (o 0.9.0 sai de `build_release.ps1 -SkipBuild -Version 0.9.0 -OutDir dist-0.9.0`).

### Fase 6 — Dados de mercado

Critério de pronto (SPEC §21): as cotações reais aparecem com fonte e data; o app funciona sem internet.

- **Cotações reais com fonte e data: verificado no app real** (build release, pasta de dados de teste separada da sua): uma ação pela brapi (16/10/2026 23:29, intradiário com até 30 min de atraso), BTC pela CoinGecko, um FII pelo fechamento do COTAHIST (16/10/2026) e Tesouro Selic 2031 pelo Tesouro Transparente (15/10/2026, com o ícone de desatualizado), além de USD e EUR pela PTAX (16/10/2026) e IPCA pelo IBGE (09/2026).
- **Sem internet: verificado no app real**, com o app aberto sem acesso à rede (proxy inexistente só para o processo do Patrion): aviso "Sem conexão", carteira e Início com os últimos valores guardados, cada um com a sua data. Também coberto por testes automáticos.

**1. O que foi implementado**

- **Pendências da F1:** nenhuma fonte é inviável. Finnhub (gratuito: só cotação dos EUA; histórico pago) e Twelve Data (Basic: 8 créditos/min, 800/dia; EUA, câmbio e cripto; B3 pago) confirmados na documentação oficial. Tesouro Transparente e CVM: licença ODbL. O SGS passou a exigir `User-Agent` e o Frankfurter mudou de endereço (D-35).
- **Adaptadores** (um por provedor, atrás de interfaces): BCB SGS e PTAX, IBGE SIDRA, Frankfurter, brapi, B3 COTAHIST, B3 proventos e eventos, Tesouro Transparente, CVM, CoinGecko, Binance, Finnhub, Twelve Data e Yahoo (desligado por padrão). Acesso HTTP com timeout, retentativa com backoff, `Retry-After`, fila e intervalo mínimo por provedor e deduplicação.
- **Cache** nas tabelas `mkt_` (schema 4), por chave natural, cada dado com fonte, data de referência, data de coleta e tipo. Estado de cada provedor em `dev_provider_state` (ligado, último sucesso, último erro, cota do mês).
- **Atualização automática** com o app aberto (5 s depois de abrir e a cada 30 minutos; 15, 60, 240 ou desligada) e **manual**: carteira inteira ("Atualizar agora"), um ativo ("Atualizar este ativo"), histórico ("Baixar histórico") e teste de cada provedor. Só ativos com posição aberta e "cotação automática"; sempre a partir do último dado guardado.
- **COTAHIST:** só os anos (ou os dias recentes) que faltam, a partir do ano inicial configurável (padrão: 5 anos atrás); o ZIP e o TXT são apagados depois da extração, inclusive em falha. Verificado com a B3 real: a pasta de cache fica vazia depois.
- **Câmbio, CDI, Selic e IPCA:** PTAX (alternativa BCE), SGS (CDI, Selic, meta Selic, IPCA, IGP-M) e SIDRA (IPCA). CDI anualizado e IPCA em 12 meses calculados (FORMULAS §2.2). Painel "Câmbio e indicadores" no Início e em Fontes de dados.
- **Patrimônio total em reais** no Início quando há mais de uma moeda (FORMULAS §2.3), indisponível se faltar o câmbio de alguma moeda.
- **Tela "Fontes de dados"** (`/fontes`): o que cada provedor fornece e recebe, licença, limites, estado, liga/desliga, chave de API, teste, intervalo da atualização e ano inicial do histórico.
- **Chaves de API (D-34):** digitadas só na tela, num campo oculto; guardadas em `patrion.apikeys.bin` na pasta de dados, protegido pelo DPAPI do Windows; fora do banco, do save, dos backups e do log; enviadas só em cabeçalho, nunca na URL.
- **Fonte de preço do ativo:** "cotação automática" ou "preço ou saldo informado" no cadastro (sugerida pela classe). Os ativos criados antes da F6 continuam com preço informado; Fontes de dados oferece trocá-los de uma vez.
- **Avaliação:** num ativo com cotação automática, vale o mais recente entre o informado e o de mercado; na mesma data, o informado (FORMULAS §2.1).
- **Save (D-36):** pasta `market/` opcional (marcada por padrão), mesclada pela coleta mais recente; formato 2 só quando leva dados de mercado.
- **brapi (D-37, pedido durante a fase):** na atualização automática, só em horário de pregão da B3 (dias úteis, 10:00 às 18:30 de Brasília) e no máximo a cada 30 minutos por ativo; "Fontes de dados" mostra a cota do mês usada (número, percentual e barra); aviso a partir de 80% (no resumo da atualização e no Início); cota esgotada: a brapi não é chamada e os ativos da B3 usam o fechamento oficial do COTAHIST.
- Decisões D-34 a D-37; FORMULAS §2.1 a §2.3; FONTES_DE_DADOS, SINCRONIZACAO, BANCO e ARQUITETURA atualizados.

**2. Arquivos criados ou alterados (resumo)**

- Domínio: `lib/domain/market/` (`market_data.dart`, `provider_catalog.dart`, `market_price.dart`, `market_indicators.dart`); `domain/portfolio/portfolio_valuation.dart`; `domain/sync/invsave_codec.dart` e `save_manifest.dart` (pasta `market/`).
- Aplicação: `lib/application/market/` (`market_ports.dart`, `market_data_service.dart`, `market_price_book.dart`, `market_overview.dart`), `settings/market_preferences.dart`, `portfolio/portfolio_query.dart`, `sync/save_service.dart`.
- Dados: `data/db/tables.dart` (schema 4) e migração, `repositories/market_repository.dart`, `repositories/provider_state_repository.dart`, `sync/market_save_gateway.dart`.
- Infraestrutura: `infrastructure/market/` (`market_http.dart`, `market_setup.dart`, `providers/*.dart`), `security/api_key_store.dart`, `core/json/exact_json.dart`.
- Interface: `screens/market/data_sources_screen.dart`, `services/market_refresh.dart`, `format/market_labels.dart`; Início, Carteira, detalhe do ativo, cadastro do ativo, diálogo e prévia do save, navegação e `providers.dart`.
- Testes: `test/domain/market/`, `test/application/market/`, `test/application/sync/save_market_test.dart`, `test/data/repositories/market_repository_test.dart`, `test/infrastructure/market/` (com respostas reais em `test/fixtures/market/`), `test/infrastructure/security/api_key_store_test.dart`, `test/presentation/data_sources_screen_test.dart`.

**3. Testes executados e resultados reais**

- `dart format` (nenhuma mudança), `flutter analyze` (sem problemas), `flutter test`: **419 testes passando**; `flutter build windows --release` compilou.
- CI: o primeiro run (commit `5ca9880`) falhou em 2 testes porque a fixture do COTAHIST não tinha ido para o repositório (a regra `COTAHIST_*` do `.gitignore` a excluía no Windows); corrigido com uma exceção para `test/fixtures/`. **CI verde** ([run 39185712361](https://github.com/LuccaBueno/patrion/actions/runs/39185712361), commit `21c9b43`, 419 testes; format, analyze, código gerado e build release passaram).
- Novos: regras do preço de mercado, Tesouro, desatualização, CDI anualizado, IPCA 12 meses (com mês faltando = indisponível), patrimônio em reais; avaliação com preço de mercado; repositório (preços, câmbio, indicadores, Tesouro, cotações) e estado dos provedores (cota mensal); serviço (cotação com fonte e data na carteira, só o código vai ao provedor, provedor desligado, falha com fonte seguinte, PTAX fora → BCE, cota atingida, sem internet com os dados guardados e parada antecipada, histórico só dos trechos que faltam, indicadores incrementais, chamadas simultâneas); save com dados de mercado (ida e volta, coleta mais nova vence, sem a opção, com senha); codec (formato 2, conteúdo alterado, valor não texto); cofre de chaves com o DPAPI real; telas (provedores, chave some da tela, "Atualizar agora" sem internet, cotação da brapi com fonte e data, troca dos ativos antigos para cotação automática); a tela nova em janela estreita. Da D-37: janela de pregão (horários, fim de semana, feriado, fuso), brapi fora do pregão só na manual, intervalo de 30 minutos, aviso de 80%, cota esgotada com o COTAHIST na carteira e contagem nova no mês seguinte, e a cota e o aviso na tela.
- **Verificação com a internet real** (script de verificação fora do repositório, numa pasta de dados de teste, sem chaves): brapi (PETR4), COTAHIST (fechamentos diários e histórico de 01/10 a 16/10/2026), Tesouro, CVM, CoinGecko, PTAX, SIDRA e proventos da B3 (169 registros da PETR4) responderam. Depois, o app real (build release) com a mesma pasta, com e sem rede (capturas só da janela do Patrion).
- **Não verificado com dados reais:** Finnhub, Twelve Data e CoinGecko com chave (precisam das suas chaves; cobertos por testes com respostas reais gravadas) e o SGS do Banco Central (fora do ar, ver item 4).

**4. Problemas e limitações**

- **SGS do Banco Central fora do ar** desde pelo menos 17/10/2026 16:25 até 18/10/2026 22:00: toda consulta com dados responde uma página "Requisição inválida", e o próprio site do SGS (`www3.bcb.gov.br/sgspub`) responde erro 500. Parece indisponibilidade do serviço (fim de semana), não mudança da API, por isso não tratei como fonte inviável. Enquanto isso, CDI, Selic, meta Selic e IGP-M ficam "indisponíveis" (sem nada inventado) e o IPCA vem do IBGE. **Se continuar fora nos próximos dias úteis, me avise para eu procurar uma alternativa** (com sua aprovação, como pede o CLAUDE.md).
- **brapi sem chave** responde agora só PETR4, VALE3, MGLU3 e ITUB4 (MXRF11 e ATIVO2 passaram a pedir chave entre 17 e 18/10). Sem chave, os outros ativos da B3 usam o fechamento oficial do COTAHIST do último pregão.
- Os ativos que você cadastrou antes da F6 estão com "preço informado": use "Usar cotações" em Fontes de dados (ou Editar no ativo) para passá-los à cotação automática.
- O histórico guardado é o preço bruto da fonte. O ajuste por proventos e eventos, o TWR, a rentabilidade por período, a evolução patrimonial e os benchmarks na tela ficam para a F8 (§12; a SPEC não os põe na F6). O PROGRESS da F4 dizia "F6" para essa exibição: ela foi para a F8 porque depende do ajuste por eventos e da tela de benchmarks.
- Sem internet, a primeira atualização ainda tenta duas fontes (cerca de 20 s) antes de concluir que o PC está sem rede.
- Numa janela de 1280 px, a coluna "Resultado" da Carteira fica fora da área visível (a tabela rola na horizontal).
- A cotação da CoinGecko sem chave tem limite baixo e compartilhado por IP; a do Tesouro é a da manhã do último dia útil publicado.
- A cota da brapi é contada só neste PC; se a mesma chave for usada em outro computador, o uso real é maior que o mostrado (a tela avisa).
- O save com dados de mercado usa o formato 2: uma versão anterior do app recusa esse arquivo ("formato mais novo"); atualize o app nos dois PCs ou desmarque a opção.

**5. Pendências**

- Você: testar com a sua chave da brapi (roteiro abaixo); opcionalmente, Finnhub, Twelve Data e CoinGecko.
- Você (da F5B): Windows Hello num PC com o Hello configurado.
- Conferir o SGS de novo num dia útil; se seguir fora, decidir uma alternativa para CDI e Selic.
- F7: instalador e ZIP, associação do `.invsave`, avisos de licença do SQLCipher, do OpenSSL e as atribuições das fontes de dados.
- F8: ajuste por proventos e eventos, TWR, rentabilidade por período, evolução, benchmarks, retorno real e efeito cambial na tela.
- F9: `hypo_runs`; F11: pasta de sincronização.

**6. Como executar e o que testar manualmente**

```powershell
flutter build windows --release
```

ou abra `build\windows\x64\runner\Release\patrion.exe`.

**Roteiro com a sua chave da brapi** (a chave é digitada só no app; não me mande a chave):

1. Abra o app e vá em **Fontes de dados**. No card **brapi**, confira "Envia: só o código do ativo… e a sua chave" e os limites do plano gratuito.
2. Cole ou digite a chave no campo **Chave de API** e clique **Guardar chave**. O campo some e aparece "Chave cadastrada neste computador".
3. Clique **Testar conexão** no card da brapi. Deve aparecer "brapi respondeu corretamente." e o estado "Funcionando · último acesso em …".
4. Se os seus ativos foram cadastrados antes desta fase, use **Usar cotações** no aviso do topo de Fontes de dados (ou **Editar → Preço: Cotação automática** em cada ativo).
5. Clique **Atualizar agora** e espere o aviso de conclusão (sem o SGS, aparece "falha em Banco Central — SGS"; isso é esperado enquanto ele estiver fora do ar).
6. Em **Carteira**, cada ativo da B3 deve mostrar o valor com "brapi · data hora" embaixo. Passe o mouse no valor: tipo (intradiário), coleta e "atraso de até 30 min (plano gratuito da brapi)". Confira um ativo que não seja PETR4, VALE3, MGLU3 ou ITUB4 (sem chave ele viria do COTAHIST).
7. Abra um ativo e veja o card **Dados de mercado** (fonte, data, tipo, coleta, atraso). Clique **Baixar histórico**: o "Histórico guardado" passa a mostrar os dias e o período.
8. Em Fontes de dados, a linha "Cota do mês" da brapi deve contar as requisições (número, percentual e barra). A atualização automática só consulta a brapi em dia útil, das 10:00 às 18:30, e no máximo a cada 30 minutos por ativo: fora desse horário, deixe o app aberto e confira que a data da cotação não muda (a manual consulta a qualquer hora).
9. Opcional: **Apagar** a chave. A brapi passa a atender só PETR4, VALE3, MGLU3 e ITUB4; os outros ativos da B3 voltam a mostrar o fechamento do COTAHIST, com a data do pregão.
10. Sem internet (desligue o Wi-Fi), clique **Atualizar agora**: aparece "Sem conexão…" e os valores continuam, com a data de cada um.
11. Opcional: **Salvar arquivo de save** com "Levar os dados de mercado já baixados" e importe no outro PC; lá, a carteira deve mostrar os mesmos preços e datas mesmo sem internet.

### Fase 5B — Bloqueio do app

Critério de pronto (SPEC §21): os testes obrigatórios de §3 passam, e um banco já existente é convertido para criptografado e volta a abrir no app real, com Windows Hello e com a senha.

- **Com a senha: verificado no app real.**
- **Com o Windows Hello: não foi possível verificar neste PC**, que não tem o Windows Hello configurado (o Windows responde `DeviceNotPresent`). A parte do Hello está implementada e coberta por teste com dublê, mas precisa do seu teste manual num PC com Hello (roteiro abaixo, passo 9).

Antes da F5B, as duas pendências da F5 foram resolvidas (commits `745585a` e `be6f8cc`). CI verde ([run 39156647820](https://github.com/LuccaBueno/patrion/actions/runs/39156647820), commit `ae96edf`, 329 testes).

**1. O que foi implementado**

- **Pendências da F5:**
  - A prévia da importação **avisa, antes de aplicar, quando a carteira resultante fica inconsistente** (venda maior que a posição, transferência sem a ponta de saída, ativo inexistente, moeda diferente). O app aplica o plano numa transação que é sempre desfeita, recalcula a carteira e mostra só as inconsistências novas, com ativo, conta e data. O aviso não bloqueia e é recalculado quando o usuário troca a versão de um conflito. Essa conferência não grava nada nem avança o relógio HLC.
  - **Teste da falha ao reabrir no meio de uma restauração**: o arquivo do backup já está no lugar do banco quando a reabertura falha. O teste confere que o app volta o banco anterior **intacto, registro a registro (inclusive HLCs)**, íntegro, com a mesma identidade e o mesmo HLC, e sem arquivo temporário sobrando.
- **Banco criptografado com SQLCipher** (D-32): o `sqlite3` passou a usar o build do SQLCipher 4.19 (SQLite 3.53.4), sem pacote novo. A chave é aleatória, de 256 bits, passada como chave bruta.
- **Arquivo de chaves** `patrion.keys.json`: a chave do banco embrulhada (AES-256-GCM) pela senha e pela chave de recuperação, com Argon2id (64 MiB, 3 passadas). A senha nunca é guardada.
- **Ativar e desativar** em Configurações → "Bloqueio do app":
  - backup antes (`pre-bloqueio`, `pre-desbloqueio`);
  - conversão conferida (integridade, versão, contagens) e troca em dois tempos, com volta ao estado anterior se algo falhar;
  - ao ativar, os backups antigos da pasta de backups também são criptografados (opção marcada por padrão).
- **Tela de desbloqueio** na abertura; **"Bloquear agora"**; **bloqueio por inatividade** (padrão 15 min; 1, 5, 30, 60 min ou nunca), que fecha o banco, descarta as telas e os provedores e zera a chave.
- **Chave de recuperação** mostrada uma única vez (o diálogo só fecha depois de "Guardei a chave de recuperação"). "Esqueci a senha" pede a chave e uma nova senha. Também dá para trocar a senha e gerar nova chave de recuperação.
- **Windows Hello** opcional: a chave do banco é guardada protegida pelo DPAPI da conta do Windows (`patrion.hello.bin`) e só é lida depois da confirmação do Hello. A limitação (não protege contra quem está logado na mesma conta) aparece nas Configurações.
- **Backups criptografados**: cada um leva o `keyId` nos metadados e uma cópia do arquivo de chaves ao lado. Restaurar converte para a criptografia atual; um backup de uma chave anterior pede a senha da época.
- **Interrupções**: ao abrir, o app reconhece uma ativação ou desativação interrompida pelo estado dos arquivos e segue sem perder dados. Banco criptografado sem o arquivo de chaves mostra como recuperar.
- **Senha do arquivo de save**:
  - ao salvar, "Proteger o arquivo com senha" (marcado por padrão com o bloqueio ativo);
  - o arquivo vira `manifest.json` (sem dados) + `payload.bin` cifrado (AES-256-GCM, Argon2id);
  - ao importar, o app pede a senha; "Importar e gerar novo save" oferece a mesma senha;
  - a versão da F5 recusa esse arquivo dizendo que ele é protegido por senha.
- Documentos: `BLOQUEIO.md` (novo); decisões D-32 e D-33.

**2. Arquivos criados ou alterados**

- `lib/core/crypto/` (novo): `crypto_box.dart` (Argon2id, AES-GCM, aleatórios), `database_key.dart`.
- `lib/domain/`:
  - `security/` (novo): `key_file.dart`, `recovery_key.dart`;
  - `sync/invsave_codec.dart` (`protect`, `unprotect`, `readManifest`) e `sync/save_manifest.dart` (parâmetros da criptografia);
  - `backup/backup_metadata.dart` (`keyId`, motivos novos).
- `lib/application/`:
  - `security/security_ports.dart` e `settings/lock_preferences.dart` (novos);
  - `backup/backup_service.dart` e `backup_ports.dart` (chave, cópia do arquivo de chaves, backups de outra chave, criptografar os antigos);
  - `sync/save_service.dart` (conferência da carteira resultante, senha do arquivo).
- `lib/data/`: `db/app_database.dart` (`open` com chave), `sync/sync_tables_gateway.dart` (aplicação sem avançar o HLC, para a prévia).
- `lib/infrastructure/`:
  - `security/` (novo): `key_file_store.dart`, `database_encryption.dart`, `windows_hello.dart`, `dpapi.dart`;
  - `backup/database_file_inspector.dart` (chave, conversão), `local_backup_file_system.dart`, `pre_migration_backup.dart`.
- `lib/presentation/`:
  - `session/app_session.dart` (fases, desbloqueio, ativar/desativar, restauração com chaves), `session_host.dart`, `inactivity_guard.dart` (novo);
  - `screens/security/` (novo: tela de desbloqueio, seção das Configurações, diálogos);
  - `screens/sync/save_password_dialog.dart` (novo), `sync_screen.dart`, `import_preview_dialog.dart`;
  - `screens/backup/backup_screen.dart`, `settings_screen.dart`, `providers.dart`, `format/sync_labels.dart`;
  - `lib/main.dart`.
- `pubspec.yaml`/`.lock`: SQLCipher pelo hook do `sqlite3`; `pointycastle` 4.0.0, `local_auth` 3.0.2, `ffi` 2.2.0 (D-32). `windows/flutter/` (registro do plugin do `local_auth`) e `windows/CMakeLists.txt` (compilação do plugin no Visual Studio 18).
- `test/`:
  - novos: `presentation/session/app_lock_test.dart`, `presentation/security_screens_test.dart`, `domain/security/key_file_test.dart`, `infrastructure/security/hello_vault_test.dart`, `helpers/fake_security.dart`;
  - ampliados: `application/sync/save_sync_test.dart`, `application/backup/backup_service_test.dart`, `presentation/sync_backup_screens_test.dart`, `helpers/sync_pc.dart`.
- Docs: `BLOQUEIO.md` (novo); `DECISIONS.md`, `BACKUP.md`, `SINCRONIZACAO.md`, `ARQUITETURA.md`, `BANCO.md`, `DESENVOLVIMENTO.md`, `PROGRESS.md`, `README.md`, `CHANGELOG.md`.

**3. Testes executados (18/10/2026)**

- `dart run build_runner build`: sem diferenças no código versionado.
- `dart format --set-exit-if-changed .`: 150 arquivos, 0 alterados.
- `flutter analyze`: "No issues found!".
- `flutter test`: **329 testes, todos passaram** (285 na F5). Entre os novos:
  - **Testes obrigatórios de SPEC §3**, com banco em arquivo e o SQLCipher de verdade (`app_lock_test.dart`, 19 testes):
    - banco ilegível sem a chave: o SQLite não abre ("file is not a database"), o texto não aparece no arquivo, o arquivo de chaves não tem a senha nem a chave;
    - senha errada recusada, o app continua bloqueado;
    - troca de senha sem perda de dados (a antiga deixa de valer);
    - recuperação pela chave (digitada em minúsculas, sem hífens, com O no lugar de 0) com nova senha;
    - bloqueio fecha o banco (consultas falham) e zera a chave; outro início do app pede a senha;
    - backup criptografado restaurável; backup sem criptografia restaurado com o bloqueio ativo fica criptografado; backup de uma chave anterior só restaura com a senha da época; backups antigos criptografados ao ativar continuam restauráveis;
    - migração de schema 2 → 3 com o banco criptografado: backup anterior à migração criptografado, com o arquivo de chaves ao lado, e dados preservados;
    - desativar com a senha (senha errada recusada); Windows Hello com dublê (ativa, desbloqueia, recusa sem confirmação, indisponível não ativa); ativação interrompida; banco criptografado sem arquivo de chaves.
  - Chave de recuperação já pendente quando a sessão nova aparece: o teste falhava antes da correção do bug do item 4.
  - Arquivo de chaves com os **parâmetros de produção** (Argon2id 64 MiB), AAD (uma cópia não serve no lugar da outra), arquivo alterado, formato da chave de recuperação; AES-GCM recusa chave, nonce e AAD errados; DPAPI real.
  - Inatividade com relógio falso (1 min sem uso bloqueia; o uso adia; "nunca" e bloqueio desativado não bloqueiam); tela de desbloqueio; seção das Configurações; diálogo da chave de recuperação.
  - Save com senha: ida e volta, pede a senha, senha errada não muda nada, conteúdo ilegível no arquivo, byte alterado no conteúdo cifrado recusado (mesmo com o SHA-256 refeito), parâmetros de produção, e pela interface (salvar com senha num PC e importar no outro).
  - Pendências da F5: conferência da carteira resultante (3 testes de serviço e 1 de tela) e falha ao reabrir no meio da restauração.
- `flutter build windows --release`: compilou `patrion.exe` (com `sqlcipher.dll`).
- **Execução real do `.exe`** com uma pasta de dados de teste (`--data-dir`), semeada pelos serviços do app com um banco **sem criptografia** já existente (Corretora Exemplo, conta Principal, PETR4: compra de 100 × R$ 30,00) e um backup manual. Comandado por cliques e teclado, conferido por captura da janela do app:
  1. Configurações → "Ativar o bloqueio…" → senha duas vezes → "Ativar". Aviso "Bloqueio ativado. O banco de dados agora é criptografado." e a **chave de recuperação** no diálogo (copiada pelo botão do app).
  2. App fechado. No disco: `patrion.db` criptografado e sem o texto "Corretora Exemplo"; `patrion.keys.json` sem a senha; o backup manual antigo e o `pre-bloqueio` criptografados, cada um com o `.keys.json` ao lado.
  3. App aberto de novo: **tela de desbloqueio**. Senha errada → "Senha incorreta." e continua bloqueado. **Senha certa → Carteira com PETR4, 100 ações, R$ 30,00, custo R$ 3.000,00.**
  4. "Bloquear depois de" = 1 minuto, sem mexer: aos 50 s o app continuava aberto; aos 75 s estava na tela de desbloqueio (**inatividade**).
  5. "Esqueci a senha" → chave de recuperação digitada em minúsculas + nova senha → app aberto com "Senha redefinida.".
  6. "Bloquear agora" → senha antiga recusada → nova aceita.
  7. Backup → "Restaurar" no backup manual (criptografado na ativação) → confirmação → "Backup restaurado". O banco continua criptografado e a Carteira mostra PETR4 com 100 ações.
  8. Log: registra ativação, senha incorreta, bloqueio, redefinição e aberturas, **sem senha, sem chave de recuperação e sem valores**.
  - **Não verificado no app real:** Windows Hello (este PC não tem o Hello configurado; a opção aparece desativada com "não está configurado neste computador", que é o comportamento esperado). Desativar o bloqueio e o save com senha foram verificados só pelos testes automáticos.
- CI: o primeiro run (commit `04d2816`) falhou no build: o runner `windows-latest` passou a usar o Visual Studio 18 (MSVC 14.51), que recusa as corrotinas experimentais usadas pelo plugin `local_auth_windows`. Corrigido em `windows/CMakeLists.txt` (D-32). **CI verde** ([run 39156647820](https://github.com/LuccaBueno/patrion/actions/runs/39156647820), commit `ae96edf`, 329 testes; analyze, format, código gerado e build release passaram).

**4. Problemas e limitações**

- **Bug encontrado na execução real e corrigido:** depois de ativar, a chave de recuperação não aparecia (a tela nova procurava a chave antes de o gerenciador guardá-la). Corrigido (`a398682`), com teste que falhava antes da correção. Também ajustado: depois de uma senha errada, o cursor volta ao campo da senha.
- O Windows Hello não pôde ser testado neste PC (ver acima).
- A chave fica na memória enquanto o app está desbloqueado (é preciso, para o banco funcionar). Ao bloquear, os bytes da chave são zerados, mas o texto do `PRAGMA key` é uma `String` do Dart, que não pode ser zerada: some quando o coletor de lixo a recolhe (D-33).
- Com o Windows Hello ativo, quem está logado na sua conta do Windows consegue ler a cópia da chave sem o Hello (limitação do DPAPI, mostrada nas Configurações; D-24).
- O botão "Copiar" do diálogo da chave de recuperação põe a chave na área de transferência do Windows (que pode ter histórico ativado). Prefira anotar ou imprimir.
- Sem limite de tentativas de senha: o Argon2id (~1 s por tentativa) é o freio (D-33).
- Ao ativar, backups sem criptografia **fora** da pasta de backups (feitos com "Backup em outra pasta") ficam como estão; a tela avisa quantos.
- Trocar a senha não muda as cópias `.keys.json` dos backups já feitos. Eles continuam abrindo com a chave atual do banco (mesmo `keyId`); se o bloqueio for desativado e ativado de novo, um backup antigo pede a senha que valia quando ele foi feito.
- A pasta `build\windows\x64\runner\Release\` tinha uma `sqlite3.dll` de builds antigos (sobra; o app usa a `sqlcipher.dll`). O CI sempre parte do zero. Na distribuição (F7), incluir os avisos de licença do SQLCipher (BSD-3) e do OpenSSL (Apache-2.0).
- Durante uma ação demorada da tela Backup, a barra de progresso aparece atrás do diálogo de confirmação (comportamento da F5, só visual).

**5. Pendências**

- Você: testar o Windows Hello num PC com o Hello configurado (roteiro, passo 9).
- F6: incluir `market/` no save; chaves de API (o `flutter_secure_storage` da D-02 será revisto, D-32).
- F7: associar `.invsave` no instalador; avisos de licença do SQLCipher e do OpenSSL.
- F9: `hypo_runs` e a opção de levar a série no save; telas das carteiras hipotéticas.
- F11: pasta de sincronização (§10.6).
- Da F1: confirmar Finnhub e Twelve Data (F6); licenças do CKAN do Tesouro e do portal da CVM (F6); toolchain Android (futuro).

**6. Como executar e o que testar manualmente**

```powershell
flutter build windows --release
```

**Roteiro: senha, bloqueio por inatividade e chave de recuperação.** Use uma pasta de teste, para não mexer nos seus dados.

Preparação:

1. Abra o app com uma pasta de teste e crie alguns dados (uma instituição, uma conta, um ativo e uma compra):

   ```powershell
   build\windows\x64\runner\Release\patrion.exe --data-dir C:\PatrionTeste\Bloqueio
   ```

   Faça também um backup (Backup → "Fazer backup agora").

Ativar e senha:

2. Configurações → "Bloqueio do app" → "Ativar o bloqueio…":
   - tente uma senha curta ou duas senhas diferentes: o app recusa e explica;
   - use uma senha com 8 caracteres ou mais, deixe marcado "Criptografar também os backups…" e clique em "Ativar".
3. Aparece a **chave de recuperação** (32 caracteres em 8 grupos). Anote-a. O botão "Concluir" só libera depois de marcar "Guardei a chave de recuperação". O aviso "Bloqueio ativado…" aparece nas Configurações.
4. Feche o app. Em `C:\PatrionTeste\Bloqueio\` confira que existe `patrion.keys.json`. Se quiser, abra o `patrion.db` num editor de texto: não aparece nenhum nome que você cadastrou (com o bloqueio desativado, aparecem).
5. Abra o app de novo: aparece **"Patrion bloqueado"**.
   - digite uma senha errada: "Senha incorreta." e nada abre;
   - digite a senha certa: o app abre com os seus dados.
6. Configurações → "Trocar a senha…" (senha atual + nova duas vezes). Depois "Bloquear agora": a senha antiga é recusada e a nova abre.

Bloqueio por inatividade:

7. Configurações → "Bloquear depois de" → "1 minuto". Não mexa no mouse nem no teclado sobre o app por pouco mais de 1 minuto: o app volta à tela de bloqueio. Repita mexendo no app a cada 30 segundos: ele não bloqueia. Depois, volte a 15 minutos (ou escolha "Nunca" para conferir que ele não bloqueia).

Chave de recuperação:

8. Na tela de bloqueio, "Esqueci a senha":
   - digite uma chave errada: o app recusa;
   - digite a chave do passo 3 (pode ser em minúsculas e sem os hífens) e uma nova senha duas vezes: o app abre com "Senha redefinida.";
   - "Bloquear agora": a senha antiga não abre mais; a nova abre;
   - (opcional) "Gerar nova chave de recuperação…": pede a senha e mostra outra chave; a anterior deixa de valer.

Windows Hello (num PC com o Hello configurado: rosto, digital ou PIN):

9. Configurações → ligue "Desbloquear com o Windows Hello": o Windows pede a confirmação.
   - "Bloquear agora" → na tela de bloqueio, "Usar o Windows Hello" → confirme → o app abre;
   - cancele uma vez para ver que nada abre;
   - feche e abra o app e repita;
   - desligue a opção e confira que o botão some da tela de bloqueio.

Backups e save com senha:

10. Backup: os backups aparecem como "criptografado". Restaure o backup do passo 1 (criptografado na ativação): os dados voltam e o app continua com o bloqueio.
11. Sincronização → "Salvar arquivo de save": "Proteger o arquivo com senha" vem marcado; defina uma senha. Em outra pasta de dados (outro "PC", `--data-dir C:\PatrionTeste\B`), "Importar save…": o app pede a senha do arquivo. Com a senha errada, "Senha do arquivo incorreta…"; com a certa, a prévia aparece.

Desativar:

12. Configurações → "Desativar o bloqueio…" → senha. O app reabre sem pedir senha, `patrion.keys.json` some da pasta e os dados continuam. Os backups criptografados continuam pedindo a senha da época para serem restaurados.

Aviso de carteira inconsistente na importação (pendência da F5):

13. Com duas pastas sincronizadas (roteiro da Fase 5) e um ativo com 100 ações nos dois: venda 80 em A e 50 em B (datas diferentes). Salve um save em A e importe em B: a prévia mostra "Depois de aplicar, a carteira fica com 1 operação inconsistente", com o ativo, a conta e a data da venda que fica sem posição.

O que conferir também: o log (`C:\PatrionTeste\Bloqueio\logs\patrion.log`) registra ativação, bloqueios e senhas incorretas sem a senha, sem a chave de recuperação e sem valores.

**Importante:** sem a senha e sem a chave de recuperação, os dados criptografados não podem ser recuperados. Procedimentos de recuperação em `docs/BLOQUEIO.md`.

### Fase 5 — Backup e save

Critério de pronto: os testes de SPEC §10.7 passam (com os casos S1 a S10 de `CASOS_DE_TESTE.md` §9) e a sincronização manual entre duas pastas de dados funciona. As duas coisas foram verificadas: pelos testes automáticos e no executável real, com duas pastas de dados, clicando na interface e nos diálogos do Windows (detalhes no item 3). CI verde ([run 39073060690](https://github.com/LuccaBueno/patrion/actions/runs/39073060690), commit `67c5b2f`, 285 testes).

**1. O que foi implementado**

- **Arquivo de save `.invsave`** (SPEC §10.1 e §10.2): ZIP com `manifest.json`, `manifest.sha256` e `data/<tabela>.jsonl`, com todas as tabelas sincronizáveis, inclusive tombstones. O manifesto tem as versões do formato, do app e do schema, o PC de origem, a data UTC, o HLC máximo, as contagens, o SHA-256 de cada arquivo, o que o autor já recebeu de cada PC (`knownPeers`) e o **campo de criptografia** (`encryption: none`), reservado para a senha do arquivo da F5B (D-24). Nome padrão `Patrion_<PC>_<AAAA-MM-DD_HHmm>.invsave`; ao salvar, um resumo.
- **Importação com mesclagem** (§10.3 e §10.4):
  - validação completa antes de tocar no banco: ZIP, checksums, contagens, HLC máximo, formato, schema (mais novo é recusado; mais antigo é convertido), colunas e referências;
  - prévia com alterações por tabela, conflitos (com a escolha da versão), unificações e possíveis duplicatas;
  - backup automático antes de aplicar e aplicação numa única transação;
  - telas recalculadas na hora e registro no histórico.
- **Regras da mesclagem** (D-29), planejadas em Dart puro: por `id` e HLC; conflito quando o registro mudou dos dois lados desde a última troca (usando o que cada PC sabe do outro); aliases e unificação por chave natural (instituição, conta, ativo, características de renda fixa, configuração compartilhada), com o registro de menor `id` permanecendo; duplicatas só sinalizadas. Toda alteração feita pela mesclagem é carimbada com o HLC local, então A→B e B→A deixam os bancos idênticos.
- **"Importar e gerar novo save"** e aviso, sem bloquear, quando a última sincronização com algum PC tem 7 dias ou mais (§10.5).
- **Backup** (§11): manual na pasta de backups ou em outra pasta; cópia com `VACUUM INTO`, conferida (integridade e versão); data, motivo, schema e versão do app no nome; metadados num `.json` ao lado e em `dev_backups`, com SHA-256 e **campo de criptografia** (D-24, D-30). Backups automáticos antes de migrar (D-19, agora também registrados), de importar e de restaurar, com retenção dos 10 mais recentes de cada tipo.
- **Restauração**: conferência do arquivo antes da confirmação (integridade, schema, SHA-256, sem criptografia), confirmação explícita, backup do estado atual, troca do arquivo e reabertura do banco sem fechar o app. A identidade deste PC e o relógio HLC nunca voltam (D-28).
- **Sessão do banco que pode ser fechada e reaberta** (`presentation/session/`): a interface é remontada do zero quando a sessão troca. É a base do bloqueio da F5B (D-24, itens 5 e 6). Toda leitura de arquivo de banco fechado passa por `DatabaseFileInspector` (D-24, item 1).
- **Schema 3**: `asset_aliases`; tabelas hipotéticas de configuração (só as tabelas, para o save já levá-las e o S10 ser real); `dev_sync_peers`, `dev_sync_history` e `dev_backups`.
- Telas **Sincronização** e **Backup** na navegação. `docs/BACKUP.md` (novo, com o procedimento de recuperação), `SINCRONIZACAO.md` reescrito, decisões D-28 a D-31.

**2. Arquivos criados ou alterados**

- `lib/domain/sync/` (novo): `sync_rows.dart`, `save_manifest.dart`, `invsave_codec.dart`, `save_contents.dart`, `natural_keys.dart`, `merge_planner.dart`. `lib/domain/backup/backup_metadata.dart` (novo).
- `lib/data/`: `db/tables.dart` e `db/app_database.dart` (schema 3, + `.g.dart` e `app_database.steps.dart` gerados); `sync/sync_tables_gateway.dart` (novo); `sync/device_identity_store.dart` (`adopt`); `repositories/sync_peers_repository.dart` e `backup_registry_repository.dart` (novos).
- `lib/application/`: `sync/save_service.dart`, `backup/backup_service.dart`, `backup/backup_ports.dart` (novos).
- `lib/infrastructure/backup/`: `database_file_inspector.dart`, `local_backup_file_system.dart` (novos); `pre_migration_backup.dart` (metadados e inspetor único).
- `lib/presentation/`: `session/app_session.dart`, `session/session_host.dart`, `screens/sync/` (tela e prévia), `screens/backup/backup_screen.dart`, `services/file_dialogs.dart`, `format/sync_labels.dart` (novos); `providers.dart`, `router/app_router.dart`, `screens/dashboard/dashboard_screen.dart` (aviso). `lib/main.dart` passa a abrir a sessão.
- `drift_schemas/patrion/drift_schema_v3.json`; `test/data/db/migrations/patrion/` (`generated/schema_v3.dart`, teste da migração 2 → 3).
- `test/`: `application/sync/save_sync_test.dart`, `application/backup/backup_service_test.dart`, `domain/sync/merge_planner_test.dart`, `domain/sync/invsave_codec_test.dart`, `presentation/sync_backup_screens_test.dart`, `helpers/sync_pc.dart` (novos); `helpers/app_harness.dart` (pastas, provedores extras, `pumpUntil`), `architecture_test.dart` (real × hipotético), `infrastructure/backup/pre_migration_backup_test.dart`.
- `pubspec.yaml`/`.lock`: `archive` 4.5.2, `crypto` 3.0.7 e `file_picker` 13.1.0, já aprovados em D-02.
- Docs: `BACKUP.md` (novo); `SINCRONIZACAO.md`, `DECISIONS.md`, `BANCO.md`, `ARQUITETURA.md`, `DESENVOLVIMENTO.md`, `PROGRESS.md`, `README.md`, `CHANGELOG.md`.

**3. Testes executados (17/10/2026)**

- `dart run build_runner build`: sem diferenças no código versionado.
- `dart format --set-exit-if-changed .`: 130 arquivos, 0 alterados.
- `flutter analyze`: "No issues found!".
- `flutter test`: **285 testes, todos passaram** (232 na F4). Entre os novos:
  - **S1 a S10**, cada um com teste próprio, entre eles:
    - S3: conflito na prévia, padrão = qtd 30, os dois PCs iguais; e escolhendo a versão 20;
    - S6: com o relógio de B 2 dias adiantado, a edição posterior de A vence; sem troca entre as edições, o conflito aparece e a edição de A pode ser escolhida;
    - S7: PETR4 cadastrado nos dois PCs vira um ativo só, com as operações dos dois e 150 ações; um save antigo não ressuscita o absorvido;
    - S8: um byte alterado no conteúdo é recusado e o banco fica intacto; além disso, alterei cada byte do arquivo, um de cada vez, e nenhum produziu importação diferente da original;
    - S9: falha simulada na 4ª escrita, banco e `dev_sync_peers` iguais aos de antes, histórico com a falha;
    - S10: hipotéticas chegam nas tabelas `hypo_`, totais reais de B iguais.
  - Itens de §10.7 que não são S1 a S10: schema mais novo recusado, schema mais antigo convertido, save com senha recusado, arquivo que não é ZIP, manifesto com criptografia, contagens e SHA-256, backup antes de importar.
  - Comparação dos dois PCs depois de A→B e B→A: os bancos ficam idênticos, registro a registro, inclusive nos HLCs.
  - Telas recalculadas depois de importar. Esse teste falha sem a correção do bug descrito no item 4.
  - Backup e restauração com banco em arquivo:
    - nome, metadados, SHA-256 e integridade;
    - retenção;
    - recusas antes de restaurar (inexistente, não é banco, schema mais novo, SHA-256 alterado, criptografado);
    - restauração com backup do estado anterior, identidade e HLC mantidos, e backup de outro PC.
  - Migração 2 → 3 com dados; telas de sincronização e backup (exportar, prévia com conflito, arquivo recusado, confirmação explícita, aviso no Início).
- `flutter build windows --release`: compilou `patrion.exe`.
- **Execução real do `.exe` com duas pastas de dados** (`--data-dir`), cada uma semeada pelos serviços do app com a mesma corretora, conta e PETR4 cadastrados separadamente (A: 100 × R$ 30; B: 50 × R$ 35). Na interface e nos diálogos nativos do Windows, conferido por captura de tela:
  1. A: "Salvar arquivo de save": diálogo do Windows com o nome padrão; resumo com 4 registros (3 KB).
  2. B: "Importar e gerar novo save": prévia com 3 unificações (Corretora Exemplo, Principal, PETR4 (B3)), aplicada, novo save com 11 registros.
  3. A: "Importar save" com o arquivo de B. A Carteira de A mostrou PETR4, 150 ações, preço médio R$ 31,67, custo R$ 4.750,00, atualizada na hora.
  4. A: o mesmo arquivo de novo: "Nenhuma alteração".
  5. A: "Fazer backup agora" e restauração do backup "Antes de importar um save", com a confirmação. O app reabriu o banco sozinho, mostrou o aviso e a Carteira voltou a 100 ações. Reimportei o save de B e voltou a 150.
  6. Fechados os dois apps, comparei os bancos: **as 12 tabelas sincronizáveis estão idênticas** nas duas pastas (11 registros, inclusive HLCs), os `device_id` são diferentes, todos os backups têm o `.json`, e os logs não têm avisos nem erros (só contagens, nenhum valor).

**4. Problemas e limitações**

- **Bug encontrado na execução real e corrigido:** depois de importar, a Carteira de B continuava com os dados antigos até reabrir o app. As escritas da mesclagem não avisavam as consultas observadas do Drift. Corrigido, com teste que falhava antes da correção.
- Também na execução real: a prévia em A mostrava "Excluídos 1" em Instituições, Contas e Ativos. Eram os cadastros absorvidos em B chegando já excluídos; nada de A seria excluído. Agora eles não contam como exclusões, e a prévia explica numa nota. Conferido por teste; não repeti esse passo no `.exe`.
- O arquivo de save **não é criptografado** (a senha do arquivo é da F5B/F11). A tela avisa.
- No diálogo de **salvar**, o filtro mostra "All Files (*.*)": o `file_picker` 13.1.0 não repassa o filtro no Windows (D-31). O nome sugerido já termina em `.invsave`; o diálogo de abrir filtra `*.invsave`.
- Com as duas pastas no mesmo PC, os dois "computadores" aparecem com o mesmo nome (o nome do Windows). O identificador do dispositivo, em Configurações, é diferente.
- `market/` (dados de mercado) não vai no save: ainda não há dados de mercado no banco (F6). Chaves de API também não existem ainda.
- A importação não confere a consistência da carteira resultante: edições concorrentes podem gerar, por exemplo, uma venda maior que a posição. O Início já avisa sobre operações inconsistentes.
- Não simulei uma falha ao reabrir o banco no meio da restauração (o caminho que volta o arquivo anterior). Ele está implementado e documentado, mas sem teste automático.
- A conversão de saves de schema antigo foi testada com um save de schema 2 montado no teste: não existem saves reais anteriores à F5.

**5. Pendências**

- F5B: senha do arquivo de save (o campo `encryption` do manifesto já existe), backups criptografados (o campo `encryption` dos metadados já existe), bloqueio por inatividade sobre a sessão reabrível.
- F6: incluir `market/` no save, opção de exportar chaves de API (desmarcada, com aviso).
- F7: associar `.invsave` no instalador (abrir com duplo clique leva à importação, §10.6).
- F9: `hypo_runs` e a opção de levar a série no save; telas das carteiras hipotéticas.
- F11: pasta de sincronização (§10.6).
- Da F1: confirmar Finnhub e Twelve Data (F6); licenças do CKAN do Tesouro e do portal da CVM (F6); toolchain Android (futuro).

**6. Como executar e o que testar manualmente**

```powershell
flutter build windows --release
```

**Roteiro: sincronização entre duas pastas de dados no seu PC**

Preparação:

1. Crie duas pastas, por exemplo `C:\PatrionTeste\A` e `C:\PatrionTeste\B`, e uma pasta para os arquivos de save, `C:\PatrionTeste\saves`.
2. Abra dois terminais do PowerShell na raiz do repositório e inicie um "PC" em cada:

   ```powershell
   build\windows\x64\runner\Release\patrion.exe --data-dir C:\PatrionTeste\A
   ```

   ```powershell
   build\windows\x64\runner\Release\patrion.exe --data-dir C:\PatrionTeste\B
   ```

   As duas janelas podem ficar abertas ao mesmo tempo. Em Configurações, confira que cada uma mostra a sua pasta de dados e um identificador de dispositivo diferente (o nome do computador é o mesmo).

Primeira sincronização, com cadastros repetidos:

3. **Em A**:
   - em Cadastros, crie a instituição "Corretora Exemplo", a conta "Principal" e o ativo PETR4 (Ações BR, B3);
   - em Operações, registre uma compra de 100 × R$ 30,00.
4. **Em B**: crie os mesmos cadastros (mesmos nomes, separadamente) e uma compra de 50 × R$ 35,00.
5. **Em A**: Sincronização → "Salvar arquivo de save". Salve em `C:\PatrionTeste\saves`. Confira o resumo (contagens por tabela).
6. **Em B**: Sincronização → "Importar e gerar novo save…" → escolha o arquivo de A. Na prévia, devem aparecer 3 cadastros repetidos que serão unificados (instituição, conta e PETR4). Clique em "Aplicar e gerar novo save" e salve o novo arquivo na mesma pasta.
7. **Em B**: a Carteira mostra um único PETR4 com 150 ações, preço médio R$ 31,67.
8. **Em A**: Sincronização → "Importar save…" → arquivo gerado por B → Aplicar. A Carteira de A também mostra 150 ações. Em Cadastros, há uma instituição, uma conta e um PETR4.

Idempotência e arquivo antigo:

9. **Em A**: importe de novo o mesmo arquivo de B. A prévia deve dizer "Nenhuma alteração".
10. **Em B**: importe o primeiro save de A (o do passo 5, que é antigo). Nada deve mudar, e nenhum PETR4 repetido volta.

Conflito:

11. **Em A**: edite a compra de 100 para 120 ações. **Depois, em B**, edite a mesma compra para 130.
12. **Em A**: salve um save. **Em B**: "Importar e gerar novo save" com ele. A prévia mostra "Conflitos (1)", com as duas versões lado a lado; a de B (mais recente) vem marcada.
    - para testar o padrão, aplique como está;
    - para testar a escolha, marque "Usar a recebida".
13. **Em A**: importe o save gerado por B. Não deve aparecer conflito, e os dois PCs ficam com o mesmo valor (130 no padrão, 120 se você escolheu a recebida).

Exclusão:

14. **Em A**: exclua uma operação, salve um save e importe em B. A prévia mostra 1 excluído em Operações, e a operação some em B.

Arquivo alterado:

15. Copie um `.invsave`, abra a cópia num editor hexadecimal (ou mude a extensão para `.zip` e edite um `data\*.jsonl` dentro dele) e tente importar. Deve aparecer "O arquivo de save está corrompido ou foi alterado… Nada foi importado".

Backup e restauração:

16. **Em A**: Backup → "Fazer backup agora". O backup aparece na lista e em `C:\PatrionTeste\A\backups\`, com um `.json` ao lado.
17. Registre uma operação nova. Depois clique em "Restaurar" no backup do passo 16:
    - o botão só libera depois de marcar "Entendo que os dados atuais serão substituídos";
    - depois de restaurar, o app reabre sozinho, mostra o aviso com o arquivo do estado anterior, e a operação nova não está mais lá;
    - a lista ganhou um backup "Antes de restaurar um backup".
18. Importe de novo o último save de B em A: o que veio de B volta.

Aviso de sincronização antiga:

19. (Opcional, só com as pastas de teste.) Feche as janelas. Para ver o aviso no Início sem esperar 7 dias, adiante o relógio do Windows em 8 dias e abra A. O Início deve avisar "A última sincronização com <PC> foi há 8 dias". Volte o relógio depois.

O que conferir também: os logs (`C:\PatrionTeste\A\logs\patrion.log`) registram exportações, importações, backups e restaurações só com contagens, sem valores.

Para recuperação manual sem o app, veja `docs/BACKUP.md`.

### Fase 4 — Motor financeiro

Critério de pronto: os casos de `CASOS_DE_TESTE.md` que pertencem ao motor financeiro (§1 a §7) passam. O §8 (backtest) é da F9 e o §9 (sincronização) é da F5, conforme a SPEC §21; eles ficam para essas fases. CI verde ([run 39068071876](https://github.com/LuccaBueno/patrion/actions/runs/39068071876), commit `88cc5f0`, 232 testes).

**1. O que foi implementado**

- **Potência, logaritmo e exponencial em `Decimal`** (`DecimalMath.ln`, `exp`, `pow` com expoente fracionário), sem `double`, em ponto fixo de 60 casas e resultado com 20 (D-26).
- **Juros** (`Interest`): simples e compostos, taxa equivalente, nominal ↔ efetiva, fatores compostos e lineares entre datas nas bases 252, /365, /360 e 30E/360.
- **Calendário de dias úteis** (`BusinessCalendar`): feriados nacionais da ANBIMA (fixos; Carnaval, Sexta-feira Santa e Corpus Christi pela Páscoa; 20/11 a partir de 2024), contagem de dias úteis, próximo dia útil e soma de dias úteis.
- **CDI e Selic** (`IndexAccrual`): fator diário na base 252, percentual do indexador, acumulado de séries diárias, taxa constante e spread.
- **XIRR** (`Xirr`): dias corridos ÷ 365, Newton protegido por bisseção, "indisponível" sem solução e aviso quando há várias trocas de sinal.
- **Retornos** (`Returns`, `Twr`, `PeriodReturns`, `FxDecomposition`): simples, acumulado, real, anualização e CAGR, TWR, retornos diários, mensais e anuais, decomposição do efeito cambial, e `ReturnMethod` para rotular a metodologia.
- **Desempenho da carteira real** (`PerformanceCalculator`): fluxos do investidor a partir das operações; resultado total com e sem proventos; MWR (TIR) líquido, sem proventos e bruto (antes de custos); por ativo e por moeda (D-27).
- **Interface:**
  - Dashboard: novos cards "Resultado total" e "Rentabilidade (TIR)", com o período e um tooltip que explica a metodologia (MWR × TWR). Com menos de um ano, a TIR aparece como retorno do período.
  - **Os valores dos cards não quebram mais linha** (pedido do usuário): o valor fica numa linha e a fonte diminui se não couber. O percentual do resultado não realizado foi para a nota do card.
  - Detalhe do ativo: card "Desempenho" com resultado total e sem proventos, TIR líquida, sem proventos e bruta, aplicado, vendas e resgates, custos e impostos.
- `FORMULAS.md` §4 a §10; decisões D-26 e D-27; `ARQUITETURA.md` atualizado.

**2. Arquivos criados ou alterados**

- `lib/core/`: `money/decimal_math.dart` (`ln`, `exp`, `pow`, `rescale`), `time/local_date.dart` (`addMonths`, `weekday`, `isWeekend`).
- `lib/domain/finance/` (novo): `business_calendar.dart`, `interest.dart`, `index_accrual.dart`, `cash_flow.dart`, `returns.dart`.
- `lib/domain/portfolio/performance.dart` (novo); `portfolio_valuation.dart` (referência da documentação).
- `lib/application/portfolio/portfolio_query.dart` (`performance` e `assetPerformance`).
- `lib/presentation/`: `screens/dashboard/dashboard_screen.dart`, `screens/portfolio/asset_detail_screen.dart`, `widgets/common.dart` (`PnlText.singleLine`), `format/labels.dart`, `format/performance_format.dart` (novo).
- `test/`: `domain/finance/reference_cases_test.dart`, `finance_functions_test.dart`, `business_calendar_test.dart`, `domain/portfolio/performance_test.dart` (novos); `core/money/decimal_math_test.dart`, `core/time/local_date_test.dart`, `presentation/portfolio_screens_test.dart` (ampliados).
- Docs: `FORMULAS.md`, `DECISIONS.md`, `ARQUITETURA.md`, `PROGRESS.md`, `CHANGELOG.md`.

**3. Testes executados (17/10/2026)**

- `dart format --set-exit-if-changed .`: 101 arquivos, 0 alterados.
- `flutter analyze`: "No issues found!".
- `flutter test`: **232 testes, todos passaram** (175 na F3). Entre os novos:
  - `CASOS_DE_TESTE.md`:
    - §2: R$ 11.268,25;
    - §3: 0,948879% a.m. e 0,044982% ao dia útil;
    - §4: 0,846915% e R$ 1.008,47, também acumulando 21 taxas diárias e contando os 21 dias úteis pelo calendário;
    - §5: 9,9714% a.a.;
    - §6: TWR −1,00% e MWR −3,7093% a.a., também a partir de operações;
    - §7: USD 10%, BRL 21%, efeitos de 10%, 10% e 1%;
    - o §1 continua passando (`portfolio_calculator_test.dart`) e foi repetido no cálculo de desempenho.
  - `ln`, `exp` e `pow` contra valores conhecidos com 20 casas.
  - Feriados de 2025, Páscoa e os 252 dias úteis de 2025.
  - XIRR negativo, fora de ordem, sem solução e com várias trocas de sinal; TWR com retirada e sem capital; retornos por mês, ano e dia.
  - Widget: os valores dos cards do dashboard ficam numa linha com valores na casa das centenas de bilhões, em janela de 960 × 640. Conferi que esse teste falha se o ajuste for removido.
- `flutter build windows --release`: compilou `patrion.exe`.
- **Execução real do `.exe`** com `--data-dir` temporário e uma carteira de exemplo gravada pelos serviços do app:
  - dashboard com todos os valores numa linha (patrimônio R$ 1.410.149,56, resultado total +R$ 160.149,56, TIR +8,23% a.a. de 10/01/2023 a 16/10/2026);
  - detalhe do ativo com o card "Desempenho" (resultado total +R$ 108.915,00, conferido à mão);
  - o fechamento pela janela encerrou o processo.

**4. Problemas e limitações**

- **TWR, retornos por mês e ano, retorno real, efeito cambial e benchmarks** estão prontos e testados no domínio, mas **não aparecem na tela**: dependem do histórico de cotações, do IPCA e do câmbio (F6). Calcular o TWR com preços informados de vez em quando exigiria inventar valores intermediários (regra 1, D-27).
- A TIR da carteira considera só os investimentos: o caixa parado nas contas fica fora (o card diz isso).
- Os truncamentos da B3 no CDI (8 e 16 casas) não são aplicados; a diferença fica abaixo de um centavo em valores usuais.
- O calendário tem só os feriados nacionais. Feriados extraordinários podem ser passados ao calendário, mas ainda não há tela para isso.
- IPCA+ (pró-rata da inflação) e a marcação a mercado de títulos ficam para a F8 (SPEC §12.2), quando houver as séries.
- `CASOS_DE_TESTE.md` §8 (backtest) e §9 (sincronização) não foram executados nesta fase: são da F9 e da F5.

**5. Pendências**

- F5: backup, restauração, `dev_backups` e o arquivo de save (§10 e §11), com a preparação de D-24.
- F6: mostrar TWR, rentabilidade por período, evolução, benchmarks, retorno real e efeito cambial com dados reais.
- Da F1: confirmar Finnhub e Twelve Data (F6); licenças do CKAN do Tesouro e do portal da CVM (F6); toolchain Android (futuro).

**6. Como executar e o que testar manualmente**

```powershell
flutter run -d windows
# ou
build\windows\x64\runner\Release\patrion.exe
```

Roteiro sugerido:

1. Com a carteira da F3 (ou o caso de `CASOS_DE_TESTE.md` §1), informe um preço para o ativo e abra o **Início**:
   - "Resultado total" = lucro realizado + resultado não realizado + proventos;
   - "Rentabilidade (TIR)" mostra o período; passe o mouse no ícone (i) para ler a explicação MWR × TWR;
   - com menos de um ano de histórico, aparece "% no período" em vez de "% a.a.".
2. Diminua a janela até o tamanho mínimo: nenhum valor dos cards deve quebrar linha (a fonte diminui).
3. No detalhe do ativo, confira o card "Desempenho": com proventos, a TIR é maior que "sem proventos"; a bruta é maior que a líquida quando há custos.
4. Apague o preço do ativo: resultado total e TIR ficam "indisponíveis", com o motivo no tooltip.
5. Para conferir o §6: compre 100 × R$ 10,00 em 01/01/2024 e 50 × R$ 20,00 em 01/01/2025, e informe o preço R$ 12,60 em 01/01/2026. A TIR do ativo deve ser −3,71% a.a.

### Fase 3 — Carteira real

Critério de pronto atendido: os dados persistem depois de reiniciar o app. Isso foi verificado por teste automático (banco em arquivo fechado e reaberto) e no executável real (dados gravados, app fechado e reaberto, mesmos valores na tela). CI verde ([run 39064585361](https://github.com/LuccaBueno/patrion/actions/runs/39064585361), commit `f99c5f2`, 175 testes).

**1. O que foi implementado**

- **Schema 2** com `institutions`, `accounts`, `assets`, `fixed_income_terms`, `operations` e `manual_valuations`, todas sincronizáveis (campos de sync, índice em `hlc`, chaves estrangeiras). A migração 1 → 2 é passo a passo (`stepByStep`), com snapshot e teste de preservação de dados.
- **Backup automático antes de qualquer migração** (pendência da F2, SPEC §11, D-19): antes de abrir o banco, o app lê o `user_version`. Se ele for antigo, grava uma cópia com `VACUUM INTO` em `backups\`, confere integridade e versão e só então migra. Se o backup falhar, o banco não é aberto. Um banco de versão mais nova é recusado. Ficam os 10 backups de migração mais recentes.
- **Cadastros** (`RegistryService`): instituições, contas (com arquivamento) e ativos de todas as classes da SPEC §6, com as características de renda fixa. As chaves naturais são aplicadas pelo app. Exclusão só de cadastros sem uso, sempre lógica.
- **Todos os tipos de operação de §7** (`OperationService`): validação por tipo, moeda igual à do ativo e aviso de duplicata com confirmação. Também recusa alterações que criem inconsistência (venda maior que a posição, inclusive ao editar ou excluir uma operação antiga). Transferências entre contas (dinheiro ou custódia) são gravadas em par. O ajuste manual exige justificativa (D-21).
- **Preço informado manualmente** (`ValuationService`): preço unitário (vale para todas as contas) ou saldo por conta, sempre com a data de referência. Sem preço, o valor fica "indisponível" e o patrimônio aparece como parcial (D-22).
- **Posições** (`PortfolioCalculator`, Dart puro): quantidade, custo, preço médio com custos, lucro realizado, proventos bruto e líquido e caixa por conta. Tudo é recalculado a partir de todas as operações a cada alteração, então editar uma operação antiga recalcula as seguintes (D-20, `FORMULAS.md`). Os casos de `CASOS_DE_TESTE.md` §1 passam.
- **Telas:**
  - Início (dashboard inicial): patrimônio, valor investido, valor de mercado, caixa, resultado não realizado e realizado, proventos, alocação por classe e por instituição, maiores posições e vencimentos em 90 dias. Os totais são separados por moeda, há avisos de caixa negativo e de inconsistências, e a data dos preços aparece no topo.
  - Carteira: posições em tabela ordenável, com busca e opção de mostrar as encerradas.
  - Detalhe do ativo: posição por conta, características do título, preços informados e operações.
  - Operações: busca, filtro por conta e grupo, ordenação, criação, edição e exclusão; formulário que se adapta ao tipo.
  - Cadastros.
- Formatação e leitura de números pt-BR direto do `Decimal` (D-23). Cabeçalho das telas se ajusta a janelas estreitas.
- Decisões D-19 a D-23 registradas; `FORMULAS.md` criado; `BANCO.md`, `ARQUITETURA.md`, `DESENVOLVIMENTO.md`, README e CHANGELOG atualizados.

**2. Arquivos criados ou alterados**

- `lib/core/`: `money/decimal_math.dart`, `time/local_date.dart` (novos).
- `lib/domain/portfolio/`: `codes.dart`, `entities.dart`, `operation_type.dart`, `operation_validator.dart`, `portfolio_calculator.dart`, `portfolio_valuation.dart`, `portfolio_summary.dart` (novos).
- `lib/data/`: `db/tables.dart`, `db/app_database.dart` (+ `.g.dart`, `app_database.steps.dart` gerado); `repositories/` `institution_repository.dart`, `asset_repository.dart`, `operation_repository.dart`, `manual_valuation_repository.dart`, `portfolio_repositories.dart` (novos).
- `lib/application/portfolio/`: `registry_service.dart`, `operation_service.dart`, `valuation_service.dart`, `portfolio_query.dart` (novos).
- `lib/infrastructure/backup/pre_migration_backup.dart` (novo); `lib/main.dart` (chama o backup antes de abrir o banco).
- `lib/presentation/`: `format/` (formatação e rótulos), `widgets/common.dart`, `screens/dashboard/`, `screens/portfolio/` (carteira e detalhe), `screens/operations/` (tabela e diálogos), `screens/registry/`, `router/app_router.dart`, `providers.dart`. Removido `screens/home_screen.dart`.
- `drift_schemas/patrion/drift_schema_v2.json`; `test/data/db/migrations/patrion/` (`migration_test.dart`, `generated/schema_v2.dart`).
- `test/`: `core/money/`, `core/time/local_date_test.dart`, `domain/portfolio/` (3 arquivos), `application/portfolio/portfolio_services_test.dart`, `infrastructure/backup/pre_migration_backup_test.dart`, `presentation/format/formatters_test.dart`, `presentation/portfolio_screens_test.dart`, `helpers/app_harness.dart`, `helpers/portfolio_fixture.dart`; `data/db/database_test.dart` (tabelas novas).
- Docs: `FORMULAS.md` (novo); `DECISIONS.md`, `BANCO.md`, `ARQUITETURA.md`, `DESENVOLVIMENTO.md`, `PROGRESS.md`, `README.md`, `CHANGELOG.md`.

**3. Testes executados (17/10/2026)**

- `dart run build_runner build`: sem diferenças no código versionado.
- `dart format --set-exit-if-changed .`: 90 arquivos, 0 alterados.
- `flutter analyze`: "No issues found!".
- `flutter test`: **175 testes, todos passaram** (70 na F2). Entre os novos:
  - casos de `CASOS_DE_TESTE.md` §1, inclusive a edição da operação 1;
  - todos os tipos de operação;
  - migração 1 → 2 com dados;
  - backup antes da migração: banco novo, banco já atual, backup íntegro, falha que impede a migração, banco mais novo recusado e retenção;
  - persistência ao fechar e reabrir;
  - telas, nos temas claro e escuro, em janela de 960 × 640.
- `flutter build windows --release`: compilou `patrion.exe`.
- **Execução real do `.exe`** com `--data-dir` temporário:
  - Banco no **schema 1**, como o de um usuário da F2, com tema escuro gravado. O app criou `backups\patrion_2026-10-17_19-43-12-749Z_pre-migracao_v1-v2_app-0.1.0.db`, migrou ("Banco aberto (schema 2)" no log) e manteve o tema escuro.
  - Depois gravei uma carteira de exemplo nesse banco, fechei e reabri o app. Nenhum backup novo (o banco já estava no schema 2), e as telas mostraram os mesmos dados, conferidos por captura de tela: dashboard (lucro realizado R$ 470,40, proventos R$ 45,00, caixa R$ 12.630,00), Carteira, Operações, formulário de nova operação e Detalhe do ativo.
  - O fechamento pela janela encerrou o processo.

**4. Problemas e limitações**

- Encontrado na execução real: os ícones novos da navegação apareciam vazios porque o build incremental reaproveitou a fonte de ícones reduzida da F2. Resolvido com `flutter clean`; documentado em `DESENVOLVIMENTO.md` (o CI sempre parte do zero).
- No `.exe` real, conferi as telas com dados e a abertura do formulário. Criar uma operação pela interface foi testado só nos testes de widget, não no executável.
- Sem câmbio até a F6: cada moeda tem seus totais, sem conversão para BRL.
- Retorno mostrado é o simples sobre o custo, rotulado como tal. Rentabilidade por período, TWR, MWR, evolução patrimonial e benchmarks ficam para a F4 e a F6, e o dashboard avisa isso.
- O caixa é calculado de todas as operações. Quem não registra depósitos vê caixa negativo, com um aviso explicando o porquê.
- O backup antes da migração ainda não é registrado em `dev_backups` (sem SHA-256). Isso entra na F5, com backup manual e restauração.
- Na mesma data, operações criadas no mesmo milissegundo não têm ordem garantida (UUID v7). Só faz diferença para as pontas de transferência, que são tratadas à parte.

**5. Pendências**

- F5: registrar backups em `dev_backups`, backup manual, restauração e procedimento de recuperação (SPEC §11).
- F5: deixar backup, restauração e o manifesto do save preparados para o bloqueio do app (DECISIONS D-24, itens 1 a 6).
- F5B (v1.x, registrada na SPEC §3 e §21): bloqueio do app com SQLCipher, senha, Windows Hello, bloqueio por inatividade e chave de recuperação. Não implementada.
- Da F1: confirmar Finnhub e Twelve Data (F6); licenças do CKAN do Tesouro e do portal da CVM (F6); toolchain Android (futuro).

**6. Como executar e o que testar manualmente**

```powershell
flutter run -d windows
# ou
build\windows\x64\runner\Release\patrion.exe
```

Na primeira abertura com o banco da F2, confira `%APPDATA%\Patrion\backups\`: deve haver um `patrion_..._pre-migracao_v1-v2_app-0.1.0.db`. O tema escolhido antes continua.

Roteiro sugerido:

1. **Cadastros:**
   - Crie uma instituição e uma conta.
   - Crie um ativo (ex.: PETR4, Ações BR, B3) e um título de renda fixa (classe Renda fixa, com taxa, emissão e vencimento).
   - Tente criar a mesma instituição de novo: deve aparecer um aviso.
2. **Operações:** registre o caso de `CASOS_DE_TESTE.md` §1:
   - compra de 100 × 30,00 com 5,00 de custos;
   - compra de 50 × 36,00 com 4,00;
   - venda de 60 × 40,00 com 6,00;
   - dividendo de 90 × 0,50;
   - desdobramento de 1 para 2.
   - Em Carteira, confira 180 ações a R$ 16,03; no detalhe, lucro realizado de R$ 470,40 e proventos de R$ 45,00.
3. Edite a primeira compra para 200 ações e veja tudo ser recalculado. Tente vender mais do que tem: deve ser recusado.
4. Grave uma operação igual a outra: deve aparecer "Possível duplicata".
5. **Preço:** no detalhe do ativo, use "Informar preço". O valor de mercado e o resultado aparecem com a data. Sem preço, aparece "indisponível".
6. Registre um depósito e veja o caixa. Faça uma transferência entre duas contas, de dinheiro e de ativo.
7. **Persistência:** feche e reabra o app; tudo continua lá.
8. Repita algumas telas no tema claro e com a janela no tamanho mínimo.

### Fase 2 — Fundação

Critério de pronto atendido: CI verde ([run 39059157741](https://github.com/LuccaBueno/patrion/actions/runs/39059157741), commit `c3bce2d`) e testes de HLC e dos repositórios passando.

**1. O que foi implementado**

- Camadas `core/`, `domain/`, `application/`, `data/`, `infrastructure/` e `presentation/`, com teste automático das regras de dependência e da proibição de `double` fora de `presentation/` (`test/architecture_test.dart`).
- Drift com migrações: `AppDatabase` (schema versão 1: `dev_identity`, `dev_settings`, `shared_settings`), snapshot em `drift_schemas/`, auxiliares de teste gerados e teste que compara o schema do código com o snapshot. Conversor de `Decimal` para `TEXT` canônico (D-03).
- Infraestrutura de sincronização: UUID v7, HLC (`core/sync/hlc.dart`), `device_id` criado na primeira execução, último HLC persistido em `dev_identity`, mixin `SyncColumns` e `SyncRepository` (insert, update, tombstone, consultas que ignoram excluídos, todas em transação). Repositório concreto: `SharedSettingsRepository`, com chave natural aplicada pelo app.
- Pastas (D-05) com `--data-dir` e `--cache-dir`; logs rotativos (D-16); erros por tipo (rede, dados, cálculo, interno); captura de erros não tratados; tela de erro de inicialização.
- Navegação lateral (`go_router`), temas claro e escuro (D-18), preferência de tema por dispositivo, telas Início (placeholder até a F3) e Configurações (tema, pastas, identificador do dispositivo, versão). Janela com tamanho mínimo 960 × 640.
- Ícone `.ico` (16 a 256 px) e PNG do símbolo gerados por `tool/gen_app_icon.dart` a partir do SVG (D-17).
- CI no GitHub Actions (`windows-latest`, Flutter 3.47.7, `contents: read`): código gerado atualizado, formatação, análise, testes e build.
- D-05 complementada: o COTAHIST bruto é apagado do cache depois da extração (pedido do usuário). Novas decisões D-13 a D-17.

**2. Arquivos criados ou alterados**

- `lib/`: `main.dart`; `core/` (config, ids, sync/hlc, time, errors); `domain/settings/`; `application/settings/`; `data/` (db, sync, repositories); `infrastructure/` (logging, system); `presentation/` (app, providers, router, shell, screens, theme).
- `test/`: core, data (inclui migrations/generated), application, infrastructure, presentation, `architecture_test.dart`, `helpers/test_database.dart`. Removido `test/widget_test.dart`.
- Raiz: `pubspec.yaml`/`.lock`, `build.yaml`, `analysis_options.yaml`, `drift_schemas/`, `tool/gen_app_icon.dart`, `.github/workflows/ci.yml`, `windows/runner/resources/app_icon.ico`, `assets/branding/patrion-simbolo-256.png`, `README.md`, `CHANGELOG.md`, `CLAUDE.md` (comandos).
- Docs: `ARQUITETURA.md`, `SINCRONIZACAO.md`, `DESENVOLVIMENTO.md` (novos); `DECISIONS.md`, `BANCO.md`, `PROGRESS.md` (alterados).

**3. Testes executados (17/10/2026)**

- Local: `dart run build_runner build` sem diferenças no código versionado; `dart format --set-exit-if-changed .`: 47 arquivos, 0 alterados; `flutter analyze`: "No issues found!"; `flutter test`: 70 testes, todos passaram; `flutter build windows --release`: compilou `patrion.exe`.
- Execução real do `.exe` com `--data-dir` temporário: janela "Patrion" abriu e respondeu, criou `patrion.db`, `backups\`, `logs\` e o cache; o log registrou início e "Banco aberto (schema 1)"; fechou com código 0. Conferi por captura de tela a tela inicial (tema claro, navegação lateral, símbolo e ícone na barra de título).
- `.ico` lido pelo Windows (System.Drawing) em 16, 24, 32 e 48 px e conferido visualmente.
- CI: todos os passos com sucesso (run 39059157741).

**4. Problemas e limitações**

- O build Windows exige o **Modo de Desenvolvedor** ligado (links simbólicos dos plugins). Documentado em `DESENVOLVIMENTO.md` e no README.
- Testes de widget com Drift precisam desmontar o app ao final (senão o fechamento do banco trava a execução). Resolvido com `withApp` e documentado.
- `build_runner` fica em 2.16.2 por limite do `drift_dev` (D-14).
- O tema escuro foi conferido só pelos testes de widget, não por captura de tela.
- O backup automático antes de migrações (SPEC §11) ainda não existe; só será necessário quando surgir o schema 2, e entra com o backup na F5 (ou antes, na F3, se a F3 criar a versão 2 do schema). **Resolvido na F3** (D-19).

**5. Pendências**

- Da F1: confirmar Finnhub e Twelve Data (F6); licenças do CKAN do Tesouro e do portal da CVM (F6); toolchain Android (futuro).
- Backup antes de migração: implementar junto com a primeira migração real (schema 2, provavelmente na F3). **Resolvido na F3.**

**6. Como executar e o que testar manualmente**

```powershell
flutter run -d windows
# ou
build\windows\x64\runner\Release\patrion.exe
```

Conferir:

- O ícone novo aparece na barra de título e na barra de tarefas.
- A navegação lateral alterna entre Início e Configurações; com a janela estreita (< 1100 px) os rótulos ficam abaixo dos ícones.
- Em Configurações, trocar o tema (Seguir o Windows / Claro / Escuro), fechar e reabrir o app: o tema escolhido continua.
- Em Configurações, as pastas mostradas existem (`%APPDATA%\Patrion`, `%LOCALAPPDATA%\Patrion\cache`) e há um `patrion.log` em `logs\`.
- Rodar com `patrion.exe --data-dir D:\PatrionB`: o app usa a outra pasta e mostra outro identificador de dispositivo.

### Fase 1 — Ambiente e decisões

**1. O que foi implementado**

- Ambiente verificado: Flutter 3.47.7 / Dart 3.13.5, Visual Studio Build Tools 2022 (C++ e Windows SDK 10.0.26100), Git 2.55, GitHub CLI autenticado, Inno Setup 6 (instalação por usuário em `%LOCALAPPDATA%\Programs\Inno Setup 6\ISCC.exe`, fora do PATH).
- Pesquisa das fontes de dados com testes reais (`docs/FONTES_DE_DADOS.md`).
- Decisões D-01 a D-12 aprovadas pelo usuário, com ajustes em D-03, D-05, D-07 e D-08 (`docs/DECISIONS.md`).
- Modelo de dados aprovado (`docs/BANCO.md`).
- Regra 6 do `CLAUDE.md` atualizada (exceção de `double` só para gráficos em `presentation/`).
- Projeto Flutter só para Windows (org `io.github.luccabueno`), app vazio com nome e subtítulo, título da janela e recursos do executável como "Patrion".
- `.gitignore` com bancos, saves, backups, segredos e cache; repositório Git local na branch `main`.
- README e CHANGELOG.
- Proposta de símbolo vetorial (`assets/branding/patrion-simbolo.svg`).

**2. Arquivos criados ou alterados**

- Docs: `docs/FONTES_DE_DADOS.md`, `docs/BANCO.md` (novos); `docs/DECISIONS.md`, `docs/PROGRESS.md`, `CLAUDE.md` (alterados).
- Projeto: `pubspec.yaml`, `analysis_options.yaml` (lints mais rígidos), `lib/main.dart`, `test/widget_test.dart`, `windows/` (gerado; `main.cpp` e `Runner.rc` ajustados), `.gitignore`, `README.md`, `CHANGELOG.md`.

**3. Testes executados (17/10/2026)**

- `dart format .`: 2 arquivos, 0 alterados.
- `flutter analyze`: "No issues found!".
- `flutter test`: 1 teste, todos passaram.
- `flutter build windows --release`: compilou `build\windows\x64\runner\Release\patrion.exe`.
- Execução do `.exe`: a janela "Patrion" abriu e respondeu; fechou com código 0. A conferência visual da tela não foi feita por mim.

**4. Problemas e limitações**

- Listas de eventos corporativos da B3 e da brapi estão incompletas (ver `FONTES_DE_DADOS.md` §1).
- Limites do Finnhub e cobertura do Twelve Data não confirmados em fonte oficial.
- Endpoints de proventos do site da B3 não são API documentada.
- O ícone do executável ainda é o padrão do Flutter (o `.ico` será gerado a partir do símbolo na F2/F7).

**5. Pendências**

- Confirmar Finnhub e Twelve Data com chaves reais (Fase 6).
- Conferir licenças do CKAN do Tesouro e do portal da CVM (Fase 6).
- Toolchain Android incompleta (`cmdline-tools` e licenças); só importa no futuro.

**6. Como executar e o que testar manualmente**

```powershell
flutter run -d windows
```

ou abra `build\windows\x64\runner\Release\patrion.exe`. Conferir: a janela abre com o título "Patrion", fundo verde-escuro, "PATRION" em dourado e o subtítulo "Investimentos e Patrimônio".

## Pendências e problemas conhecidos

Ver as seções 4 e 5 das Fases 7, 6, 5B, 5, 4, 3, 2 e 1 acima.

## Próximo passo

A 1.9.0 está publicada. Próximo: as melhorias da revisão, N-1/N-2 (IR) ou a F11, quando você pedir.

## Histórico de sessões

| Data | Fase | Resumo |
|---|---|---|
| 2026-10-17 | F1 | Ambiente, fontes de dados, decisões e modelo de dados aprovados; projeto criado e primeiro build Windows |
| 2026-10-17 | F2 | Fundação: camadas, Drift, HLC e repositórios base, navegação, tema, logs, ícone e CI verde |
| 2026-10-17 | F3 | Carteira real: schema 2 com backup automático antes de migrar, cadastros, todos os tipos de operação, preço manual, posições, dashboard inicial e telas de carteira, operações e cadastros |
| 2026-10-17 | F4 | Motor financeiro: ln/exp/pow em Decimal, juros e bases, calendário de dias úteis, CDI, XIRR, TWR, retornos e câmbio; resultado total e TIR por ativo e por moeda na interface; cards do dashboard sem quebra de linha |
| 2026-10-17 | F5 | Backup e save: arquivo .invsave com mesclagem por HLC, conflitos, unificação de cadastros repetidos e prévia; backup manual e automático com metadados e restauração com reabertura do banco; schema 3; S1 a S10 e sincronização real entre duas pastas de dados |
| 2026-10-18 | F5B | Pendências da F5 (aviso de carteira inconsistente na prévia; teste da falha ao reabrir na restauração) e bloqueio do app: SQLCipher, senha, chave de recuperação, Windows Hello, inatividade, backups criptografados e senha do arquivo de save; conversão de um banco existente verificada no app real |
| 2026-10-18 | F6 | Dados de mercado: pendências da F1, schema 4, 14 adaptadores, cache, atualização automática e manual, câmbio e indicadores, patrimônio em reais, tela Fontes de dados, chaves com DPAPI, dados de mercado no save; cotações reais e funcionamento sem internet verificados no app real |
| 2026-10-19 | F7 | Distribuição: instalador Inno Setup (por usuário, atualização por cima, desinstalação sem perder dados, associação do .invsave), runtime do Visual C++ no pacote, ZIP portátil, avisos de licença, instância única por pasta de dados, verificador de atualizações, workflow de release em rascunho e teste de instalação (26/26 neste PC); Carteira cabe em 1280 px; v1.0.0 preparada, sem tag |
| 2026-11-04 | v1.4.0 | M-10 a M-12 marcados como feitos; testes sem depender da data real (simulação em 12 datas); tag v1.4.0 movida para `4c3d106` e Release em rascunho |
| 2026-11-04 | v1.4.1 | M-13: causa do BTC sem cotação corrigida, criptomoedas no cadastro rápido, valor total pago, 8 casas, tipos de custódia e botão de correção; relógio injetado nas telas |
| 2026-11-04 | v1.4.1 | Push do `main`, `dist\` regenerado em cópia limpa, tag `v1.4.1` em `bca83b8` e Release em rascunho |
| 2026-12-05 | Revisão | I-1 ("Hoje" com compras do dia), I-2 (ordem no mesmo dia e day trade), I-4 (eventos em ações pendentes) e I-8 (precisão do desdobramento); 775 testes passando e build compilando; sem push nem tag |
| 2026-12-05 | v1.7.1 | Eventos em ações antes das operações da data ex (D-68); versão 1.7.1, push do `main` e tag `v1.7.1` (Release em rascunho) |
| 2026-12-06 | Revisão | I-3 (apuração por CPF e aba Realizado), I-7 (motor incremental, XIRR, isolates, Operações paginada), I-5 (pasta copiada) e I-6 (classe diferente nos PCs); 804 testes passando e build compilando; sem push nem tag |
| 2026-12-06 | v1.8.0 | C-1 marcado como resolvido; versão 1.8.0, push do `main` e tag `v1.8.0` (Release em rascunho) |
| 2026-12-08 | v1.9.0 | M-14 reativado sem assinatura ("Atualizar agora", D-80), versão nova pelo SemVer (D-81), notas em Markdown formatado; IR partes A e B na mesma versão; push e tag `v1.9.0`; Release publicada pelo usuário e conferida como "Latest" |
| 2026-12-08 | v1.9.1 | Ajustes do IR (mínimo do IRRF pela soma do mês, saldo na declaração, países com acordo, teste da isenção), fontes conferidas na D-82; push e tag `v1.9.1` (Release em rascunho) |
