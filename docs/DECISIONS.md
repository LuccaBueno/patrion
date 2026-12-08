# Decisões técnicas

Registro de decisões. Cada entrada traz a data, a decisão, as alternativas consideradas e o motivo. Nunca apague uma entrada: se uma decisão mudar, crie uma nova entrada e marque a antiga como "substituída".

## Decisões já tomadas pelo usuário

| Tema | Decisão |
|---|---|
| Plataforma v1 | Windows 10 e 11 x64 |
| Stack | Flutter, Drift (SQLite), Riverpod, Dio e tipo decimal |
| Sincronização | Arquivo `.invsave` com mesclagem (SPEC §10), sem servidor |
| Identidade dos registros | UUID v7 + HLC + tombstones |
| Instalador | Inno Setup 6 |
| Tributação na v1 | Só registro; o app não calcula IR nem gera DARF |
| Publicação | `push`, tags e Releases só com autorização |

## A decidir na Fase 1

Todas aprovadas pelo usuário em 17/10/2026, com os ajustes registrados em cada entrada.

| Tema | Situação |
|---|---|
| Versão do Flutter | Aprovada: 3.47.7 (D-01) |
| Pacotes de gráficos, PDF, XLSX, UUID e decimal | Aprovados (D-02 a D-04; XLSX adiado) |
| Pasta de dados e tipo de instalação | Aprovados com ajuste (D-05 e D-06) |
| Repositório público ou privado | Aprovado: público (D-07) |
| Fontes de dados | Aprovadas (D-08), detalhes em `FONTES_DE_DADOS.md` |
| Regra de execução no backtest | Aprovada (D-09) |

## Registro

### 2026-10-17 — D-01: Versão do Flutter (aprovada em 2026-10-17)

- Decisão: Flutter **3.47.7** (stable), Dart **3.13.5**. A mesma versão é fixada no CI (`subosito/flutter-action` com `flutter-version: 3.47.7`).
- Alternativas: acompanhar sempre o stable mais recente (builds não reprodutíveis).
- Motivo: é a versão instalada e o stable atual (lançada em 08/10/2026). Atualizações de versão viram uma entrada nova aqui.

### 2026-10-17 — D-02: Dependências (aprovada em 2026-10-17)

Versões consultadas no pub.dev em 17/10/2026. No `pubspec.yaml` elas entram com `^` (compatíveis na mesma versão maior) e o `pubspec.lock` é versionado, então o build é reprodutível. Todas declaram suporte a Windows e têm licença permissiva.

**Produção**

| Pacote | Versão | Licença | Uso |
|---|---|---|---|
| `drift` | 2.35.2 | MIT | ORM e migrações SQLite |
| `drift_flutter` | 0.3.1 | MIT | Abertura do banco no Flutter (não adotado, ver D-14) |
| `sqlite3` | 3.7.1 | MIT | SQLite nativo, embutido pelos build hooks do Dart |
| `flutter_riverpod` | 3.4.3 | MIT | Estado e injeção de dependências |
| `dio` | 5.11.1 | MIT | HTTP (adaptadores de dados de mercado) |
| `decimal` | 3.2.6 | Apache-2.0 | Valores monetários, quantidades e taxas |
| `uuid` | 4.6.0 | MIT | UUID v7 |
| `fl_chart` | 1.2.0 | MIT | Gráficos |
| `go_router` | 18.1.0 | BSD-3 | Navegação |
| `path_provider` | 2.1.6 | BSD-3 | Pastas do Windows |
| `path` | 1.9.1 | BSD-3 | Caminhos |
| `intl` | 0.20.3 | BSD-3 | Formatação pt-BR de números e datas |
| `logging` | 1.3.0 | BSD-3 | Logs (com gravador rotativo próprio) |
| `archive` | 4.5.2 | MIT | ZIP do `.invsave` e do COTAHIST |
| `crypto` | 3.0.7 | BSD-3 | SHA-256 dos arquivos do save |
| `file_picker` | 13.1.0 | MIT | Escolher destino de save e backup |
| `window_manager` | 0.5.2 | MIT | Tamanho mínimo e título da janela |
| `flutter_secure_storage` | 11.2.0 | BSD-3 | Chaves de API no Gerenciador de Credenciais do Windows |
| `package_info_plus` | 10.2.2 | BSD-3 | Versão do app (manifest do save, sobre) |
| `pub_semver` | 2.2.1 | BSD-3 | Comparação de versões (verificador de atualizações, F7) |
| `url_launcher` | 6.3.3 | BSD-3 | Abrir a página da Release no navegador (verificador de atualizações, F7; registrado na D-40) |
| `clock` | 1.1.3 | Apache-2.0 | Relógio injetável (testes de HLC e datas) |

Entram só quando a fase correspondente começar (registradas agora para aprovação):

| Pacote | Versão | Licença | Fase | Uso |
|---|---|---|---|---|
| `pdf` | 3.13.1 | Apache-2.0 | F13 | Relatórios PDF |
| `printing` | 5.15.1 | Apache-2.0 | F13 | Impressão e visualização do PDF |
| `csv` | 8.0.0 | MIT | F11 | Importação e exportação CSV |
| XLSX | — | — | F13 | Ver D-04 |

**Desenvolvimento**

| Pacote | Versão | Licença | Uso |
|---|---|---|---|
| `drift_dev` | 2.35.1 | MIT | Geração de código e verificação de migrações |
| `build_runner` | 2.17.1 | BSD-3 | Geração de código |
| `flutter_lints` | 6.0.0 | BSD-3 | Regras de análise (mais regras próprias em `analysis_options.yaml`) |
| `mocktail` | 1.0.5 | MIT | Dublês nos testes |

- Alternativas descartadas:
  - `sqlite3_flutter_libs`: marcado como fim de vida (`0.6.0+eol`); o `sqlite3` 3.x já embute a biblioteca nativa.
  - Gerador do Riverpod (`riverpod_generator`) e `freezed`: menos código manual, mas mais geração de código e builds mais lentos. Começamos sem eles; dá para adotar depois sem mudar a arquitetura.
  - Syncfusion (gráficos e XLSX): licença comercial (licença comunitária exige cadastro e tem condições de receita). Evitado.
  - `logger`: menos controle sobre o formato e a rotação; `logging` é do time do Dart.
  - `http_mock_adapter` e `dio_smart_retry`: sem manutenção desde 2023/2024. Retentativa e dublês do Dio serão implementados no próprio projeto.
- Motivo: manutenção ativa, licenças MIT/BSD/Apache, suporte a Windows e caminho aberto para Android e iOS (`window_manager` é só desktop e fica isolado em `infrastructure/`; o suporte móvel dos demais será conferido antes da versão móvel).

### 2026-10-17 — D-03: Dinheiro, quantidades e arredondamento (aprovada em 2026-10-17)

- Decisão:
  - Valores monetários, quantidades, preços, câmbio e taxas usam `Decimal`. `double` nunca é usado para esses valores.
  - No banco, decimais ficam em `TEXT` com a representação canônica (por exemplo, `"3005.00"` vira `"3005"`), por meio de um conversor do Drift. Nada de `REAL`.
  - Divisões internas: resultado com **20 casas decimais**, arredondamento **meio para o par** (half-even), para não acumular viés.
  - Exibição: **2 casas** para R$ e moedas, **meio para cima** (arredondamento comercial), que é o que o usuário confere à mão. Percentuais com 2 casas na tela e precisão total nos cálculos.
  - Potências com expoente fracionário, como (1,1065)^(21/252), e logaritmos usam funções próprias em `domain/` (série de Taylor para `exp` e `ln` com 30 casas), testadas contra os casos de `CASOS_DE_TESTE.md`.
  - **Exceção única (ajuste do usuário em 17/10/2026):** a conversão de `Decimal` para `double` é permitida **somente na camada de apresentação** (`presentation/`), para desenhar gráficos. Nunca em cálculos, em `domain/`, `application/`, `data/` ou `infrastructure/`, nem em persistência. Registrado também na regra 6 do `CLAUDE.md`.
- Alternativas: inteiros em centavos (não servem para quantidades fracionárias de cripto nem para PU de títulos); `double` (proibido pelo CLAUDE.md).
- Motivo: precisão, reprodutibilidade e regra inviolável 6. A documentação final fica em `FORMULAS.md` (F4).

### 2026-10-17 — D-04: XLSX (adiada, aprovada em 2026-10-17)

- Decisão: escolher na F13. Candidato hoje: `excel` 4.0.6 (MIT), mas a última versão é de 08/2024.
- Alternativas: Syncfusion XLSIO (licença comercial); gerar o XLSX à mão com `archive` (o formato é XML compactado).
- Motivo: não há necessidade antes da v2; reavaliar a manutenção na época.

### 2026-10-17 — D-05: Pasta de dados (aprovada em 2026-10-17)

- Decisão (com o ajuste do usuário em 17/10/2026): dados em `%APPDATA%\Patrion\` (pasta "Roaming") e cache em `%LOCALAPPDATA%\Patrion\cache\`:

  ```
  %APPDATA%\Patrion\
    patrion.db         banco SQLite
    backups\           backups automáticos e manuais
    logs\              logs rotativos
  %LOCALAPPDATA%\Patrion\
    cache\             arquivos baixados e descartáveis (COTAHIST, CSVs de provedores)
  ```

- O cache pode ser apagado a qualquer momento sem perda de dados: o que importa já foi gravado no banco.
- **Complemento (pedido do usuário em 17/10/2026):** os arquivos brutos do COTAHIST são **temporários**. Depois que os tickers de interesse forem extraídos e gravados no banco (`mkt_prices`), o arquivo baixado (ZIP e TXT) é **apagado do cache**. Se o mesmo ano for necessário de novo (outro ticker, por exemplo), ele é baixado outra vez. Implementação na F6.
- O COTAHIST é baixado **sob demanda**, só os anos necessários (para os ativos e o período pedidos), a partir de um **ano inicial configurável** nas configurações do dispositivo. Depois de processado, o app guarda só os tickers de interesse no banco.
- O caminho dos dados pode ser trocado pelo argumento `--data-dir <pasta>` (e o do cache por `--cache-dir <pasta>`). Isso é necessário para testar a sincronização entre duas pastas de dados no mesmo PC (critério da F5) e para a versão portátil, se o usuário quiser.
- A versão portátil (ZIP) usa a mesma pasta por padrão, documentada em `DISTRIBUICAO.md`.
- Alternativas: `%LOCALAPPDATA%` (equivalente num PC pessoal; Roaming é o sugerido pela SPEC e o padrão do `path_provider`); pasta do executável (perde dados ao atualizar e viola a regra 5).
- Motivo: fica fora da instalação e sobrevive a atualização, reinstalação e desinstalação.

### 2026-10-17 — D-06: Tipo de instalação (aprovada em 2026-10-17)

- Decisão: instalação **por usuário**, em `%LOCALAPPDATA%\Programs\Patrion`, sem pedir privilégio de administrador (`PrivilegesRequired=lowest`). O Inno Setup permite, se o usuário quiser, escolher "para todos os usuários" no diálogo (`PrivilegesRequiredOverridesAllowed=dialog`).
- Alternativas: Program Files (pede UAC a cada atualização).
- Motivo: app pessoal de um usuário; atualizar sem UAC é mais simples, e a associação do `.invsave` pode ser feita em `HKCU`.

### 2026-10-17 — D-07: Repositório público (aprovada em 2026-10-17)

- Decisão: repositório **público** no GitHub. O verificador de atualizações (F7) consulta `api.github.com/repos/<dono>/patrion/releases/latest` sem token. O repositório é configurado num único lugar do código.
- Alternativas: código privado com um repositório público só de Releases; repositório privado sem verificador automático.
- Motivo: escolha do usuário. Evita token embutido no app (regra 7). Consequência: nada sensível pode ir para o repositório (já garantido pelo `.gitignore` e pela regra 7).

### 2026-10-17 — D-08: Fontes de dados (aprovada em 2026-10-17)

Detalhes, testes e riscos em `FONTES_DE_DADOS.md`.

- Indicadores (CDI, Selic, IPCA, IGP-M): **BCB SGS**; IPCA alternativo pelo **IBGE SIDRA**.
- Câmbio: **PTAX (BCB Olinda)**; **Frankfurter (BCE)** para moedas não cobertas.
- Histórico BR: **B3 COTAHIST** (preço bruto oficial) + **proventos e eventos do site da B3**; ajuste e retorno total **calculados pelo app**, com detecção de eventos faltantes e confirmação manual.
- Cotação BR atual: **brapi Free** (com chave do usuário; até 30 min de atraso).
- Tesouro Direto: **Tesouro Transparente** (CSV).
- Fundos e FIIs (informes): **CVM Dados Abertos**.
- Cripto: **CoinGecko Demo** (cotação, com atribuição) + **Binance** (histórico).
- Internacional e benchmarks S&P 500/Nasdaq: **Finnhub** (cotação, a confirmar) e **Yahoo** como adaptador **opcional, desligado por padrão** (não oficial; aprovado pelo usuário), com aviso na tela "Fontes de dados".
- IMA/IDkA: **indisponível** (só pagos).
- Descartados: Alpha Vantage (25 req/dia), Stooq (bloqueio por verificação JavaScript), raspagem de sites (Status Invest, Fundamentus).
- Motivo: fontes oficiais e gratuitas sempre que possível; nenhuma opção gratuita entrega histórico BR ajustado e completo, e mesmo a paga (brapi Pro) tem lacuna de eventos.

### 2026-10-17 — D-09: Regra de execução no backtest (aprovada em 2026-10-17)

- Decisão:
  - Decisões na data *t* usam só dados com data de referência ≤ *t*.
  - A execução acontece no **preço de fechamento do pregão *t*** (o mesmo usado para decidir), coerente com `CASOS_DE_TESTE.md` §8.
  - Se *t* não for pregão para o ativo, executa no **próximo pregão** com dado disponível.
  - Proventos em dinheiro entram na data de pagamento (reinvestidos no fechamento desse dia, se a opção estiver ligada). Eventos em ações entram na data "ex".
  - A regra é registrada em cada execução e documentada em `HIPOTETICAS.md`.
- Alternativas: executar no fechamento de *t+1* (mais conservador; pode virar opção futura).
- Motivo: simples, reprodutível e verificável pelos casos de teste.

### 2026-10-17 — D-10: Formato de datas, HLC e identidade (aprovada em 2026-10-17)

- Decisão:
  - Instantes (`created_at`, `updated_at`, `deleted_at`, coletas) em UTC, gravados como `TEXT` ISO-8601 com milissegundos (`2026-10-17T17:30:00.000Z`).
  - Datas de calendário (pregão, operação, vencimento) como `TEXT` `AAAA-MM-DD`, sem fuso.
  - HLC como `TEXT` ordenável lexicograficamente: `<ms UTC com 15 dígitos>-<contador com 5 dígitos>-<device_id>`. A comparação de texto já resolve o empate pelo `device_id`.
  - `id`: UUID v7 em texto minúsculo com hífens.
  - `device_id`: UUID v7 gerado na primeira execução e guardado só no banco local (não vai no save como configuração; aparece só como autor dos registros).
- Alternativas: instantes em inteiros (menos legíveis no JSONL do save).
- Motivo: legibilidade no save, ordenação natural e mesclagem determinística.

### 2026-10-17 — D-11: Chaves de API (aprovada em 2026-10-17; local substituído pela D-34)

- Decisão: chaves ficam no **Gerenciador de Credenciais do Windows** via `flutter_secure_storage`, nunca no banco nem no código. Por isso, elas não vão no save. A opção futura de exportá-las (SPEC §10.1) será explícita, desmarcada por padrão e com aviso.
- Alternativas: tabela de configurações do dispositivo em texto puro.
- Motivo: regra 7 e proteção extra se o banco for copiado.

### 2026-10-17 — D-12: Símbolo do app (aprovada em 2026-10-17)

- Decisão: versão vetorial simplificada em `assets/branding/patrion-simbolo.svg`: três cristais em verde chapado (#1F6B4F e #2A8A64) com facetas douradas (#C9A86A) sobre fundo #0E1A16 com cantos arredondados. Conferida em 256, 48, 32 e 16 px. Ela gera o `.ico` (16 a 256 px) na F2/F7.
- Alternativas: o usuário fornece um símbolo próprio.
- Motivo: SPEC §16 pede uma versão legível em 16 px.

### 2026-10-17 — D-13: Paleta, temas e navegação (Fase 2) — paleta e temas substituídos por D-18; navegação continua valendo

- Decisão:
  - Paleta da marca (SPEC §16) sem ajustes: fundo `#0E1A16`, esmeralda `#1F6B4F` (e `#2A8A64` nas faces claras do símbolo), dourado `#C9A86A`, marfim `#F2E9D8`.
  - Tema escuro: fundo `#0E1A16`, texto marfim, primária `#7FD3AE` (esmeralda clara, para ter contraste sobre o fundo escuro) e superfícies em tons de verde-escuro. Tema claro: gerado a partir da esmeralda (`ColorScheme.fromSeed`), com primária `#1F6B4F`.
  - O dourado é só de marca (nome, símbolo). No tema claro ele vira `#8A6D2F`, porque o `#C9A86A` não tem contraste suficiente sobre fundo claro.
  - Cores de dado, próprias de cada tema (`SemanticColors`): ganho `#1B7F4B` / `#6FD39B`, perda `#B3261E` / `#FF8A80`, hipotético `#6A4FB3` / `#B9A6F2` (identidade das telas de simulação). A cor nunca é o único indicador: ganho e perda também levam sinal e ícone, e telas hipotéticas levam o rótulo.
  - Tema "Seguir o Windows" por padrão, com opção Claro/Escuro. É configuração do dispositivo (`dev_settings`), não vai no save.
  - Navegação lateral (`NavigationRail`) com `go_router` (`ShellRoute`). Rótulos ao lado dos ícones a partir de 1100 px de largura. Janela com tamanho mínimo de 960 × 640.
- Alternativas: `NavigationDrawer` fixo (ocupa mais espaço em telas menores).
- Motivo: SPEC §16 (desktop, navegação lateral, tema claro e escuro, cor não é o único indicador).

### 2026-10-17 — D-14: Abertura do banco sem `drift_flutter`

- Decisão: o banco é aberto com `NativeDatabase.createInBackground` (de `package:drift/native.dart`) no caminho calculado pelo próprio app (D-05). O `drift_flutter` (D-02) não é usado.
- Alternativas: `drift_flutter`, que abre o banco em uma pasta do `path_provider`.
- Motivo: o `drift_flutter` 0.3.1 ainda puxa `sqlite3_flutter_libs` e `sqlcipher_flutter_libs`, ambos marcados como fim de vida (`+eol`), que a D-02 já tinha descartado. Como o caminho do banco vem de D-05 (inclusive `--data-dir`), o `drift_flutter` não traria vantagem. O SQLite nativo continua vindo do `sqlite3` 3.x (build hooks).
- Observação: o `drift_dev` 2.35.1 limita o `build_runner` a 2.16.2 (D-02 citava 2.17.1). A versão sobe quando o `drift_dev` permitir.

### 2026-10-17 — D-15: Código gerado versionado

- Decisão: os arquivos gerados (`*.g.dart`), os snapshots do schema (`drift_schemas/`) e os auxiliares gerados dos testes de migração (`test/data/db/migrations/*/generated/`) **vão para o repositório**. O CI roda `dart run build_runner build` e falha se o resultado for diferente do versionado.
- Alternativas: gerar só no CI e no PC, sem versionar.
- Motivo: o projeto compila logo depois do `git clone`, as diferenças de schema aparecem na revisão do commit, e o snapshot é obrigatório para testar migrações (`BANCO.md` §9).

### 2026-10-17 — D-16: Logs

- Decisão:
  - Pacote `logging`, com gravador rotativo próprio em `%APPDATA%\Patrion\logs\` (ou `<--data-dir>\logs\`).
  - Arquivo atual `patrion.log`; ao passar de 1 MB, ele vira `patrion.1.log` e assim por diante, mantendo 5 arquivos antigos (no máximo ~6 MB).
  - Formato: `<instante UTC> <NÍVEL> [origem] mensagem | erro de <tipo>: ...`, com a pilha quando houver. Nível padrão: INFO.
  - Tipos de erro (SPEC §18): rede, dados, cálculo e interno (`core/errors/app_error.dart`).
  - Os logs são técnicos: nenhum valor patrimonial, quantidade, preço da carteira ou chave de API vai para o log (regra 7). Isso é responsabilidade de quem registra; a revisão de código confere.
- Alternativas: pacote `logger` (já descartado em D-02); gravar no banco (cresce sem controle e viraria dado do usuário).
- Motivo: SPEC §18 e regra 7.

### 2026-10-17 — D-17: Geração do ícone

- Decisão: o `.ico` (16, 20, 24, 32, 40, 48, 64, 128 e 256 px) e o PNG do símbolo usado no app (`assets/branding/patrion-simbolo-256.png`) são gerados por um script Dart próprio, `tool/gen_app_icon.dart`, a partir de `assets/branding/patrion-simbolo.svg`. O script rasteriza com superamostragem (16 × 16 amostras por pixel até 64 px; 8 × 8 acima) e grava DIB de 32 bits até 128 px e PNG em 256 px, como o Windows espera.
- O script só aceita os elementos usados no símbolo (`rect` com cantos arredondados e `polygon`, cores chapadas) e para com erro se o SVG mudar para algo que ele não desenha.
- Alternativas: Inkscape ou ImageMagick (não instalados e sem fixação de versão no CI); pacote `flutter_launcher_icons` (não gera `.ico` a partir de SVG).
- Motivo: reprodutível, sem ferramenta externa, e o resultado foi conferido carregando o `.ico` pelo próprio Windows (System.Drawing) em 16, 24, 32 e 48 px.

### 2026-10-17 — D-18: Temas neutros, verde só em destaques (substitui a paleta e os temas da D-13)

- Contexto: o usuário reprovou o tema escuro da D-13, todo esverdeado (fundo e superfícies verdes, geradas por `ColorScheme.fromSeed`).
- Decisão (regras também na SPEC §16):
  - **Fundo e superfícies neutros**, sem tom verde. O esquema de cores é montado à mão (sem `fromSeed`) e sem tinta de elevação (`surfaceTint` transparente), que também tingiria as superfícies.

    | Papel | Escuro | Claro |
    |---|---|---|
    | Fundo da janela | `#0F1113` | `#F4F5F6` |
    | Superfície (cartões, menu lateral) | `#16191C` | `#FFFFFF` |
    | Superfície elevada (campos, menus, diálogos) | `#1D2125` | `#ECEEF0` |
    | Bordas e divisórias | `#2A2F34` | `#D9DDE1` |
    | Texto | `#ECEDEE` | `#16191C` |
    | Texto secundário | `#9BA1A6` | `#565C61` |

  - **Verde-esmeralda só em destaques** (item selecionado do menu, botão principal, foco, toggles, links): primária `#3DAA80` com texto `#0F1113` no escuro (o `#1F6B4F` não tem contraste sobre o fundo quase preto) e `#1F6B4F` com texto branco no claro. Indicador de seleção: `#1F6B4F` no escuro e `#D4EBE1` no claro. A cor terciária é neutra, para o dourado não aparecer em componentes automáticos.
  - **Dourado com muita moderação:** símbolo, nome PATRION e no máximo um destaque por tela; nunca em texto comum. `#C9A86A` no escuro e `#7E6329` no claro (o `#8A6D2F` da D-13 ficava com contraste 4,46 sobre o fundo claro).
  - **Ganho e perda com cores próprias**, diferentes do verde da marca: ganho `#4ADE6F` / `#167A33` (verde mais amarelado e saturado que o esmeralda), perda `#FF7B72` / `#B3261E`. Hipotético continua `#B9A6F2` / `#6A4FB3`. A cor nunca é o único indicador (sinal, ícone, rótulo).
  - Ícones e textos informativos comuns usam o cinza secundário, não o verde.
- Verificação automática (`test/presentation/theme/app_theme_test.dart`): fundos, superfícies, bordas e textos sem matiz verde; contraste WCAG AA (texto ≥ 7:1, texto secundário, cores de dado e dourado ≥ 4,5:1, texto sobre primária ≥ 4,5:1); dourado fora das cores automáticas; ganho distinguível da primária.
- Alternativas: manter o `fromSeed` e só sobrescrever o fundo (os demais tons gerados continuariam esverdeados).
- Motivo: pedido do usuário; interface mais sóbria, em que o verde e o dourado chamam atenção justamente por aparecerem pouco.

### 2026-10-17 — D-19: Backup automático antes de migrar o schema (Fase 3)

- Decisão:
  - Antes de abrir o banco, o app lê o `PRAGMA user_version` do arquivo (`PreMigrationBackup`, `lib/infrastructure/backup/`). Se for menor que `AppDatabase.latestSchemaVersion`, grava uma cópia com `VACUUM INTO` em `<pasta de dados>\backups\` e confere a cópia (`PRAGMA integrity_check` = `ok` e `user_version` igual ao original).
  - Nome do arquivo: `patrion_<AAAA-MM-DD_hh-mm-ss-mmmZ>_pre-migracao_v<de>-v<para>_app-<versão>.db` (data UTC primeiro, para a ordem do nome ser a cronológica; sem `:`, proibido no Windows).
  - Se o backup falhar, o banco **não é aberto** e a migração não acontece: o app mostra a tela de erro de inicialização.
  - Banco de uma versão mais nova do app (`user_version` maior que o conhecido) é recusado com mensagem, sem tocar no arquivo.
  - Retenção: os 10 backups de migração mais recentes. Backups de outros tipos (manuais, F5) não entram nessa conta.
  - O registro em `dev_backups` (com SHA-256) e a restauração entram na F5, com o resto da SPEC §11.
- Alternativas: fazer o backup dentro do `onUpgrade` do Drift (o banco já estaria aberto e no meio da migração); copiar o arquivo com `File.copy` (pode copiar um estado inconsistente se houver diário pendente).
- Motivo: SPEC §11 e `BANCO.md` §9. A primeira migração real (schema 1 → 2) acontece nesta fase.

### 2026-10-17 — D-20: Posições recalculadas em memória (Fase 3)

- Decisão: posições, caixa e totais são calculados em memória a partir de todas as operações (função pura `PortfolioCalculator`) a cada alteração nas tabelas da carteira. As tabelas derivadas `drv_*` de `BANCO.md` §7 ainda não existem.
- Alternativas: gravar `drv_positions` e recalcular a partir da operação alterada.
- Motivo: com o volume de um usuário (centenas a poucos milhares de operações), o recálculo completo leva milissegundos, é mais simples e não tem como ficar dessincronizado. As tabelas `drv_` entram quando a evolução diária (F4/F6) exigir; a regra "dados derivados não são sincronizáveis" continua valendo.

### 2026-10-17 — D-21: Regras das operações (Fase 3) — o caixa passou a ser opcional na D-44

- Decisão (fórmulas em `FORMULAS.md` §1):
  - Cada conta tem caixa por moeda, calculado de todas as operações: compras debitam, vendas e proventos creditam. Caixa negativo gera um aviso no dashboard ("registre os depósitos"), sem esconder nem ajustar nada.
  - Transferência = duas operações (`transfer_out` e `transfer_in`) com o mesmo `transfer_group_id`, criadas, editadas e excluídas juntas. Transferência de ativo leva quantidade e custo proporcional, sem lucro realizado.
  - Resgate sem quantidade (produtos acompanhados por saldo) baixa o custo na proporção valor resgatado ÷ último saldo informado até a data; sem saldo informado, baixa pelo próprio valor.
  - Bonificação: o valor bruto, se informado, é o custo atribuído e entra no custo.
  - Ajuste manual exige justificativa e é o único tipo que aceita quantidade e valor negativos. Com ativo, muda quantidade e custo; sem ativo, muda o caixa.
  - Antes de gravar, editar ou excluir, o serviço recalcula a carteira e recusa o que criaria inconsistência nova (por exemplo, editar uma compra antiga de modo que uma venda posterior fique maior que a posição).
  - Duplicata: operação viva com a mesma conta, ativo, tipo, data, quantidade, preço e valor. O app avisa e só grava com confirmação.
  - A moeda da operação precisa ser a do ativo. O câmbio da operação é opcional e só registrado.
- Motivo: SPEC §7 e §9. Regras simples, explicáveis e cobertas por testes, que o motor da F4 reaproveita.

### 2026-10-17 — D-22: Preço manual e totais por moeda (Fase 3)

- Decisão:
  - Preço unitário informado (`manual_valuations.kind = unit_price`) vale para o ativo em todas as contas; saldo informado (`balance`) vale para uma conta. Informar de novo na mesma data substitui o valor (mesmo registro, novo HLC).
  - A fonte é "informado por você", com a data de referência visível. Sem preço nem saldo, o valor de mercado aparece como "indisponível" e o patrimônio é marcado como parcial (regra 1).
  - Sem câmbio (F6), o dashboard mostra os totais de cada moeda separadamente, sem converter.
- Alternativas: estimar o valor pelo custo quando não houver preço (viola a regra 1); converter com o câmbio da última operação (seria um câmbio antigo apresentado como atual).
- Motivo: regras invioláveis 1 e 2; a SPEC pede BRL como padrão "com opção de ver a moeda original", o que fica completo na F6.

### 2026-10-17 — D-23: Entrada de números e datas na interface (Fase 3)

- Decisão: campos numéricos aceitam `1.234,56`, `1234,56`, `0.5` e `1234`. Com vírgula, ela é a decimal e os pontos são de milhar; sem vírgula, um único ponto é decimal e mais de um são de milhar. Datas em `dd/mm/aaaa` (ou `AAAA-MM-DD`) e por calendário. A leitura e a formatação são feitas direto sobre o `Decimal` (`lib/presentation/format/formatters.dart`), sem passar por ponto flutuante.
- Motivo: uso em pt-BR, com tolerância a quem digita com ponto decimal; regra 6.

### 2026-10-17 — D-24: Bloqueio do app com SQLCipher — impacto e preparação (registrado, implementação na F5B)

- Contexto: pedido do usuário para registrar na SPEC (§3, "Bloqueio do app"; fase F5B na v1.x) banco criptografado com SQLCipher, senha na abertura, Windows Hello opcional, bloqueio por inatividade e chave de recuperação. **Nada foi implementado.** Esta entrada avalia o impacto na arquitetura atual e lista o que as fases anteriores precisam deixar preparado.

**Viabilidade com a stack atual (sem trocar a stack)**

- O pacote `sqlite3` 3.x, já usado pelo Drift (D-14), distribui builds do SQLCipher Community Edition para Windows x64 (e Android, iOS, Linux e macOS). A troca é por configuração do build hook no `pubspec.yaml` (`hooks: user_defines: sqlite3: source: sqlcipher`), sem pacote novo e sem o `sqlcipher_flutter_libs` (fim de vida, D-02).
- Licenças: SQLCipher CE é BSD-3; no Windows o build liga o OpenSSL (Apache-2.0). A distribuição (F7) precisa incluir os avisos de licença. Alternativa registrada: SQLite3MultipleCiphers (`source: sqlite3mc`, MIT), que tem modo compatível com o formato do SQLCipher. A escolha final entre os dois fica para o início da F5B.
- O build do SQLCipher pode trazer um SQLite um pouco mais antigo que o padrão (aviso do próprio pacote). Conferir na F5B se `VACUUM INTO` e os recursos usados pelo Drift estão disponíveis.
- Windows Hello: o plugin `local_auth` (com `local_auth_windows`) usa o `UserConsentVerifier`, que só confirma a presença do usuário e não protege uma chave. Opção mais forte a avaliar: guardar a chave do banco protegida pelo Windows (Credential Manager/DPAPI, já usado em D-11) e liberá-la só depois da confirmação do Hello. Isso protege contra quem copia a pasta de dados, mas não contra quem já está logado na mesma conta do Windows. A limitação deve aparecer nas Configurações.

**Desenho proposto das chaves**

- Uma chave aleatória do banco (256 bits) é passada ao SQLCipher como chave bruta (`PRAGMA key = "x'...'"`), sem a KDF interna.
- Essa chave é guardada "embrulhada" (criptografada com AES-GCM) duas vezes: com uma chave derivada da senha (Argon2id ou PBKDF2-SHA256 com muitas iterações; escolher e registrar na F5B) e com uma chave derivada da chave de recuperação. Opcionalmente, uma terceira cópia fica protegida pelo Windows para o Hello.
- As chaves embrulhadas, os sais e os parâmetros da KDF ficam num arquivo pequeno ao lado do banco (por exemplo, `patrion.keys.json`), fora do banco. Trocar a senha só reembrulha a chave: o banco não é recriptografado.
- Novo pacote provável: um de criptografia (AES-GCM e KDF), avaliado e registrado aqui antes de usar, como pede o CLAUDE.md.

**Impacto na arquitetura atual**

| Ponto | Hoje | Com o bloqueio |
|---|---|---|
| Inicialização (`main.dart`) | Abre o banco antes do `runApp` e entrega o `AppDatabase` como provedor fixo | O app sobe primeiro numa tela de desbloqueio; o banco, o `SyncContext` e os provedores que dependem dele só existem depois da chave. Pede um estado "bloqueado/desbloqueado" na raiz e provedores do banco que possam ser descartados e recriados. |
| Backup antes de migrar (`PreMigrationBackup`, D-19) | Abre o arquivo com `sqlite3` sem chave | Precisa receber a chave (ou uma função que abre a conexão) antes de ler o `user_version`. Por isso ele roda depois do desbloqueio. `VACUUM INTO` num banco SQLCipher gera cópia criptografada com a mesma chave; conferir na F5B. |
| Backups e restauração (F5) | Ainda não implementados | Backups criptografados só servem com a chave: os metadados do backup precisam dizer se ele é criptografado e qual arquivo de chaves usar. Na restauração, o app valida a chave antes de substituir o banco. |
| Arquivo de save (F5) | Formato ainda não implementado | O save leva a carteira inteira em JSONL dentro de um ZIP: com o banco protegido, um save aberto seria a maior brecha. O manifesto precisa prever, desde a F5, um campo de criptografia (`encryption: none` na v1.0), para a F5B adicionar a senha do arquivo sem quebrar o formato. |
| Bloqueio por inatividade | — | Fechar o banco com streams do Drift ativos: desmontar as telas, cancelar as assinaturas (`PortfolioQuery.watch` já cancela sem esperar), fechar o `AppDatabase` e descartar os provedores. |
| Testes | Banco em memória sem chave | Os testes atuais continuam sem criptografia. Os testes de criptografia usam arquivo temporário com o build SQLCipher. |
| Conversão do banco existente | — | Uma vez: backup, `sqlcipher_export` do banco aberto para um novo criptografado, verificação e troca dos arquivos. A desativação faz o caminho inverso. |
| Sincronização (HLC, UUID) | Independente do armazenamento | Sem impacto. Cada PC tem a própria chave; os dados viajam pelo save. |
| Móvel (futuro) | — | SQLCipher existe para Android e iOS no mesmo pacote; Windows Hello vira biometria do sistema. Sem obstáculo. |
| Logs (D-16) | Sem valores patrimoniais | Continuam assim; a senha, as chaves e a chave de recuperação nunca vão para o log. |

**Preparação exigida até a F5B (vale para as próximas fases)**

1. Toda abertura do banco passa por um único ponto: `AppDatabase.open` e o `PreMigrationBackup`. Nenhum código novo abre `patrion.db` por conta própria (relatórios, F6 e F5 incluídos).
2. A F5 desenha backup, restauração e `dev_backups` sabendo que o arquivo pode ser criptografado: metadados com o campo de criptografia e validação da chave na restauração.
3. A F5 reserva no `manifest.json` do save um campo de criptografia (`none` na v1.0).
4. Nenhum dado da carteira é gravado fora do banco sem pedido explícito do usuário: o cache (F6) guarda só dados de mercado; arquivos temporários de importação e exportação são apagados ao terminar.
5. Código que roda em segundo plano (atualização de cotações na F6, alertas na F13) depende do provedor do banco e para quando ele deixa de existir, em vez de guardar uma referência ao `AppDatabase` aberto na inicialização.
6. O `main.dart` continua só compondo: a ordem "pastas → logs → backup antes de migrar → banco → identidade" deve poder ganhar o passo "desbloqueio" antes do backup sem mexer nas telas.

- Alternativas consideradas: criptografar só o arquivo de save e os backups, com o banco aberto (protege menos: uma cópia da pasta de dados expõe tudo); usar o BitLocker do Windows (protege o disco, não a pasta copiada nem o PC logado; continua recomendado como complemento).
- Motivo: registrar o impacto agora evita que as fases 4 a 7 criem obstáculos para a F5B (CLAUDE.md, "não crie obstáculos").

### 2026-10-17 — D-25: Versões das actions do CI

- Decisão: `actions/checkout@v7` (v7.0.1, de 20/07/2026, roda em Node.js 24), no lugar da v4, que usava o Node.js 20 descontinuado e gerava aviso no CI. `subosito/flutter-action@v2` continua (v2.23.0 é composta e usa `actions/cache@v5`, que já roda em Node.js 24).
- Motivo: aviso de descontinuação do Node.js 20 nos runners do GitHub.

### 2026-10-17 — D-26: Funções transcendentes em `Decimal` (Fase 4)

- Decisão: `DecimalMath.ln`, `exp` e `pow` (expoente fracionário ou negativo) implementados no próprio app, em ponto fixo sobre `BigInt` com 60 casas internas, e devolvidos com 20 casas, meio para o par (D-03). `exp` reduz o argumento por potências de 2 até |x| ≤ 1/16 e soma a série de Taylor; `ln` traz o argumento para [1, 2) com potências de 2 e usa `2·atanh((m − 1)/(m + 1))`. Expoente inteiro usa multiplicações sucessivas.
- Alternativas: converter para `double` e usar `dart:math` (viola a regra 6 e perde precisão: `double` tem ~16 dígitos); adicionar um pacote de precisão arbitrária (nenhum mantido que trabalhe com o `Decimal` do pacote `decimal`).
- Motivo: XIRR, equivalência de taxas, base 252 e CAGR precisam de potências fracionárias. As funções são testadas contra valores conhecidos (ln 2, ln 10, e, √2) com 20 casas.

### 2026-10-17 — D-27: Motor financeiro — convenções (Fase 4)

- Decisão (fórmulas em `FORMULAS.md` §4 a §10):
  - **XIRR**: dias corridos ÷ 365, como o Excel. Resolvido por Newton protegido por bisseção, num intervalo de −99% a 100.000% a.a. onde o valor presente troca de sinal; precisão de 10⁻¹² na taxa. Sem troca de sinal, o resultado é "indisponível". Com mais de uma troca de sinal nos fluxos (pode haver mais de uma TIR), escolhe a raiz mais perto de 10% a.a. e sinaliza.
  - **MWR na interface**: XIRR dos fluxos do investidor nos ativos (compras, vendas, proventos, custos), com o valor de mercado como fluxo final na data do preço mais recente (ou da última operação, se for depois). O caixa parado nas contas fica fora. Com menos de 365 dias, a tela mostra o retorno do período em vez da taxa anual (anualizar prazos curtos exagera o número).
  - **TWR**: fluxos no fim do dia; o motor está pronto e testado (`CASOS_DE_TESTE.md` §6), mas a tela ainda não mostra, porque precisa do valor da carteira em cada data de fluxo. Com preços informados só de vez em quando, isso seria inventar valores intermediários (regra 1). Entra com o histórico de cotações da F6.
  - **Base 252**: calendário de feriados nacionais da ANBIMA calculado pelo app (fixos, Carnaval, Sexta-feira Santa e Corpus Christi a partir da Páscoa; 20/11 a partir de 2024). Dias úteis contados com o início incluído e o fim excluído. Feriados extraordinários podem ser passados ao calendário.
  - **CDI/Selic**: fator diário `(1 + taxa)^(1/252)` com precisão total; os truncamentos da B3 (8 casas no fator diário, 16 no acumulado) não são aplicados.
  - **30/360**: convenção europeia (30E/360).
  - Retorno real, efeito cambial e benchmarks: funções prontas e testadas; aparecem na tela quando houver IPCA, câmbio e índices (F6/F8).
- Alternativas: Modified Dietz como aproximação do TWR com preços esparsos (continua precisando do valor nas datas dos fluxos); mostrar a TIR anualizada sempre (números absurdos em prazos de dias).
- Motivo: SPEC §9 ("informe a metodologia"; "nunca divida uma taxa anual por 365") e regra 1.

### 2026-10-17 — D-28: Identidade e HLC depois de restaurar um backup (Fase 5)

- Decisão: ao restaurar, o `dev_identity` do banco restaurado é substituído pela identidade deste PC (mesmo `device_id` e nome), e o último HLC fica no **maior** entre o HLC atual deste PC, o do banco restaurado e o maior HLC dos registros restaurados. A lista de backups conhecidos (`dev_backups`) também é preservada.
- Alternativas: manter a identidade do backup (um backup de outro PC faria dois PCs terem o mesmo `device_id`, e os HLCs empatariam no desempate); manter o último HLC do backup (as alterações feitas depois da restauração poderiam ter HLC menor que alterações que este PC já exportou, e perderiam para elas no outro PC).
- Motivo: o HLC de um dispositivo nunca pode voltar (SINCRONIZACAO.md). Depois de restaurar, o usuário pode importar saves dos outros PCs para recuperar o que foi feito lá.

### 2026-10-17 — D-29: Arquivo de save e regras da mesclagem (Fase 5)

- Decisão:
  - **Formato**: ZIP `.invsave` com `manifest.json`, `manifest.sha256` e `data/<tabela>.jsonl` (um objeto JSON por linha, colunas com os nomes do banco, todos os valores em texto ou nulo). SHA-256 de cada tabela no manifesto e do manifesto em arquivo próprio: o pacote `archive` 4.5.2 não confere o CRC32 do ZIP na leitura, então o app não depende dele. `formatVersion` (formato do arquivo) é separado de `schemaVersion` (banco).
  - **Tabelas**: todas as que têm os campos de sincronização, descobertas no banco; chaves estrangeiras lidas do SQLite (`PRAGMA foreign_key_list`). As `dev_` nunca entram.
  - **Conflito** = mesmo registro alterado dos dois lados desde a última troca e versões diferentes. Cada save leva `knownPeers` (o maior HLC que o autor recebeu de cada PC); o destino compara o HLC local com o que o autor já conhecia dele e o HLC recebido com o último importado do autor (`dev_sync_peers`). Assim, a versão que o outro PC escolheu já sabendo da sua não aparece como conflito de novo na volta.
  - **Unificação por chave natural**: fica o registro de **menor `id`**, regra que os dois PCs aplicam igual; o outro vira tombstone e alias. Também unifica características de renda fixa do mesmo ativo e configurações compartilhadas da mesma chave (`asset_aliases.entity` aceita `fixed_income_terms` e `shared_setting`, além de `institution`, `account` e `asset`). Um registro absorvido que chegue vivo de um save antigo é dobrado no canônico e volta a ser tombstone.
  - **Toda alteração feita pela mesclagem é alteração local** (HLC deste PC): remapear referências, unificar, regravar a versão escolhida num conflito. Linhas recebidas sem mudança são gravadas como vieram. Com isso, A→B e B→A deixam os bancos idênticos, inclusive nos HLCs.
  - `operations.origin` é preservado como veio do PC que criou a operação (o valor `save_merge` não é usado nas linhas recebidas: mudar a origem faria os dois PCs terem conteúdos diferentes para o mesmo HLC).
  - **Duplicatas**: mesma data, ativo, tipo, quantidade e preço (SPEC §10.4); para movimentos só de caixa, também conta e valor, para não acusar todos os depósitos do mesmo dia. Só sinalizadas.
  - **Backup antes de importar** é feito ao confirmar a importação (antes de qualquer alteração), não ao abrir a prévia, para não criar backups de importações canceladas.
  - **Tabelas hipotéticas criadas já no schema 3** (`hypo_portfolios`, `hypo_holdings`, `hypo_cashflow_rules`, `hypo_scenarios`, com as colunas de `BANCO.md` §5), sem telas nem serviços, para o formato do save levá-las desde a v1.0 e o teste S10 ser real. `hypo_runs` fica para a F9, junto com a opção de exportar a série (desmarcada por padrão).
  - **Dados de mercado (`market/`)**: o manifesto marca `included: false` até existirem tabelas `mkt_` (F6). Chaves de API não existem ainda (F6) e não vão no save.
- Alternativas: detectar conflito só por "mudou dos dois lados desde o último HLC recebido" (mostraria de novo, na volta, o conflito que o outro PC já resolveu); escolher o canônico pelo registro mais antigo por `created_at` (depende de relógios); manter `origin = save_merge` nas linhas recebidas (quebra a convergência).
- Motivo: SPEC §10 (idempotência, nada se desfaz, convergência, relógios) com regras determinísticas e testáveis.

### 2026-10-17 — D-30: Backups, metadados e restauração (Fase 5)

- Decisão:
  - Nome `patrion_<AAAA-MM-DD_hh-mm-ss-mmmZ>_<motivo>_schema-v<N>_app-<versão>.db`, com os metadados num `<nome>.db.json` ao lado (formato `patrion-backup`, versão 1: data, motivo, schema, versão do app, PC, tamanho, SHA-256 e `encryption`) e em `dev_backups` (coluna `encryption`, padrão `none`). O backup anterior à migração (D-19) mantém o nome dele e passa a gravar o `.json` e a ser registrado em `dev_backups` quando o banco abre.
  - Retenção: 10 mais recentes de cada motivo automático (`pre-migracao`, `pre-importacao`, `pre-restauracao`); manuais nunca são apagados.
  - Toda leitura de um arquivo de banco fechado (versão, integridade, identidade) passa por `DatabaseFileInspector` (D-24, item 1). Backups pelo app usam `VACUUM INTO` na conexão aberta.
  - Restauração: confere o arquivo antes de pedir confirmação; confirmação com caixa "Entendo que os dados atuais serão substituídos"; backup `pre-restauracao`; troca do arquivo com o banco fechado (cópia temporária conferida e depois a troca) e reabertura da **sessão** do banco sem reiniciar o app (`presentation/session/app_session.dart`). Se a abertura falhar, volta o arquivo anterior.
  - A sessão (banco, identidade e `SyncContext`) é um objeto que pode ser fechado e recriado, e a interface é remontada do zero a cada sessão. É a base do bloqueio da F5B (D-24, itens 5 e 6).
- Alternativas: pedir para reiniciar o app depois de restaurar (pior para o usuário e não prepara a F5B); empacotar banco e metadados num ZIP (a restauração manual ficaria mais difícil e exigiria arquivos temporários com a carteira).
- Motivo: SPEC §11 e D-24.

### 2026-10-17 — D-31: Diálogos de arquivo (Fase 5)

- Decisão: `file_picker` 13.1.0 (aprovado em D-02) atrás da interface `FileDialogs` (`presentation/services/file_dialogs.dart`), trocada por caminhos fixos nos testes de widget. O save é gerado em memória e gravado pelo diálogo de salvar (`FilePicker.saveFile` com os bytes); o backup em outra pasta usa o seletor de pasta; importar e restaurar usam o seletor de arquivo com filtro (`*.invsave`, `*.db`).
- Limitação conhecida: no Windows, o `saveFile` do `file_picker` 13.1.0 não repassa o filtro de extensões, então o diálogo de salvar mostra "All Files (*.*)". O nome sugerido já termina em `.invsave`.
- Motivo: usar o pacote já aprovado e manter os testes de interface sem diálogos nativos.

### 2026-10-17 — D-32: Bloqueio do app — bibliotecas e criptografia (F5B)

- Decisão (conclui as escolhas deixadas em aberto na D-24):
  - **SQLCipher Community Edition** pelo próprio `sqlite3` 3.7.1, com `hooks: user_defines: sqlite3: source: sqlcipher` no `pubspec.yaml` (sem pacote novo). Conferido em 17/10/2026: SQLCipher 4.19.0 sobre SQLite 3.53.4; sem a chave, "file is not a database"; `VACUUM INTO` num banco criptografado gera cópia criptografada com a mesma chave; `sqlcipher_export` converte aberto ↔ criptografado nos dois sentidos, mas **não copia o `PRAGMA user_version`** (o app copia). Todos os testes passam a usar esse build; sem chave ele se comporta como o SQLite comum. Licenças: SQLCipher CE (BSD-3) e OpenSSL (Apache-2.0), a incluir nos avisos da distribuição (F7). O SQLite3MultipleCiphers (MIT) fica como alternativa.
  - **`pointycastle` 4.0.0** (MIT, Bouncy Castle, Dart puro, Windows/Android/iOS): Argon2id e AES-256-GCM. Medido: Argon2id com 64 MiB e 3 passadas leva ~1,1 s (teste em JIT); PBKDF2-SHA256 com 600 mil iterações leva ~2,9 s. A derivação roda num isolate, para a tela não travar. Alternativa: `cryptography` 2.9.0 (Apache-2.0), com menos uso e o Argon2 também em Dart puro.
  - **`local_auth` 3.0.2** (BSD-3, time do Flutter; `local_auth_windows` 2.0.2 usa o `UserConsentVerifier` do Windows Hello, e o mesmo pacote atende Android e iOS no futuro). O plugin compila com `/await` (corrotinas experimentais), que o MSVC 14.5x do Visual Studio 18 (runner `windows-latest` do CI) recusa: `windows/CMakeLists.txt` define `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS` só para esse alvo, até o plugin migrar para `<coroutine>`.
  - **`ffi` 2.2.0** (BSD-3, time do Dart) para chamar o DPAPI do Windows (`CryptProtectData`).
  - **`flutter_secure_storage` não é usado** (aprovado na D-02 para chaves de API): no Windows ele grava num arquivo da pasta do app (`%APPDATA%\<empresa>\<app>`), fora da pasta de dados escolhida (não acompanharia `--data-dir`), e o plugin C++ exige as bibliotecas ATL no build. Para as chaves de API (F6) a escolha será revista.
- **Chaves** (desenho da D-24, confirmado):
  - chave do banco aleatória de 256 bits, passada ao SQLCipher como chave bruta (`PRAGMA key = "x'…'"`), sem a KDF interna;
  - guardada "embrulhada" com AES-256-GCM em `patrion.keys.json`, ao lado do banco: uma cópia com a chave derivada da senha e outra com a chave derivada da chave de recuperação, cada uma com sal próprio;
  - KDF: **Argon2id, 64 MiB, 3 passadas, paralelismo 1, sal de 16 bytes, saída de 32 bytes**, com os parâmetros gravados no arquivo (podem subir no futuro sem quebrar arquivos antigos);
  - `keyId`: identificador aleatório da chave do banco, gravado no arquivo de chaves e nos metadados de cada backup criptografado;
  - trocar a senha só reembrulha a chave; o banco não é recriptografado.
- **Chave de recuperação**: 160 bits aleatórios em Base32 de Crockford, 32 caracteres em 8 grupos de 4 (`XXXX-XXXX-…`), mostrada uma única vez. Na leitura, ignora hífens, espaços e maiúsculas/minúsculas, e aceita O/0 e I/L/1 trocados.
- **Windows Hello**: opcional e por PC. A chave do banco é protegida com o DPAPI do usuário do Windows num arquivo ao lado do banco (`patrion.hello.bin`) e só é lida depois que o Windows Hello confirma o usuário. Protege contra quem copia a pasta de dados para outro PC ou outra conta; **não** protege contra quem já está logado na mesma conta do Windows (limitação mostrada nas Configurações).
- **Senha do arquivo de save**: AES-256-GCM sobre o `.invsave` inteiro, com chave Argon2id (mesmos parâmetros) e sal e nonce próprios. O arquivo continua sendo um ZIP com `manifest.json`, que passa a dizer `encryption.scheme = "aes-256-gcm"` e os parâmetros, e `payload.bin` com o save original cifrado. A versão da F5 lê esse manifesto e recusa o arquivo com a mensagem "protegido por senha".
- Motivo: SPEC §3 e §10.6, D-24; bibliotecas mantidas, com licença permissiva e suporte a Windows e às plataformas móveis.

### 2026-10-18 — D-33: Bloqueio do app — sessão, ordem das operações e backups (F5B)

- Decisão:
  - **Sessão com fases** (`SessionManager`, `presentation/session/app_session.dart`): aberta, bloqueada, ocupada (trocando o banco) e falha. Bloqueado, a árvore de widgets só tem a tela de desbloqueio: o `ProviderScope` da sessão é descartado, o banco é fechado e os bytes da chave são zerados (`DatabaseKey.destroy`). Strings do Dart não podem ser zeradas; o texto do `PRAGMA key` some quando o coletor de lixo o recolhe (limitação registrada).
  - **Estado decidido pelo disco ao abrir**: cabeçalho do `patrion.db` (`SQLite format 3` = sem criptografia) e existência do `patrion.keys.json`. Ativar grava primeiro as chaves e depois troca o banco; desativar troca o banco e depois apaga as chaves. Com essa ordem, uma interrupção sempre deixa um estado reconhecível: banco aberto + chaves → as chaves são postas de lado; banco criptografado + chaves → desbloqueio. A conversão guarda o banco original como `patrion.db.anterior` até o novo abrir.
  - **Conversão** com `sqlcipher_export` para um arquivo novo, conferida (integridade, `user_version` copiado à mão, contagem de registros de cada tabela, cabeçalho criptografado ou não conforme pedido).
  - **Backups**: com o bloqueio, o `VACUUM INTO` gera cópia criptografada com a mesma chave (conferido); cada backup criptografado leva ao lado uma cópia do arquivo de chaves (`<backup>.keys.json`) e o `keyId` nos metadados. Restaurar converte o backup para a criptografia atual do banco; um backup de outra chave pede a senha ou a chave de recuperação da época. Ao ativar, os backups sem criptografia **da pasta de backups** são criptografados no lugar (opção marcada por padrão); os de outras pastas, escolhidas pelo usuário, não são tocados e a tela avisa quantos são.
  - **Inatividade**: um `Listener` acima do `MaterialApp` (vê também os diálogos) e um `HardwareKeyboard` handler reiniciam o temporizador; o tempo fica em `dev_settings` (`lock.idle_minutes`, padrão 15, 0 = nunca). Sem o bloqueio ativo, não há temporizador.
  - **Chave de recuperação**: continua valendo depois de usada (a SPEC não pede o contrário); há "Gerar nova chave de recuperação", que pede a senha. Recuperar exige definir uma senha nova na mesma tela.
  - **Senha**: mínimo de 8 caracteres. Sem limite de tentativas: o Argon2id (~1 s por tentativa) é o freio contra adivinhação.
  - **Windows Hello**: só pode ser ativado com o Windows Hello disponível (`UserConsentVerifier`); a cópia da chave (DPAPI) é apagada ao desativar o Hello ou o bloqueio.
- Alternativas: reescrever o banco no lugar com `PRAGMA rekey` (o SQLCipher não criptografa um banco aberto assim, e uma falha no meio deixaria o único arquivo em estado incerto); pedir para reiniciar o app depois de ativar (pior para o usuário); apagar os backups antigos sem criptografia ao ativar (apagaria dados sem pedido).
- Motivo: SPEC §3 e §11, regra 5 (os dados nunca ficam sem uma cópia legível) e D-24.

### 2026-10-18 — D-34: Chaves de API (F6; substitui a D-11 quanto ao local)

- Decisão: as chaves de API ficam num arquivo próprio na pasta de dados, `patrion.apikeys.bin`, protegido pelo **DPAPI** do Windows (conta do usuário, com entropia própria `patrion-apikeys-v1`), lido por `DpapiApiKeyStore` (`infrastructure/security/api_key_store.dart`).
  - **Fora do banco**: não vão no save, nos backups nem na pasta `market/`. A SPEC §10.1 permitia levá-las no save como opção; por pedido do usuário (18/10/2026), elas **nunca** vão no save.
  - **Fora do log**: o cofre só registra "chave gravada" ou "removida", sem o provedor nem a chave; as requisições levam a chave em cabeçalho (`Authorization`, `X-Finnhub-Token`, `x-cg-demo-api-key`), nunca na URL, e as mensagens de erro do acesso HTTP não incluem URL completa nem cabeçalhos.
  - **Digitadas só na tela** "Fontes de dados", num campo oculto; depois de guardada, a tela mostra só "Chave cadastrada neste computador" (trocar ou apagar).
  - **Por PC**: uma cópia da pasta de dados em outro computador ou outra conta do Windows não abre o arquivo; o app avisa e pede para cadastrar de novo.
  - As chaves são lidas a cada requisição: cadastrar ou apagar vale na hora.
- Alternativas: `flutter_secure_storage` (D-11; descartado na F5B, D-32, para não trazer outro plugin nativo, e o DPAPI já é usado pelo Windows Hello); tabela `dev_settings` em texto (iria para os backups); Gerenciador de Credenciais via FFI (mais código para a mesma proteção do DPAPI).
- Motivo: regra 7, SPEC §3 (privacidade) e o pedido do usuário. Limitação: quem está logado na mesma conta do Windows consegue abrir o arquivo (mesma limitação do DPAPI registrada em D-24).

### 2026-10-18 — D-35: Dados de mercado — provedores, ordem, atualização e cache (F6)

- Pendências da F1 resolvidas (sem fonte inviável):
  - **Finnhub**: no swagger oficial, o plano gratuito tem a cotação atual dos EUA (`/quote`); candles históricos e outras bolsas são pagos. Usado só para cotação dos EUA, com chave.
  - **Twelve Data**: plano Basic com 8 créditos por minuto e 800 por dia, EUA, câmbio e cripto; B3 só nos pagos. Usado para histórico diário e cotação dos EUA, com chave, com intervalo mínimo de 7,6 s entre requisições.
  - **Tesouro Transparente** (CKAN) e **CVM Dados Abertos**: licença ODbL.
  - Mudanças encontradas: o SGS recusa requisições sem `User-Agent`; o Frankfurter mudou para `api.frankfurter.dev/v1`.
  - O teste com chaves reais é do usuário (roteiro no relatório da F6): as chaves nunca passam pelo chat.
- Ordem de preferência (`infrastructure/market/market_setup.dart`):
  - Cotação: brapi (B3; sem chave, só os tickers de teste) → CoinGecko (cripto) → Finnhub (EUA) → Twelve Data (EUA) → Yahoo (desligado por padrão).
  - Histórico: B3 COTAHIST em lote (B3) → Binance (cripto em BRL) → Twelve Data → Yahoo.
  - Câmbio: PTAX → Frankfurter. Indicadores: SGS → SIDRA (IPCA). Tesouro: Tesouro Transparente. FIIs: CVM. Proventos e eventos: B3.
  - Provedor desligado ou sem chave é pulado; em falha, vale a próxima fonte. Cota mensal da brapi (15.000) contada em `dev_provider_state`.
- Atualização (SPEC §5): automática com o app aberto, 5 s depois de abrir e depois a cada 30 minutos (15, 30, 60, 240 minutos ou desligada, por PC em `dev_settings`); manual pela carteira inteira ("Atualizar agora"), por ativo ("Atualizar este ativo" e "Baixar histórico") e pelo teste de cada provedor. Uma atualização por vez; pedidos simultâneos da carteira viram um só.
  - A carteira atualiza só ativos com posição aberta e fonte de preço "cotação automática": cotação atual, fechamentos recentes da B3 (arquivos diários do COTAHIST, só a janela que falta, até 15 dias), Tesouro (se o último dia guardado for anterior ao último pregão), informe de FII (se tiver mais de 40 dias), câmbio de USD, EUR e das moedas da carteira e os indicadores, sempre a partir do último dado guardado.
  - **Histórico** a partir de um ano inicial por PC (padrão: 5 anos antes do atual; **10 anos desde a D-48**, com o histórico completo baixado em segundo plano). Só os trechos que faltam (antes do primeiro e depois do último dia guardado). No COTAHIST, só os anos necessários; o ZIP e o TXT são apagados depois da extração, inclusive em falha (D-05).
  - **Sem internet**: as falhas de rede viram "sem conexão" na tela; tudo continua funcionando com o que está guardado, cada dado com a sua data. Nada é preenchido ou estimado.
- Fonte de preço do ativo: "cotação automática" ou "preço ou saldo informado". Ativo novo recebe a sugestão da classe (renda fixa privada, produto bancário e caixa: informado; as demais: automática). Os ativos criados antes da F6 continuam com preço informado; "Fontes de dados" oferece trocá-los de uma vez (com confirmação).
- Avaliação: num ativo com cotação automática, vale o mais recente entre o preço ou saldo informado e o preço de mercado; na mesma data, o informado (`FORMULAS.md` §2.1).
- Alternativas: atualizar todos os ativos cadastrados (gasta cota com ativos sem posição); preencher com o custo quando falta cotação (proibido pela regra 1).
- Motivo: SPEC §4 e §5, regras 1, 2 e 8.

### 2026-10-18 — D-36: Dados de mercado no save (F6)

- Decisão: a pasta `market/` do save (SPEC §10.1) leva todas as tabelas `mkt_` com registros, uma linha JSON por registro, com todos os valores em texto. Opção "Levar os dados de mercado já baixados", marcada por padrão, no diálogo de salvar.
  - **Formato do arquivo 2** só quando o save leva `market/`; sem ela, o save continua no formato 1, que as versões anteriores do app leem. Uma versão anterior recusa o formato 2 com "formato mais novo: atualize o aplicativo".
  - O manifesto traz `market: {"included": true, "counts": {...}}` e o SHA-256 de cada arquivo em `files`; a validação é a mesma das tabelas (checksum, contagem, arquivo não declarado, colunas exatas, campos obrigatórios, valores só texto ou nulo).
  - **Mesclagem** pela chave primária de cada tabela: registro novo entra; um que já existe só é trocado se a coleta recebida (`collected_at`) for mais recente. Nada é apagado. Roda na mesma transação da importação.
  - Dados de mercado de um save de outro schema são ignorados (são baixados de novo); a prévia avisa.
  - No save protegido por senha, a pasta vai dentro do conteúdo cifrado.
- Alternativas: levar só o histórico (o outro PC ficaria sem câmbio e indicadores offline); usar HLC nos dados de mercado (são dados de terceiros, não edições do usuário).
- Motivo: SPEC §10.1 ("para o outro PC funcionar offline") e regra 2 (a origem de cada dado viaja junto).

### 2026-10-18 — D-37: brapi — horário de pregão, intervalo mínimo e cota (F6, pedido do usuário)

- Decisão (pedido do usuário em 18/10/2026):
  - **Horário de pregão:** na atualização automática, a brapi só é chamada em dias úteis da B3, das 10:00 às 18:30 de Brasília (UTC−3, sem horário de verão desde 2019). A meia hora depois do fim do call de fechamento (18:00) pega a última cotação do dia, que chega com até 30 minutos de atraso. Fora da janela, os ativos da B3 ficam com o fechamento oficial do COTAHIST. "Atualizar agora" e "Atualizar este ativo" consultam a qualquer hora (`MarketSchedule`, `domain/market/market_schedule.dart`).
  - **Intervalo mínimo de 30 minutos** por ativo na atualização automática, pela data de coleta da última cotação da brapi guardada; vale mesmo com o intervalo automático configurado em 15 minutos.
  - **Cota mensal** (15.000 requisições no plano gratuito, no catálogo do provedor): contada por PC em `dev_provider_state`. A tela "Fontes de dados" mostra o uso do mês (número, percentual e barra). A partir de 80%, a atualização e o Início avisam. Esgotada, a brapi não é chamada nem contada até o mês seguinte, e os ativos da B3 usam o fechamento oficial do COTAHIST (que a atualização da carteira já baixa).
  - Os campos `monthlyQuota`, `autoOnlyInSession` e `minAutoInterval` do catálogo servem para outros provedores no futuro.
- Limitação: a brapi conta as requisições da chave em todos os PCs; o app conta só as deste PC (a tela avisa).
- Alternativas: consultar a cota pela API da brapi (não há endpoint documentado no plano gratuito); bloquear também a atualização manual fora do pregão (o usuário pode querer conferir a qualquer hora).
- Motivo: pedido do usuário; SPEC §5 (respeito aos limites das APIs).

### 2026-10-18 — D-38: Instalador, ZIP portátil e Release (F7)

- Decisão:
  - **Instalador** do Inno Setup 6 (`installer/patrion.iss`), por usuário (D-06), com `AppId` fixo `{5A345516-F4A3-4E8D-B057-50475B9F06F9}` (nunca muda: é o que faz a atualização instalar por cima). Atalho no Menu Iniciar, atalho na área de trabalho opcional, associação do `.invsave` em `HKA` (HKCU ou HKLM) como tarefa marcada, `ChangesAssociations=yes`, interface em português (`BrazilianPortuguese.isl`).
  - **Dados intocados:** nenhum `[UninstallDelete]`; o `[InstallDelete]` limpa só `{app}\data` (assets da versão anterior). A desinstalação mostra onde os dados ficaram. `test/installer_test.dart` protege essas regras.
  - **App aberto:** o runner cria o mutex `PatrionAppMutex` (e `Global\PatrionAppMutex`); o instalador usa `AppMutex` e `CloseApplications=no`: pede para fechar, nunca fecha à força.
  - **Runtime do Visual C++** junto do app pelo CMake (`InstallRequiredSystemLibraries`, sem o UCRT, que já vem no Windows 10 e 11). Sem isso, o app não abre num Windows limpo.
  - **ZIP portátil**: pasta `Patrion\` com o app e o `LEIA-ME.txt` (`installer/LEIA-ME-PORTATIL.txt`). Mesmas pastas de dados da versão instalada (D-05).
  - **Licenças:** os textos do SQLCipher (BSD-3) e do OpenSSL 4.0.3 (Apache-2.0, embutido no `sqlcipher.dll`), obtidos dos repositórios oficiais em 19/10/2026, ficam em `assets/licenses/` e entram na tela de licenças do Flutter (`NativeLicenses`), em Configurações > Sobre. `installer/AVISOS_DE_TERCEIROS.txt` vai junto do app (instalador e ZIP) com esses componentes, o runtime do Visual C++ e as fontes de dados (pendência da F5B e da F6).
  - **Release:** `tool/release/build_release.ps1` gera instalador, ZIP, `SHA256SUMS.txt` e notas (seção da versão no `CHANGELOG.md` + `installer/RELEASE_TEMPLATE.md`). O mesmo script roda no PC e no workflow `.github/workflows/release.yml`, disparado pela tag `vX.Y.Z`: confere a tag com o `pubspec.yaml`, roda formatação, análise e testes, instala o Inno Setup pelo Chocolatey se o runner não tiver e cria a Release **em rascunho** com `gh release create --draft` (`--prerelease` para `-beta` e `-rc`). Permissão `contents: write` só nesse job. `workflow_dispatch` faz um ensaio que guarda os arquivos como artefato.
  - **Versão:** `pubspec.yaml` `version: X.Y.Z+N`; a tag é `vX.Y.Z`; `AppInfo.version` acompanha (teste). O recurso de versão do instalador usa `X.Y.Z` sem o sufixo de pré-lançamento.
  - **Testes de distribuição:** `tool/release/test_install.ps1` (26 verificações: instalar, abrir, segunda instância com `.invsave`, atualizar com o app aberto, atualizar por cima, desinstalar mantendo os dados) e `tool/release/sandbox_test.ps1` (o mesmo no Windows Sandbox, na pasta de dados padrão).
- Alternativas: MSIX (exige assinatura e muda a pasta de dados para a virtualizada do pacote); WiX (mais verboso, sem ganho para um app por usuário); exigir o "Visual C++ Redistributable" no instalador (download extra e UAC).
- Motivo: SPEC §19 e D-06. Um Windows recém-instalado (ou o Windows Sandbox) não tem garantidamente o runtime do Visual C++, de que o app e os plugins dependem.

### 2026-10-18 — D-39: Instância única por pasta de dados e abertura do `.invsave` (F7)

- Decisão:
  - Argumentos soltos na linha de comando são arquivos para abrir (`LaunchOptions.files`); é assim que o Windows passa o `.invsave` do duplo clique.
  - **Uma instância por pasta de dados** (`InstanceGate`, `infrastructure/system/single_instance.dart`): a primeira trava `<dados>\instance\patrion.lock` (trava do sistema, liberada quando o processo termina, mesmo num travamento). A segunda não abre o banco e não mostra janela: grava `{"files": [...]}` em `instance\inbox\` (arquivo temporário renomeado, atômico), chama `AllowSetForegroundWindow` e sai. A primeira lê a pasta a cada 400 ms, apaga o pedido, traz a janela para a frente e abre os arquivos. Pedidos com mais de 1 minuto achados ao abrir são descartados.
  - Pastas diferentes (`--data-dir`) abrem ao mesmo tempo (teste de sincronização entre duas pastas, D-05).
  - Os arquivos esperam numa fila fora da sessão (`OpenRequests`): com o bloqueio ativo, depois do desbloqueio. A fila leva à Sincronização, que abre a prévia da importação do arquivo; nada é aplicado sem confirmação.
  - O log registra só o nome do arquivo recebido.
  - **Cuidado do AOT:** o build release removia o campo com o arquivo da trava (só escrito; `close()` nunca é chamado pelo app), o coletor de lixo fechava o arquivo e a trava sumia logo depois de abrir. Os arquivos de trava ficam numa lista estática (`_openLocks`). Achado no teste de instalação; os testes unitários (JIT) não pegam.
- Alternativas: mutex nomeado por FFI (o `GetLastError` depois de uma chamada FFI não é confiável no Dart); instância única no runner C++ com `WM_COPYDATA` (precisaria localizar a janela certa entre pastas de dados diferentes); deixar abrir duas instâncias (duas cópias gravando o mesmo banco).
- Motivo: SPEC §19 (associação do `.invsave`) e integridade do banco.

### 2026-10-18 — D-40: Verificador de atualizações (F7)

- Decisão:
  - `UpdateChecker` (`application/updates/`) atrás da interface `ReleaseFeed`; o adaptador `GitHubReleaseFeed` (`infrastructure/updates/`) consulta `api.github.com/repos/<AppInfo.releasesRepository>/releases/latest` sem token (D-07) ou, com as versões de teste, `/releases?per_page=30` (maior versão SemVer que não seja rascunho). Cabeçalho só com `User-Agent: Patrion/<versão>`.
  - Comparação SemVer com `pub_semver`; `1.0.0 > 1.0.0-rc.1`. Pré-lançamentos ignorados por padrão (opção "Incluir versões de teste"). Tags fora do padrão `vX.Y.Z` são ignoradas.
  - Frequência: automática no máximo uma vez a cada 24 horas (10 s depois de abrir; pode ser desligada); manual no máximo uma vez por minuto. A API sem token permite 60 consultas por hora por IP.
  - Estado em `dev_settings` (`updates.state`, só deste PC): opções, última consulta bem-sucedida, última versão encontrada (com notas e link) e versão ignorada.
  - Sem internet ou com erro, a automática falha em silêncio e mantém o último resultado; a manual mostra a mensagem. Nunca bloqueia o uso.
  - Interface: Configurações > Atualizações (opções, "Verificar agora", notas, "Abrir página de download", "Ignorar esta versão") e aviso no Início. O link só abre páginas do próprio repositório no GitHub (outro endereço vira o link da tag).
  - `url_launcher` 6.3.3 (BSD-3, do time do Flutter, suporta Windows, Android e iOS) para abrir o navegador.
- Alternativas: baixar e executar o instalador sozinho (é a atualização automática da Fase 15, que exige verificação de autenticidade); consultar a página HTML das Releases (frágil).
- Motivo: SPEC §19 ("Verificador de atualizações").

### 2026-10-19 — D-41: Falhas intermitentes do SGS e preço atual na Carteira (pós-F7)

- Contexto: na atualização de 19/10/2026 (dia útil) o app mostrou duas falhas do SGS. Consultas repetidas ao SGS real mostraram que a mesma URL alterna os dados, uma página HTML de erro com **status 200**, `{"erro":{}}` e 502; e que um período sem dados responde **404** com `Value(s) not found` (às vezes com status 200), enquanto o IPCA de um mês ainda não publicado responde sempre `{"erro":{}}`. As janelas de 5 anos (abaixo do limite de 10) e a Selic diária não eram o problema.
- Decisão:
  - **Do nosso lado:** (1) a busca incremental pedia a partir do dia (ou mês) seguinte ao último guardado, quase sempre um período vazio: o 404 virava "erro inesperado" e o `{"erro":{}}` do IPCA, "formato inesperado". Agora começa **no último dado guardado (incluído)**, então o período sempre tem dado e a regravação é idempotente (chave natural). (2) O adaptador trata 404 com `not found` como lista vazia.
  - **Do BCB:** `MarketHttp.getText(retryIf:)` repete respostas 2xx que são falha passageira (página HTML ou `{"erro"...}` sem `not found`), com a mesma espera do 5xx (1 s, 2 s, 4 s); o SGS passou a 4 tentativas. Esgotadas, a última resposta é recusada como antes (`DataError`).
  - Cada série continua independente (a falha de uma não interrompe as outras). As falhas de um provedor nos indicadores viram **um aviso só**, com as séries que ficaram sem dado ("Séries não atualizadas: CDI e IGP-M. …"); uma série obtida por outra fonte (IPCA pelo IBGE) não conta como falha. O log passou a dizer a série (`bcb_sgs (CDI): dados`), nunca valores.
  - **Carteira:** coluna "Preço médio / Atual" (duas linhas, como o cabeçalho): preço médio em cima, preço unitário atual em negrito embaixo, com o ícone de desatualizado; fonte, data, tipo e coleta no tooltip (mesmo texto do valor de mercado, `MarketLabels.valuation`). Sem preço: "indisponível" (avaliação por saldo não tem preço unitário). O percentual continua só no resultado. Para caber em 1280 px: conta em duas linhas (instituição e conta, cortadas com tooltip acima de 150 px), "Qtd." no cabeçalho (tooltip "Quantidade") e espaçamento de 16 px. No detalhe do ativo, "Preço atual" em destaque ao lado do preço médio, com fonte e data embaixo.
- Alternativas: trocar o SGS por outra fonte (desnecessário: o serviço responde, só de forma instável); tratar `{"erro":{}}` como "sem dados" (esconderia falhas reais); coluna separada para o preço atual (não cabia em 1280 px).
- Motivo: regra 1 (sem dado inventado, nada some sem aviso) e pedido do usuário.

### 2026-10-22 — D-42: Adição rápida de ativos pelo ticker (M-01, ajuste antes da F8)

- Contexto: no uso real, adicionar uma ação exigia cadastrar o ativo com 11 campos e registrar a compra em outra tela; o ticker não era normalizado ("ativo1").
- Decisão:
  - **Formulário curto "Adicionar ativo"** (Carteira e Cadastros; renda fixa, cripto e internacional continuam no "Cadastro completo"): ticker, quantidade, preço, data e conta; nome e classe aparecem para conferir; setor, segmento, ISIN, liquidez, fonte de preço e observações ficam em "Mais detalhes". Ativo já cadastrado (mesmo ticker na B3): só a compra. Sem conta cadastrada, o formulário pede o nome da corretora e cria a instituição com uma "Conta principal" em BRL.
  - **Ticker normalizado** (`Tickers.normalize`): maiúsculas e sem espaços nos mercados de ticker (B3, NYSE, Nasdaq, cripto, balcão); na B3, o código do fracionário ("ATIVO1F") vira o do lote padrão. Códigos do Tesouro e manuais ficam como digitados. Vale também no cadastro completo.
  - **Consulta ao sair do campo** (`MarketDataService.lookupTicker`, provedores `TickerInfoProvider`, na ordem): (1) **catálogo da B3** tirado do arquivo diário do COTAHIST do último pregão (classe pelo código BDI: 02/07/08 ação, 12/13 FII e Fiagro, 14 ETF — Fiagro e FII pelo nome —, 32 a 36 BDR; nome resumido + especificação; ISIN), guardado no cache (`b3_tickers.json`, ~70 KB) e baixado de novo só quando falta um ticker e o catálogo é anterior ao último pregão (no máximo uma vez por dia); o ZIP e o TXT são apagados (D-05). (2) **brapi**: a lista `/api/quote/list?search=` responde **sem chave** (vai sem o cabeçalho, para não gastar a cota) e dá nome, tipo, setor (traduzido do inglês) e subsetor; com chave, a cotação com `modules=summaryProfile` dá o nome completo, setor e indústria em português e o **preço, guardado como qualquer cotação** (o ativo novo já sai com valor de mercado). Classe e ISIN vêm da primeira fonte que informa (o catálogo oficial); nome, setor e segmento, da última (a brapi). A consulta conta uma requisição na cota da brapi e respeita fontes desligadas. Só o ticker vai às fontes (regra 8).
  - **Sem resultado:** "não encontrado" (fontes responderam) ou "sem conexão" (nenhuma respondeu); o usuário preenche nome e classe e segue com o cadastro manual. Ticker que nenhuma fonte conhece fica com preço informado (manual); offline, com preço de mercado. Funciona offline com o catálogo já baixado.
  - **Saldo inicial** ("Posição que já tenho"): uma **compra** na data aproximada com a nota "Saldo inicial (posição informada pela corretora)"; é o modo padrão enquanto a carteira não tem operações. A tela avisa que a TIR fica aproximada. Não foi criado um código novo de origem ou tipo de operação: um PC com a 1.0.0 não reconheceria o código no save.
  - Ativo, conta e compra são gravados **numa transação só** (`QuickAddService`). Depois de gravar, o app busca a cotação do ativo novo em segundo plano (fechamento do COTAHIST).
- Alternativas: catálogo de tickers no banco (cresceria o banco com dado público recuperável); classe pelo final do código (ambígua no "11": unit, FII ou ETF); tipo de operação "saldo inicial" (quebraria a compatibilidade do save com a 1.0.0).
- Motivo: pedido do usuário (uso real); regras 1, 2 e 8.

### 2026-10-22 — D-43: Menu com uso diário em cima e Configurações por seções (M-02)

- Contexto: Sincronização, Backup e Fontes de dados ficavam no mesmo nível de Início, Carteira e Operações, e o menu vai crescer com as próximas fases.
- Decisão:
  - Menu de cima: **Painel** (o antigo Início), Carteira, Operações e Cadastros. Rodapé (`NavigationRail.trailingAtBottom`), depois de um divisor: **Sincronizar** e **Configurações** (sempre a última). O item Sincronizar ganha uma marca (e o tooltip explica) quando a última importação de algum computador tem 7 dias ou mais (`staleSyncDays`, o mesmo aviso do Painel).
  - **Configurações** com endereço por seção (`/configuracoes/<seção>`): Geral, Segurança, Fontes de dados, Backup, Sincronização e Sobre (as pastas deste computador foram para Sobre). As telas de Backup, Fontes de dados e Sincronização continuam as mesmas, dentro da seção. Sincronizar abre a seção de sincronização: **exportar o save leva 2 cliques** de qualquer tela.
  - Endereços constantes em `Routes`; os da 1.0.0 (`/fontes`, `/backup`, `/sincronizacao`) redirecionam para as seções, e os avisos (restauração, bloqueio, cota, atualização, `.invsave` aberto pelo Explorador) abrem a seção correspondente.
  - O Painel vazio e a Carteira vazia oferecem "Adicionar ativo" (M-01).
- Alternativas: menu "Sincronizar" com um menu suspenso de exportar/importar (a lógica de exportação e a prévia vivem na tela de sincronização; ir até ela mantém o fluxo e o histórico à vista); abas no topo das Configurações (seis abas não cabiam bem ao lado das ações das telas).
- Motivo: pedido do usuário (uso real).

### 2026-10-22 — D-44: Controle de caixa opcional, desligado por padrão (M-03; altera D-21)

- Contexto: cada compra era descontada do caixa da conta (D-21). Quem não registra depósitos via caixa e patrimônio negativos (ex.: −R$ 3.729,60 logo depois de uma compra), o que não faz sentido para quem só acompanha os ativos da corretora.
- Decisão:
  - Preferência **"Controlar saldo em caixa"**, **desligada por padrão**, em Configurações → Geral. É **geral** (não por conta) e fica em `shared_settings` (`portfolio.track_cash`, JSON `true`/`false`): vai no save e vale nos dois computadores, porque muda os totais. Por conta foi descartado por ora: exigiria mudar o schema de `accounts` (sincronizável) para um caso que a opção geral já resolve.
  - O motor continua calculando o caixa por conta (`PortfolioCalculator`, sem mudança). `PortfolioSummary.build(trackCash:)` decide se ele entra: **desligado**, o caixa de cada moeda é zero, não há aviso de caixa negativo, o patrimônio é o valor de mercado das posições e a alocação não tem fatia de caixa; **ligado**, tudo como na 1.0.0. No domínio o padrão é `true` (os testes antigos do motor seguem iguais); no app, sem a preferência gravada, vale `false`.
  - O Painel esconde o card "Caixa" e explica o patrimônio ("valor de mercado das posições"). Proventos, vendas e lucro realizado continuam nos próprios cards. Depósitos e retiradas continuam registráveis (sem efeito nos totais com a opção desligada).
  - **TIR e resultado** não mudam: compras, vendas e proventos sempre foram fluxos do MWR, que já excluía o caixa.
  - Dinheiro parado: ativo da classe **Caixa** com saldo informado (já existia), que entra no valor de mercado.
  - No saldo inicial do cadastro rápido (M-01), com a opção ligada, "Não mexer no caixa" (marcado) registra também um depósito do mesmo valor.
  - Os retratos da carteira passam a ser recalculados quando `shared_settings` muda (`PortfolioRepositories.watchChanges`).
- Alternativas: ajustar o caixa automaticamente com depósitos fictícios (inventaria operações); esconder só o aviso (o patrimônio continuaria negativo).
- Motivo: pedido do usuário (uso real); regra 1 (nada inventado).

### 2026-10-22 — D-45: Carteira como lista por ativo, com painel de detalhes (M-05)

> Desde a D-49 (M-07), o painel de detalhes foi substituído pela página do ativo em tela cheia.

- Contexto: a tabela da Carteira tinha colunas técnicas (classe, conta, preço médio em duas linhas) e não destacava onde está o dinheiro; lucro em R$, total aplicado, variação do dia e gráfico não estavam a um clique, e comprar ou vender exigia outra tela.
- Decisão:
  - **Um item por ativo**, somando as contas (`Holdings`, domínio puro; fórmulas em `FORMULAS.md` §2.4). A divisão por conta continua na página do ativo e em Operações. Ordem pelo valor da posição (sem cotação, pelo total aplicado; outras moedas convertidas pelo câmbio guardado só para ordenar); zero cotas no fim, em cinza, sem esconder (o filtro "Mostrar encerradas" saiu).
  - Linhas com `Row`/`Expanded` (não `DataTable`): as colunas dividem a largura, então a lista sempre cabe em 1280 px; números encolhem (`FittedBox`) em janelas estreitas. A cotação mostra fonte e data embaixo (regra 1: dado antigo com a data à vista), além do ícone de desatualizado.
  - **Painel de detalhes por cima da lista** (560 px à direita, com fundo escurecido; clicar fora ou no X fecha). Ao lado da lista não cabia em 1280 px junto das seis colunas.
  - **Variação do dia e do mês**: `MarketPrice` ganhou o fechamento anterior e o do fim do mês anterior (`PriceReference`), calculados por `MarketPricing.withReferences` a partir dos fechamentos guardados dos últimos 45 dias (`MarketRepository.closesSince`). Não foi gravado o "fechamento anterior" da brapi: seria mais um campo no schema, e o COTAHIST do último pregão já é baixado na atualização.
  - **Gráfico** com o `fl_chart` 1.2.0 (já aprovado na D-02, agora adicionado): fechamentos guardados (preço bruto, por unidade) mais a cotação atual, linha horizontal tracejada no preço médio. Menos de dois pontos no período: "indisponível" com o motivo e o botão "Baixar histórico". `Decimal` vira `double` só para desenhar (regra 6, exceção).
  - **Comprar e Vender** no painel (`showTradeDialog`): conta (na venda, só as que têm o ativo; padrão, a de maior quantidade), quantidade, preço, data e custos; grava pelo `OperationService` (validações, duplicatas e posição negativa como antes). A lista se reordena sozinha.
- Alternativas: manter a tabela e só reordenar (não resolvia o painel); painel lateral fixo (apertava a lista em 1280 px); gráfico próprio com `CustomPainter` (o `fl_chart` já estava aprovado).
- Motivo: pedido do usuário (a tela mais usada).

### 2026-10-22 — D-46: Painel com gráficos, itens 1, 2, 3, 6 e 7 do M-04

- Contexto: o Início era uma grade de números. O M-04 pede um painel visual; os itens 4 (evolução), 5 (rentabilidade comparada com CDI e Ibovespa) e 9 (seletor de período) dependem do histórico e dos benchmarks da F8 e ficaram para ela, como pedido. O item 8 (câmbio e indicadores numa faixa no rodapé) não estava entre os itens pedidos agora: o painel "Câmbio e indicadores" continua como estava e o item foi registrado na F8 (SPEC §21).
- Decisão:
  - **Destaques no topo** (três cartões largos): patrimônio, resultado total (R$ e % sobre o dinheiro aplicado) e **variação do dia** da carteira, que soma só os ativos com cotação de mercado e fechamento anterior guardado e se declara **parcial** quando falta algum. Os outros cartões continuam embaixo.
  - **Distribuição em rosca** (`fl_chart` `PieChart`) por ativo, classe, setor e instituição, sempre com a legenda em texto (nome, %, valor): a cor nunca é o único indicador. Cores: a paleta categórica validada do guia de visualização (azul, laranja, verde-água, amarelo, magenta, verde, violeta; tons próprios no tema escuro), em **ordem fixa**; da 8ª fatia em diante, "Outros" em cinza. O validador de paleta do guia não pôde ser executado neste PC (sem Node.js); a paleta usada é a documentada como aprovada nos dois temas, e a legenda em texto cobre a regra de alívio para os tons de menor contraste.
  - **Aportes**: no mês e no ano, e barras dos últimos 12 meses com compras/aportes e vendas/resgates lado a lado (tooltip com o valor). O **saldo inicial** do cadastro rápido não conta como aporte (é uma posição antiga, numa data aproximada); para isso a nota do saldo inicial passou ao domínio (`InitialBalance`).
  - **Proventos**: barras por mês e total de 12 meses, pela data registrada da operação. Sem nada registrado, o texto diz isso em vez de um gráfico vazio.
  - **Maiores altas e baixas** no dia ou no mês (`MarketPrice.dayChange`/`monthChange`, D-45), até três de cada lado.
  - Cálculos no domínio (`DashboardMetrics`), fórmulas em `FORMULAS.md` §3.1; nada é estimado. Eixos com rótulos curtos ("20 mil").
- Alternativas: barras horizontais na distribuição (a rosca com legenda ocupa menos altura em quatro cartões); gráfico de aportes empilhado (compras e vendas não se somam).
- Motivo: pedido do usuário (uso real); regras 1 e 6.

### 2026-10-22 — D-47: "Atualizar agora" também cota ativos recém-cadastrados (pós-M-05)

- Contexto: verificação pedida pelo usuário. Numa pasta de dados nova, com a chave da brapi, um ativo cadastrado com cotação automática (pelo cadastro completo, ainda sem operações) não recebia preço em "Atualizar agora": o log mostrava "Atualização da carteira: 0 ativos". A atualização só cobria ativos com posição aberta (D-35). Além disso, a página do ativo procurava o preço só entre as posições e mostrava "indisponível" mesmo com a cotação guardada.
- Decisão: a atualização da carteira cobre os ativos com preço de mercado e **posição aberta ou nenhuma operação ainda**; posições encerradas continuam de fora (poupa a cota da brapi). O retrato da carteira passa a carregar o preço de mercado de todos os ativos (`PortfolioSnapshot.marketPrices`), e a página do ativo usa esse preço quando não há posição. No cadastro rápido (M-01), a consulta do ticker já guarda a cotação da brapi (com chave).
- Verificado no app real: pasta nova, chave copiada, ATIVO4 cadastrado sem operações; depois da correção, "1 ativos" no log e a cotação (brapi) na página do ativo.
- Motivo: regra 1 (o dado existe e deve aparecer, com fonte e data) e pedido do usuário.

### 2026-10-23 — D-48: Histórico completo de cotações em segundo plano (M-08; altera D-35)

- Contexto: o app guardava só os fechamentos recentes (o "Baixar histórico" era manual, por ativo), e o gráfico de 1 ano mostrava cerca de nove dias. A página do ativo (M-07) e a evolução patrimonial (M-09) precisam de anos de histórico.
- Decisão:
  - **Ano inicial padrão: 10 anos antes do atual** (era 5). Vale para COTAHIST, câmbio e indicadores; quem escolheu um ano em Fontes de dados continua com o escolhido.
  - **Histórico completo em segundo plano** (`HistoryBackfillService`): depois da atualização automática da abertura, depois de cadastrar um ativo (rápido ou completo) e pelo botão "Baixar histórico completo" (Fontes de dados → Histórico de cotações). Cobre os ativos com cotação automática, **inclusive os de posição encerrada** (a evolução patrimonial passa por eles); Tesouro, caixa e preço informado ficam de fora.
  - **B3:** COTAHIST anual, do ano mais recente para o mais antigo, até o ano inicial. Um arquivo serve a **todos** os ativos da B3 (todos os tickers são extraídos de uma vez); o ZIP e o TXT são apagados logo depois (D-05), e as sobras de um download interrompido são apagadas no início e no fim de cada execução.
  - **Retomada:** cada ano lido fica registrado por ticker em `dev_settings` (`market.history_backfill`, só deste PC). Fechar o app no meio perde só o ano em andamento. Um ano está completo se foi lido depois de terminar; o ano corrente, se foi lido há até 10 dias (depois disso, a atualização diária cobre os últimos 15 dias). Sem rede, a execução para e continua na próxima abertura.
  - **Ativo novo:** como os arquivos não ficam guardados (D-05), os anos são baixados de novo, uma vez, para todos os ativos juntos. Um pedido durante a execução vira uma volta a mais no fim dela.
  - **Proventos e eventos** (B3, ações e FIIs) do ativo baixados junto e renovados a cada 30 dias. Ativos de fora da B3: o histórico do provedor individual (gaps desde o ano inicial), uma vez por dia.
  - **Fila própria no HTTP** para os arquivos anuais (`lane`): o download longo não faz a atualização diária nem o "Atualizar agora" esperarem.
  - **Progresso discreto** no rodapé do menu ("Baixando histórico de ATIVO1… 2019", com barra) e na seção de Fontes de dados, que mostra também, por ativo, desde quando há fechamentos.
- Alternativas: baixar tudo de uma vez ao cadastrar (trava o cadastro por minutos); guardar os arquivos anuais para reler (centenas de MB no disco, contra D-05); brapi paga (histórico ajustado, mas pago e com a mesma lacuna de eventos, `FONTES_DE_DADOS.md` §1).
- Motivo: MUDANCAS M-08; regras 1 e 2 (só fechamentos oficiais, com fonte e datas).

### 2026-10-23 — D-49: Página do ativo em tela cheia no lugar do painel lateral (M-07; altera D-45)

- Contexto: o painel lateral do M-05 era estreito, cobria as colunas da lista e o gráfico ficava pequeno; com o histórico de 10 anos (D-48), dá para analisar o ativo ao longo dos anos.
- Decisão:
  - O clique na linha da Carteira abre `/carteira/ativo/:id` em tela cheia. A rota é filha da Carteira: a lista continua montada por baixo e mantém a busca e a rolagem ao voltar. O painel lateral (`asset_panel.dart`) foi removido.
  - **Cabeçalho fixo** (Voltar, Comprar, Vender sempre visíveis); o resto da página rola.
  - **O gráfico mostra só o mercado**: fechamentos diários, sem preço médio, compras, vendas ou valor da posição, e sem índices (a comparação fica no Painel, M-09). Períodos de mercado (1M a 10A e Tudo), não "desde a minha compra"; o padrão é 1A, e, sem histórico para ele, o maior período coberto. Período sem dados fica desabilitado com o motivo.
  - **Preço ajustado por proventos e eventos** calculado pelo app, a partir dos fechamentos brutos e dos eventos da B3 (`FORMULAS.md` §2.5), rotulado como calculado. Desligado por padrão (a cotação publicada é o que o usuário vê na corretora); quando há desdobramento, grupamento ou bonificação no período, o gráfico bruto avisa que a mudança de preço não é ganho nem perda.
  - **Saltos sem evento** (a partir de −40% ou +66,7%) viram aviso, nunca ajuste automático (regra da `FONTES_DE_DADOS.md` §1). A confirmação manual de um evento suspeito (com fonte "manual") fica para quando houver o cadastro de eventos do usuário (F11).
  - Cartões com os números da carteira (total aplicado, preço médio, cotação, lucros, proventos, % da carteira, por corretora) e abas Operações, Proventos e Dados do ativo; editar, informar preço e atualizar ficam num menu do cabeçalho e na aba de dados.
  - O eixo de datas dos gráficos (`DateAxis`) põe os rótulos no início de cada ano ou mês.
- Alternativas: painel mais largo (continuaria cobrindo a lista); marcar compras e vendas no gráfico (pedido explícito de não misturar a carteira com o mercado); ajuste automático por saltos de preço (proibido sem evento confirmado).
- Motivo: MUDANCAS M-07; regras 1 (nada inventado: sem histórico, "indisponível") e 2 (fonte e tipo do dado, inclusive "calculado").

### 2026-10-23 — D-50: Ibovespa pela B3 (estatísticas de índices) (M-09)

- Contexto: a comparação do Painel precisa do Ibovespa diário. O COTAHIST não traz índices; o Yahoo (`^BVSP`) é não oficial e vem desligado (D-08); a brapi só com plano pago para o histórico.
- Decisão: adaptador `B3IndexProvider` para o serviço de estatísticas de índices do site da B3 (o mesmo domínio dos proventos, D-35): um ano por requisição, tabela dia × mês em pontos, gravado como o indicador `ibov` (unidade "pontos") em `mkt_indicators`, com fonte e datas, atualizado com os demais indicadores. Testado em 23/10/2026: 2.685 pregões de 04/01/2016 a 22/10/2026, os mesmos dias do COTAHIST.
- Riscos: endereço interno, não documentado (como os proventos): se mudar, o app avisa na atualização e a comparação usa o que já está guardado ou fica indisponível.
- Alternativas: BOVA11 como aproximação (é um ETF, com taxa e erro de acompanhamento); Yahoo (não oficial, termos restritivos).

### 2026-10-23 — D-51: Painel com evolução patrimonial, TWR e comparação com índices (M-09; antecipa parte da F8)

- Decisão:
  - **Evolução patrimonial** calculada dia a dia a partir das operações e dos fechamentos guardados (`WealthHistory`, `FORMULAS.md` §3.2), num isolate, recalculada quando a carteira muda ou os dados de mercado mudam (no máximo a cada 3 s, porque o histórico completo grava em sequência). O último dia usa os valores do retrato da Carteira: os números batem.
  - **Total aplicado** = aportes − resgates (com custos), não o custo das posições abertas: é a pergunta "quanto eu coloquei?", e o espaço entre as linhas é o ganho, realizado ou não. O custo das posições continua em "Valor investido".
  - **Ativos sem preço** entram na evolução no primeiro preço (com o aplicado acumulado e, no TWR, como aporte do valor), e os que nunca tiveram preço ficam fora, sempre com uma nota no gráfico (regra 1: nada estimado pelo custo).
  - **Proventos** ficam fora do patrimônio e das simulações em R$ (o patrimônio não inclui o caixa) e entram no TWR como retorno.
  - **Comparação** com CDI, Ibovespa (D-50) e IPCA, desligada por padrão: em R$, "os mesmos aportes nas mesmas datas no índice"; em %, TWR contra o índice, ambos a partir de 0%. Rotulada como simulação hipotética (regra 3).
  - **Faixa de números** no topo (patrimônio, total aplicado, ganho, rentabilidade no ano); os demais indicadores do M-04 continuam em "Mais números". Distribuição numa rosca só, com seletor.
  - **Desempenho:** `DecimalMath.divide` passou a dividir só com inteiros e `rescale` a devolver a forma compacta. Antes, numa cadeia de multiplicações (o índice do TWR de 10 anos), a representação interna crescia a cada passo e o cálculo levava minutos; agora, 10 anos levam frações de segundo. Os resultados não mudaram (todos os testes de cálculo passam iguais).
- Alternativas: aplicado como custo das posições (não responde "quanto coloquei" quando há vendas com lucro); preencher dias sem preço pelo custo (proibido); comparação como gráfico separado (pedido para ser opção do gráfico principal).
- Motivo: MUDANCAS M-09; regras 1, 2, 3 e 10.

### 2026-10-23 — D-52: Corretora escolhida na hora; Cadastros em Configurações (M-06; altera D-42 e D-43)

- Contexto: antes do primeiro ativo era preciso criar instituição e conta em Cadastros, que depois quase não era usado mas ocupava o menu; os ativos precisam continuar separados por corretora.
- Decisão:
  - **Campo "Corretora / custodiante"** no "Adicionar ativo" e no Comprar: as corretoras usadas como sugestões (o nome da instituição; com mais de uma conta ativa, "Corretora A · Conta"), a última usada (ou a do ativo, na compra) já preenchida. Um nome que não está na lista é procurado entre as instituições sem diferença de maiúsculas, acentos e espaços (`normalizeNameKey`); se não existir, a instituição (tipo corretora) e a conta **"Principal"** são criadas ao salvar (`RegistryService.accountForBroker`). A conta criada pelo cadastro rápido deixa de se chamar "Conta principal". Na venda, só as corretoras com o ativo.
  - **Carteira**: filtro por corretora (instituição), lembrado em `dev_settings` (`portfolio.broker_filter`, só deste PC, como a vista); o mesmo ticker em várias corretoras continua numa linha (D-45), com a quebra na página do ativo (D-49); "Agrupar por corretora" mostra uma seção por instituição com o subtotal em reais (`portfolio.group_by_broker`).
  - **Transferência de custódia** pela página do ativo, com as operações de transferência que já existiam (saída e entrada ligadas; custo e preço médio mantidos, sem lucro). O destino aceita corretora nova.
  - **Cadastros sai do menu** e vira Configurações → "Corretoras e ativos" (`/configuracoes/corretoras`; `/cadastros` redireciona), com as mesmas funções. O menu de cima fica com Painel, Carteira e Operações.
  - A tela Operações continua escolhendo a conta pela lista (é o lugar das correções e dos tipos menos comuns).
- Alternativas: corretora como lista fixa (obrigaria a cadastrar antes); filtro sincronizado no save (é preferência de vista, não dado da carteira).
- Motivo: MUDANCAS M-06.

### 2026-10-23 — D-53: Tela Desempenho e rentabilidade mês a mês (F8, parte 1)

- Contexto: o escopo restante da F8 foi aprovado em 23/10/2026 (SPEC §21), com IMA/IDkA e vacância/emissões de FII como "indisponível" e o lançamento dos proventos pagos da B3 (quantidade na data-com pelas operações; sem sugestão quando a posição foi lançada como saldo inicial depois da data-com).
- Decisão:
  - **Tela Desempenho** no menu, entre Carteira e Operações (`/desempenho`), com abas; a parte 1 traz a aba Rentabilidade. Benchmarks e Risco entram nas partes 2 e 3, como abas da mesma tela.
  - **Uma fonte só para a rentabilidade:** o índice do TWR da evolução patrimonial do Painel (D-51), já calculado num isolate. A tabela mês × ano, os cartões do período e o Painel usam os mesmos números; nada é recalculado por outro caminho.
  - **Períodos** 1M, 3M, 6M, YTD, 1A, 3A, 5A, 10A, Tudo e personalizado; aparecem só os que os dados sustentam (a carteira já existia no dia-base), como pede a SPEC §8. O padrão é 1A (ou Tudo, se a carteira for mais nova).
  - **CDI do ano e do período** no mesmo intervalo exato do retorno da carteira, para o "% do CDI" ser comparável; **retorno real** pelo IPCA publicado, com a data até onde ele vai; **CAGR** só acima de um ano; **TIR do período** ao lado, para comparar a metodologia (em menos de um ano, o equivalente do período).
  - O cartão de número do Painel virou o widget comum `StatCard`, usado também pelo Desempenho.
- Alternativas: tabela por ativo (fica para a página do ativo, se pedido); rentabilidade a partir do custo (não neutraliza aportes; o TWR é o padrão de mercado para comparar com o CDI).
- Motivo: SPEC §8, §9 e §21 (F8); regras 1 (sem dados, "indisponível") e 10 (`FORMULAS.md` §3.4).

### 2026-10-23 — D-54: Benchmarks na tela Desempenho (F8, parte 2)

- Decisão:
  - **Aba Benchmarks**, no mesmo período da Rentabilidade (o seletor fica acima das abas e vale para as duas).
  - **Índices:** CDI, Selic, IPCA e IGP-M (BCB, já guardados), Ibovespa e **IFIX** (B3, a mesma fonte, D-50), **Bitcoin** (Binance, par BTC/USDT, desde 17/08/2017), **S&P 500 e Nasdaq** (Yahoo, `^GSPC` e `^IXIC`; a fonte continua desligada por padrão, D-08). Os novos ficam em `mkt_indicators` (séries `ifix`, `btc_usd`, `sp500`, `nasdaq`, em pontos ou US$), com fonte e datas, atualizados com os demais indicadores. **IMA e IDkA** aparecem como indisponíveis, com o motivo (histórico pago na ANBIMA; aprovado em 23/10/2026).
  - **Bitcoin em reais pelo par em dólar × PTAX**, e não pelo BTC/BRL da Binance: o BTC/BRL só existe desde 10/2020, e juntar as duas séries criaria um salto artificial. É uma série calculada, rotulada como tal; o retorno em dólar aparece ao lado. O mesmo para S&P 500 e Nasdaq (índices de preço, sem dividendos, como está na metodologia).
  - **Comparação justa:** cada índice contra o TWR da carteira no mesmo intervalo, que termina no último dia com dado do índice (o IPCA para no último mês publicado). Índice sem dado no dia-base fica indisponível, com a data desde quando há dados; nunca se completa com estimativa.
  - **Tabela** com todos os índices (fonte, moeda, período coberto, acumulado, ao ano acima de um ano e carteira − índice em p.p.), a metodologia no ícone de cada um; **gráfico em base 100** com a carteira e até 4 índices escolhidos (cinzas e tracejados fixos por índice, legenda sempre visível; acima de 4 as linhas não se distinguem).
  - O "Comparar com" do Painel ganhou o IFIX.
  - Corrigido junto: o adaptador do Yahoo codificava o "^" dos índices duas vezes (`%255E`), e a consulta de `^GSPC` falharia.
- Alternativas: BTC/BRL da Binance (curto) emendado ao BTC/USDT (salto na emenda); BOVA11/XFIX11 no lugar dos índices (ETFs, com taxa e erro de acompanhamento); S&P 500 com dividendos (sem fonte gratuita).
- Motivo: SPEC §12.5 e §21 (F8); regras 1, 2, 3 e 10 (`FORMULAS.md` §3.5).

### 2026-10-23 — D-55: Risco na tela Desempenho (F8, parte 3)

- Decisão:
  - **Aba Risco**, no período escolhido acima das abas: volatilidade, queda máxima, Sharpe (contra o CDI) e beta (contra o Ibovespa) da carteira, pelo índice do TWR; por ativo, volatilidade e queda máxima pelo **preço ajustado** (sem as quedas falsas dos desdobramentos); correlação entre os 10 maiores ativos. Calculado num isolate (`RiskService`), recalculado quando o período ou os dados mudam.
  - **Anualização pela frequência observada** (`n × 365,25 ÷ dias`), e não por 252 fixo: vale para pregões da B3 e para cripto, que negocia todo dia.
  - **Mínimos** para não mostrar número sem base: 20 retornos (volatilidade), 60 em comum (correlação), 12 meses (Sharpe e beta). Abaixo disso, "indisponível" com o motivo (regra 1).
  - **Posição de hoje** com os valores em reais da Carteira (os mesmos do Painel): concentração com seletor, HHI e número efetivo; exposição cambial; liquidez (do cadastro ou, sem ela, a padrão da classe, rotulada assim).
  - **Alocação-alvo por classe** em `shared_settings` (`portfolio.allocation_targets`, frações em texto; vale em todos os PCs e vai no save, sem tabela nova). A soma precisa ser 100%; esvaziar apaga. A tabela mostra o desvio em p.p. e em reais, como informação.
  - Corrigido junto: qualquer gravação em `shared_settings` recalculava o retrato da carteira e a evolução de 10 anos; agora só o controle de caixa (D-44) recalcula.
- Alternativas: volatilidade com 252 fixo (erra em cripto e em séries com lacunas); risco pelo preço bruto (desdobramentos viram quedas); alvos numa tabela sincronizável nova (mudança de schema sem necessidade).
- Motivo: SPEC §12.6 e §21 (F8); regras 1, 3 e 10 (`FORMULAS.md` §11).

### 2026-10-23 — D-56: Renda passiva e lançamento dos proventos pagos da B3 (F8, parte 4)

- Decisão:
  - **Tela Renda passiva** no menu (`/renda`, entre Desempenho e Operações): recebido em 12 meses, média mensal, renda sobre o patrimônio e sobre o custo; recebido, anunciado e projetado (hipotético) lado a lado; proventos por mês (24 meses); próximos pagamentos; por ano (por tipo) e por ativo.
  - **Recebido = operações registradas**, sempre. Os proventos da B3 (D-35, D-48) servem para o anunciado, o calendário e a sugestão; nunca entram nos totais sem virar operação.
  - **Lançar proventos pagos** (aprovado em 23/10/2026): quantidade no fim da data-com pelas operações, por conta; prévia com cada provento (conta, quantidade × valor por cota, data-com) para marcar ou desmarcar; grava numa transação, como operações comuns (origem manual, editáveis) com a nota "Lançado dos proventos da B3 (data-com dd/mm/aaaa)", que também evita sugerir de novo. Sem um tipo de origem novo: um PC com a 1.2.0 importa o save sem estranhar.
  - **Saldo inicial depois da data-com:** não sugere e explica, agrupado por ativo (regra pedida pelo usuário). A posição lançada como saldo inicial é a primeira notícia dela; a quantidade antes disso não é conhecida.
  - **JCP:** o valor da B3 é bruto; a prévia pede a alíquota do IR retido (padrão 15%, "confira no informe da corretora") e grava o imposto na operação (SPEC §7: impostos registrados pelo usuário, aqui confirmados por ele).
  - Já registrado = mesma conta, ativo e tipo, com a nota da data-com ou com data entre a data-com e 10 dias depois do pagamento (quem lançou à mão perto da data não recebe a sugestão de novo).
- Alternativas: lançar automaticamente (proibido gravar sem confirmação); quantidade pela posição de hoje (erra quem comprou ou vendeu depois); estimar a quantidade antes do saldo inicial (seria inventar).
- Motivo: SPEC §12.7 e §21 (F8); regras 1, 3 e 10 (`FORMULAS.md` §12).

### 2026-10-23 — D-57: Visões por classe na Carteira (F8, parte 5)

- Decisão:
  - **Seletor acima da lista da Carteira** (Todos, FIIs, Renda fixa, Cripto, Internacional), cada visão só quando a carteira tem posição aberta na classe; com só "Todos", a Carteira fica como antes. Sem tela nova no menu.
  - **FIIs:** P/VP pelo informe mensal da CVM (já baixado desde a F6), DY de 12 meses e rendimentos mês a mês pelos proventos da B3, liquidez pelo volume do COTAHIST; recebido (operações), anunciado (B3) e estimado (último rendimento × cotas, hipotético) separados. Vacância e emissões indisponíveis (aprovado).
  - **Renda fixa:** a **projeção pelo indexador é nova** (o app só tinha o saldo informado e o PU do Tesouro); é bruta, rotulada como calculada e para no último índice publicado. Os três valores (informado, projetado e de mercado) ficam lado a lado, sem escolher por você. A rentabilidade a.a. é a TIR com o valor da Carteira (ou a projeção, sem ele), e o "% do CDI" compara com os mesmos fluxos no CDI.
  - **Cripto e internacional:** em reais pela PTAX; no internacional, o retorno na moeda, o efeito do câmbio e o total separados, com o câmbio de custo médio das compras.
- Alternativas: projeção líquida de IR (a tabela regressiva depende de cada resgate; fica para os simuladores, F10); escolher automaticamente entre informado e projetado (esconderia a diferença, que é justamente o que a SPEC §12.2 pede para mostrar).
- Motivo: SPEC §12.1 a §12.4 e §21 (F8); regras 1, 2, 3 e 10 (`FORMULAS.md` §13).

### 2026-10-24 — D-58: Telas recalculam só quando os dados mudam (M-10)

- Decisão:
  - **Causa do piscar do Desempenho:** no Riverpod 3, um `FutureProvider` que recalcula por mudança de dependência fica em `AsyncLoading` (com o valor anterior guardado), e o `AsyncBody` trocava a tela inteira por um indicador de progresso até o fim do cálculo. Como o retrato da carteira era refeito a cada gravação nas tabelas `mkt_` (sem filtro), a evolução de 10 anos e o risco recalculavam em sequência durante a atualização e o histórico em segundo plano: a tela piscava e as abas voltavam ao início.
  - **Tela parada durante o recálculo:** `AsyncBody` (e o cartão do risco) mostram os dados anteriores enquanto recalculam; o indicador só aparece na primeira carga. O erro continua aparecendo.
  - **Retrato com chave de dados:** `PortfolioSnapshot.dataKey` (cadastros, operações, preços informados e os preços de mercado usados) e `holdingsKey` (sem os preços de mercado). O provedor do retrato descarta uma releitura com a mesma chave.
  - **Quem lê o mercado por conta própria** (evolução, renda passiva) observa só a `holdingsKey` e o tique de mercado; o tique (`marketTickProvider`, no máximo 1 a cada 3 s) só conta quando o conteúdo das tabelas de mercado mudou (registros e última coleta de cada uma, `MarketRepository.contentVersion`). Uma cotação nova recalcula uma vez; regravar o que já estava guardado não recalcula.
  - Corrigido junto: Sharpe e beta de "1 ano" ficavam indisponíveis no fim de semana (de sexta a sexta são 364 dias); o mínimo de 12 meses passou a 360 dias entre o primeiro e o último pregão.
- Alternativas: comparar os resultados depois de calcular (o custo é justamente o cálculo); um intervalo maior no tique (só espaça o piscar); `skipLoadingOnReload` tela a tela (cada tela nova repetiria o erro).
- Motivo: M-10 (`docs/MUDANCAS.md`); regra 9 (teste que conta os cálculos).

### 2026-10-24 — D-59: Uma definição de ganho e rótulos com a data real (M-12)

- Decisão:
  - **Ganho total = patrimônio − total aplicado + proventos recebidos** (igual ao resultado total do §10 de `FORMULAS.md`), no Painel, no título do gráfico em "Tudo" e na Carteira (linha de totais nova, "Carteira toda"). Calculado só com os ativos que têm valor (`PortfolioSnapshot.pricedPerformance`), como o patrimônio: com posição sem preço, os três ficam "parciais" e a tela diz isso (antes o Painel usava a evolução, sem os proventos).
  - **Gráfico:** em "Tudo", o título é o ganho total desde o início dos registros (o dia-base é antes da primeira operação; antes ele começava no fim do primeiro dia e deixava de fora o ganho da posição lançada pelo preço médio). Nos outros períodos, "ganho no período", com os aportes líquidos à parte ("não são ganho"). O total aplicado continua em degraus, com o degrau no meio entre o dia anterior e o do aporte (no último ponto ele parecia uma linha vertical na borda).
  - **Saldo inicial conta como aporte** na data informada (altera o M-04): é o mesmo dinheiro do total aplicado, e o Painel não pode dizer que "o saldo inicial não conta" mostrando ele.
  - **Datas reais:** períodos que começam antes dos registros dizem "desde <data da primeira operação>, início dos registros"; altas e baixas mostram a data do fechamento de referência.
  - **Índices ainda não publicados:** CDI e IPCA do período vão até o último dia publicado (com a data); sem nenhum dia publicado depois do dia-base, "indisponível" com o motivo, nunca 0%. A evolução passou a ler as séries mensais desde dois meses antes da primeira operação (o IPCA do mês anterior ficava de fora).
  - **TIR só com 30 dias** (período e Painel); antes, "indisponível" sem explicação.
  - **Todo "indisponível" tem motivo:** `UnavailableText` exige o texto e `StatCard` sem valor exige `unavailableReason`.
- Alternativas: ganho sem proventos (contradiz o resultado total e a renda passiva); excluir o saldo inicial também do total aplicado (o patrimônio ficaria todo como "ganho"); mostrar o CDI parcial sem a data (parece o período inteiro).
- Motivo: M-12 (`docs/MUDANCAS.md`); regras 1 e 10 (`FORMULAS.md` §3.1 e §3.4).

### 2026-10-24 — D-60: Painel único com abas, olho e Visão geral enxuta (M-11)

- Decisão:
  - **Desempenho sai do menu** (menu: Painel, Carteira, Renda passiva, Operações). O Painel ganha abas **Visão geral · Rentabilidade · Comparação · Risco**; as três últimas são as antigas abas do Desempenho, sem mudança de conteúdo (Benchmarks virou "Comparação"). Cada aba tem endereço (`/`, `/painel/rentabilidade`, `/painel/comparacao`, `/painel/risco`); `/desempenho` redireciona para a Rentabilidade. O período escolhido fica num provedor (`performanceSelectionProvider`) e vale nas três abas, como antes.
  - **Visão geral (estilo Nubank):** um número grande (patrimônio), a linha ganho total · hoje · total aplicado, três números pequenos (lucro realizado, proventos em 12 meses, TIR com o "no ano" embaixo), a evolução, distribuição | aportes, proventos | altas e baixas, vencimentos (quando há) e o câmbio no rodapé. Saem "Mais números" e "Maiores posições"; o custo das posições, o caixa, o não realizado e a data dos preços foram para o (i) do patrimônio. Títulos em forma de resposta, sem repetir valores do topo (aportes e proventos mostram a média mensal; a rosca mostra a contagem no centro); notas longas do gráfico no (i). Cabe em até 2 telas em 1280 × 800 (medido em teste com a Segoe UI e nos dados reais).
  - **Olho:** `Fmt.hideMoney` troca todo valor em dinheiro por "R$ ••••" (inclusive eixos e tooltips); percentuais e quantidades continuam. Preferência deste PC (`dev_settings.hide_values`, não vai no save: é privacidade da tela, não dado da carteira). Ao trocar, o app marca toda a árvore para redesenhar, sem perder o estado das telas. Na abertura, os valores ficam ocultos até a preferência ser lida (nunca aparece um valor que devia estar oculto). Campos de formulário não usam esse formato, então editar continua igual.
- Alternativas: manter o Desempenho e só enxugar o Painel (o usuário espera os assuntos no Painel); ocultar com um widget por número (cada tela nova teria de lembrar); sincronizar o olho no save (um PC compartilhado poderia querer diferente).
- Motivo: M-11 (`docs/MUDANCAS.md`); SPEC §8 e §16.

### 2026-11-04 — D-61: Criptomoedas no cadastro rápido e tipos de custódia (M-13; complementa D-42 e D-52)

- Causa do BTC sem cotação: o cadastro rápido gravava todo ativo com `market: B3`, e o cadastro completo, para onde ele mandava a cripto, abria com mercado B3 e não mudava ao escolher a classe Cripto. O BTC ficou como `market: B3`, `asset_class: crypto`. As fontes de cripto só atendem `CRYPTO`, as da B3 não conhecem o código, e `refreshQuotes` não avisa "sem fonte" para ativos da B3: a falha era silenciosa.
- Decisão:
  - **Reconhecimento:** código sem a forma da B3 (`Tickers.looksLikeB3`) vai primeiro às fontes de cripto; se elas não conhecem, vai às da B3. A Binance confirma o par contra o real (`exchangeInfo`) e a CoinGecko dá o nome. Moeda só na CoinGecko exige posição no ranking, porque há tokens sem valor com quase qualquer código. Offline, a classe Cripto pode ser escolhida à mão.
  - **Regra nova:** classe Cripto só nos mercados Cripto ou Manual (`RegistryService._checkAsset`). O cadastro completo muda o mercado ao escolher a classe.
  - **Cotação:** a Binance passa a ser fonte de cotação (`/api/v3/ticker/24hr`, sem chave, tipo intradiário), antes da CoinGecko, que continua como alternativa e atende moedas sem par em real. Essas ficam sem histórico diário.
  - **Histórico:** cripto ignora o ano inicial da B3 e pede desde 01/01/2017 (a Binance começa na listagem do par); vai até ontem, porque todo dia é dia de negociação.
  - **Valor total:** em cripto, "Informar valor total pago" vem ligado e pode ser desligado. O valor bruto exato é gravado em `grossAmount`, e o preço unitário calculado (12 casas) fica em `unitPrice`. Fórmula em `FORMULAS.md` §14.
  - **Quantidade:** até 8 casas em cripto; o campo recusa mais casas em vez de arredondar.
  - **Tipos de custódia:** `CustodyKind` não é gravado; sai do tipo da instituição e da conta, sem tabela nem migração. Autocustódia = instituição `other` + conta `crypto_wallet`. O tipo só é escolhido ao criar um custodiante; um existente não muda.
  - **Sugestões:** em cripto, exchanges e autocustódia vêm primeiro e a corretora de ações preenchida pelo app é trocada; o que o usuário digitou fica.
  - **Correção do ativo existente:** `RegistryService.fixCrypto` altera o mesmo ativo (mesmo id), sem tocar nas operações, e preserva o nome. O botão aparece em "Dados do ativo" quando `Asset.cryptoNeedsFix`.
  - **Relógio das telas:** `wallClockProvider` alimenta o retrato da carteira, os serviços de mercado e a tela Fontes de dados; os testes usam uma data fixa.
- Alternativas: corrigir o BTC por migração automática (mudaria dado do usuário sem ele ver); gravar o tipo de custódia em coluna nova (mudaria o schema sem necessidade); guardar só o preço unitário (o total deixaria de ser exato).
- Motivo: M-13 (`docs/MUDANCAS.md`); regras 1, 2, 6, 8 e 10.

### 2026-11-06 — D-63: TWR com compra a preço diferente do valor do dia (corrige D-51)

- Causa de um "No ano" de milhares por cento: o fluxo do dia entrava pelo custo e o patrimônio pelo valor de fim do dia, então a diferença entre os dois virava retorno do capital da véspera. Uma compra grande numa carteira pequena multiplicava o índice (uma compra de cripto muito abaixo do fechamento do dia, maior que o resto da carteira, multiplicou o índice mais de 15 vezes num dia). Na compra acima do mercado, o índice podia ficar negativo.
- Decisão: a diferença da compra (`WealthPoint.entryGain`) rende sobre o capital depois do aporte, como um subperíodo próprio (`FORMULAS.md` §3.2). Compra pelo fechamento não muda; venda não precisa de ajuste, porque o capital da véspera já inclui o ativo vendido.
- Alternativas: fluxo no início do dia (erra o caso normal: compra pelo fechamento num dia de alta daria +4,8% em vez de +10%); ignorar a diferença (o TWR esconderia um ganho que aparece no "Ganho total"); Modified Dietz diário (muda todos os resultados).
- Motivo: regra 10; pedido do usuário em 06/11/2026.

### 2026-11-10 — D-64: Sem atualização por dentro do app (M-14 cancelado); link fixo de download (M-15)

- Decisão do usuário: o M-14 (baixar, conferir a assinatura e instalar por dentro do app) foi cancelado. O projeto é simples e o usuário não quer gerenciar uma chave de assinatura. O commit `63654ee` foi desfeito com `git revert`; o ambiente `release` do GitHub foi apagado (não havia segredo de assinatura).
- Continua o modelo da SPEC §19: o app só **avisa** que há versão nova e abre a página da Release; o usuário baixa e instala por cima. A atualização automática da F15 fica como estava na SPEC, sem data.
- **Link fixo:** o workflow `Release` publica também `Patrion-instalador.exe`, cópia byte a byte do `Patrion-X.Y.Z-instalador.exe`, para que `releases/latest/download/Patrion-instalador.exe` (README) sempre baixe a versão estável mais recente (o `/latest` do GitHub ignora rascunhos e pré-lançamentos). A cópia fica fora do `SHA256SUMS.txt`, gerado pelo `build_release.ps1`; a soma dela é a da linha do nome com versão. O "About" do repositório aponta para `releases/latest`.
- Motivo: decisão do usuário em 10/11/2026; M-15 (`docs/MUDANCAS.md`).

### 2026-11-14 — D-65: Importação dos extratos da B3 (parte da F11)

- Decisão: importar os extratos da Área do Investidor da B3 em `.xlsx`: **Negociação**, **Movimentação** e **Posição** (SPEC §17.1). O mapeamento de cada tipo de lançamento foi aprovado pelo usuário em 14/11/2026. A importação genérica por CSV continua na F11.
- **Leitura do `.xlsx`:** leitor próprio (`infrastructure/imports/xlsx_reader.dart`) com `archive` (já usado) e `xml` 7.1.0 (MIT, de Lukas Renggli, mantido; já era dependência indireta e passou a direta). Ele só lê o texto das células, sem fórmulas nem estilos. Alternativas: `excel` 4.0.6 (última versão de 08/2024, D-04) e Syncfusion XLSIO (licença comercial). A escolha do pacote para **gerar** XLSX continua na F13 (D-04).
- **Números:** viram `Decimal` a partir do texto gravado no arquivo, sem ponto flutuante. Resíduos do Excel (`25.629999999999999`) são arredondados em 10 casas, que é bem mais do que a B3 usa. Aceita também o formato brasileiro (`R$ 1.234,56`). Datas: `dd/mm/aaaa`, ISO ou número de série do Excel.
- **Prévia antes de gravar:** a prévia (`domain/imports/b3_import_plan.dart`) é uma função pura, refeita a cada escolha. Nada é gravado sem confirmação. Antes de gravar, o app faz um backup automático (`pre-importacao-b3`) e grava tudo numa transação; se alguma posição ficar negativa, nada é gravado.
- **Duplicatas:** um lançamento é duplicado quando há uma operação igual em custodiante, ativo, tipo, data, quantidade e valor (nos proventos, sem a quantidade; nos desdobramentos, sem a proporção). A comparação é por contagem: três compras iguais no mesmo dia continuam sendo três. Linhas repetidas em dois arquivos do mesmo tipo (períodos que se sobrepõem) contam uma vez.
- **Custodiantes:** o nome da instituição é comparado sem acentos e sem palavras genéricas ("CCTVM", "S/A", "Corretora de Valores", "Investimentos"…). Se não houver correspondência, a prévia propõe criar o custodiante com o nome do extrato, e o usuário pode associar a um já cadastrado.
- **Ativos novos:** criados com os dados da consulta do cadastro rápido (M-01). Só o código vai para as fontes externas (regra 8). Sem resposta, a classe sai da aba da Posição ("Acoes", "Fundo de Investimento", "ETF", "BDR") ou do final do código (11 = FII, 32 a 39 = BDR, o resto = ação) e fica marcada como estimada.
- **Compras sem custos:** o extrato de Negociação não traz corretagem nem emolumentos. A prévia avisa que o preço médio pode ficar um pouco abaixo do da corretora.
- **JCP:** a Movimentação traz o valor líquido. Ele é gravado como valor do provento, com uma nota, porque o bruto não vem no extrato.
- **Eventos** (desdobro, grupamento e bonificação): a proporção vem da posição antes do evento (`FORMULAS.md` §15). Sem posição conhecida antes do evento, ele não é importado e a prévia mostra o motivo. Com o extrato de Posição, se a quantidade final do ativo não bater, o histórico está incompleto e os eventos daquele ativo também ficam de fora (pedido do usuário).
- **Posição e saldo inicial:** onde a Posição tem mais cotas do que os lançamentos explicam (compras antes do período do extrato), a prévia propõe um **saldo inicial** com a diferença, na data do primeiro lançamento importado do ativo. O preço médio é informado pelo usuário: o app não inventa preço (regra 1). Quando o saldo substitui um saldo antigo, o preço deste preenche o campo.
- **Saldo inicial já registrado** (cadastro rápido): quando o histórico importado começa antes dele, a prévia oferece substituí-lo (exclusão lógica). A opção vem marcada quando a quantidade depois da importação bate com a de hoje (ou, com a Posição, quando a Posição bate com a de hoje).
- **Ordem no mesmo dia:** saldo inicial, compras, transferências, eventos, proventos e, por último, vendas. Os ids passaram a ser **monotônicos** (`IdGenerator`): dois ids no mesmo milissegundo ganham instantes crescentes. Isso garante que a carteira processe as operações do dia na ordem gravada (`Operation.chronological`). A identidade e a sincronização não mudam (D-10).
- **Não importados, com o motivo:** opções e outros mercados, Tesouro Direto e renda fixa (sem código de negociação), liquidações (já vêm da Negociação), frações e leilão de frações, direitos e subscrições, empréstimo (aluguel), incorporação, cisão, transferências sem as duas pontas e tipos desconhecidos.
- **Privacidade:** os arquivos são lidos só no computador e não são copiados. Os testes usam planilhas fictícias geradas no próprio teste (`test/helpers/xlsx_builder.dart`). Nenhum valor vai para o log.
- **Formato:** os nomes de colunas e tipos são os do leiaute público da Área do Investidor. Ainda não foram conferidos com arquivos reais do usuário; se algum nome for diferente, o arquivo aparece como "não reconhecido" ou o lançamento cai em "tipo não reconhecido", sem gravar nada errado.

### 2026-11-20 — D-66: Carteiras hipotéticas e backtest (F9)

- Decisão: implementar a F9 (SPEC §13.1 a §13.6 e §13.9 a §13.11) com o escopo da SPEC, sem redução. O motor (`domain/hypothetical/backtest.dart`) é puro e determinístico, sem `double`, e roda num isolate. As fórmulas estão em `FORMULAS.md` §16.
- **Banco:** schema 5, com a tabela nova `hypo_runs`. A migração 4 → 5 só cria a tabela e os índices, então é compatível; o backup anterior à migração continua automático. A coluna `series_json` planejada em `BANCO.md` §5 **não foi criada**: a série diária é recalculada dos parâmetros e dos dados `mkt_` guardados (offline e reprodutível), e assim o save não carrega séries longas. As tabelas `hypo_portfolios`, `hypo_holdings` e `hypo_cashflow_rules` (schema 3) passaram a ser usadas sem mudança de colunas. O código `amount` foi acrescentado aos valores de `composition_mode`, ao lado de `weight` e `quantity`; é texto e não precisa de migração. `archived_at` guarda o instante do arquivamento.
- **Dados:** usa só o que já está guardado: fechamentos (`mkt_prices`, tipo `close`), proventos e eventos (`mkt_corporate_events`), PTAX, IPCA e índices. Nada é baixado durante a simulação. Incluir um ativo novo no catálogo (pelo código, sem operação) dispara o histórico em segundo plano pelas fontes de sempre (M-08). O motor só recebe dados até o fim do período, então dados posteriores nem chegam a ele.
- **Calendário:** os pregões com fechamento de algum ativo, a partir do primeiro dia em que todos os ativos (e o câmbio das moedas) têm dado. Se o início pedido é anterior, a simulação começa depois, com aviso. Num pregão sem fechamento, o ativo vale pelo último fechamento. Lacunas de mais de 10 dias e ativos sem fechamento até o fim (deslistados ou sem dados) viram aviso; nada é preenchido inventando valores.
- **Execução (sem look-ahead):** tudo o que acontece no dia `t` usa só dados até `t` e é executado no fechamento de `t`, na ordem: eventos com data ex no dia, variação de mercado, pagamentos de proventos, aportes e saques agendados, e rebalanceamento. Um teste garante que mudar o preço de `t2` não muda nenhuma decisão de `t1` (`CASOS_DE_TESTE.md` §8).
- **Eventos:** preços brutos com eventos aplicados à quantidade. Desdobramento, grupamento e bonificação multiplicam a quantidade na data ex. Sem frações permitidas, a sobra é vendida no fechamento sem custo, como no leilão de sobras. Proventos em dinheiro (dividendo, JCP, rendimento, amortização e outros) ficam **a receber** na data ex, quando o preço cai, e entram no caixa no pagamento (sem data de pagamento, na data ex). Eventos `suspect` **não são aplicados** e viram aviso, como já era a regra (D-48 e `FONTES_DE_DADOS.md` §1). Saltos de preço sem evento também viram aviso, sem correção.
- **Proventos:** reinvestidos no mesmo ativo no pagamento, ou retirados da carteira, que é um fluxo de saída que conta no retorno. JCP com o IR das premissas (15% por padrão). IR sobre vendas não é calculado; isso fica dito na metodologia. Custos: % do valor e valor fixo por compra ou venda.
- **Composição:** por percentual (ativos + caixa = 100%), por valor ou por quantidade (o que sobra do capital fica em caixa). Por valor ou quantidade, os pesos da compra inicial viram os pesos-alvo. Sem frações, ações e fundos vão em unidades inteiras e cripto com até 8 casas. O caixa não rende.
- **Rebalanceamento:** periódico (no primeiro pregão de cada mês, trimestre, semestre ou ano) ou por banda (quando algum ativo se afasta do alvo mais que a banda, em p.p.). Vende o que passou do alvo e compra o que falta com o caixa acima do caixa-alvo, e os custos entram na conta. Aportes compram nos pesos-alvo. Saques saem do caixa e, se faltar, vendem na proporção do valor; um saque maior que o patrimônio é limitado, com aviso.
- **Aportes reajustados pelo IPCA:** o IPCA de um mês conta a partir do dia 15 do mês seguinte. O IBGE publica por volta do dia 10, então usar o dia 15 evita look-ahead.
- **Moeda-base** BRL ou USD, com conversão pela PTAX do dia (a última até a data). Os índices são convertidos para a moeda-base.
- **Saídas:** patrimônio e dinheiro aplicado, TWR (retorno total), retorno só de preço, TWR anualizado, CAGR, TIR (MWR), volatilidade, queda máxima, decomposição (fluxos, valorização, câmbio, proventos e custos), resultado por ativo, alocação ao longo do tempo, negociações teóricas (nunca ordens reais), índices em base 100 e avisos.
- **Reprodutibilidade:** cada execução grava os parâmetros completos (com o código de cada ativo), a identificação dos dados (fontes, primeira e última data, contagem e coleta mais recente de cada série), as versões do app e do motor (`backtest-1`), o resumo e o SHA-256 de todos os pontos e negociações. "Refazer e conferir" recalcula e diz se o resultado é idêntico e se os dados mudaram.
- **Comparação:** duas ou mais carteiras rodadas com o mesmo período pedido e comparadas no período em comum pelo TWR, que não depende do capital nem dos fluxos. A tela aponta quando as carteiras diferem em capital, moeda, fluxos ou rebalanceamento.
- **Separação (regra 4):** os serviços e repositórios ficam em `application/hypothetical` e `data/repositories/hypo_repositories.dart`. Eles leem o catálogo e os dados de mercado e só escrevem em `hypo_`. O teste de arquitetura continua impedindo que a carteira real mencione as tabelas hipotéticas, e um teste confere que executar um backtest não muda nenhuma linha das tabelas reais. Um ativo usado numa carteira hipotética não pode ser excluído do catálogo. Telas e gráficos levam a faixa "Simulação hipotética" e a cor das simulações. A "exportação separada" de §13.9 é a do save (`data/hypo_*.jsonl`); relatórios ficam na F13.
- Alternativas descartadas: preço ajustado no lugar de eventos na quantidade, porque esconde as quantidades teóricas e mistura o retorno de preço com o total; guardar a série diária em `hypo_runs`, porque é grande e recalculável; caixa rendendo CDI, que fica para a F10 (premissas de projeção).

### 2026-11-28 — D-67: Projeções e simuladores (F10)

- Decisão: implementar a F10 (SPEC §13.7 e §14) sem redução de escopo. Motores puros em `domain/projection/projection.dart` e `domain/simulators/` (juros compostos, aposentadoria, metas, comparador e séries uniformes), sem `double`. Fórmulas em `FORMULAS.md` §17 e §18.
- **Sem mudança de schema.** As premissas dos cenários de projeção ficam em `hypo_scenarios` (schema 3), com o `portfolio_id` da carteira e `kind` `pessimistic`, `base`, `optimistic` ou `custom`. As premissas guardadas dos simuladores ficam na mesma tabela, com `portfolio_id` nulo, `kind` `custom` e `assumptions_json` = `{"simulator": "<código>", "values": {...}}` (os textos dos campos). Duplicar uma carteira copia os cenários; excluir a carteira exclui os cenários (tombstone).
- **Os resultados não vão para `hypo_runs`.** A projeção não usa dado de mercado: o resultado sai inteiro das premissas guardadas e da carteira, então é reproduzível sem guardar a execução. Além disso, a 1.6.0 (que pode estar no outro computador) lê toda linha de `hypo_runs` como backtest, e uma linha de projeção chegando pelo save quebraria a aba Execuções dela. A 1.6.0 não lê `hypo_scenarios`.
- **Pesos da projeção:** os da composição por percentual; por valor ou por quantidade, os da compra inicial na data de início da carteira (como no backtest, D-66), para a projeção não mudar com a cotação do dia.
- **Premissas de exemplo:** pessimista, base e otimista abrem com valores redondos (por exemplo, ações BR a 4%, 11% e 16% a.a., inflação de 6%, 4,5% e 3,5%, IR de 15% e o custo por operação da carteira), só para a tela não abrir vazia. Elas não vêm de dados de mercado nem são previsão (regras 1 e 3): a tela mostra "Premissas iniciais de exemplo, não são previsão" até o usuário guardar.
- **Referências guardadas (regra 2):** o último CDI diário guardado, anualizado em 252 dias úteis, e o IPCA acumulado nos 12 últimos meses guardados (só com os 12 meses seguidos) aparecem ao lado dos campos, com a data de referência; a fonte e a coleta ficam no tooltip. Só entram na conta quando o usuário clica em "Usar". Sem dado, aparece "indisponível".
- **Simplificações documentadas:**
  - Passos mensais, com a taxa equivalente.
  - IR estimado só no resgate total, no fim, sobre o ganho acima do custo de aquisição (o custo sai na proporção dos saques). O IR das vendas do rebalanceamento e dos proventos, o IOF, o come-cotas e a isenção de R$ 20 mil em vendas de ações não são calculados.
  - O custo do rebalanceamento é o custo por operação sobre o giro.
  - A aposentadoria é toda em dinheiro de hoje, com retornos reais, para não depender de uma inflação projetada.
  - No comparador, o percentual do CDI incide sobre a taxa diária (base 252), e a alíquota regressiva usa os dias corridos do prazo a partir de hoje.
- **Telas:** aba Projeção na página da carteira hipotética e aba Simuladores na tela Simulações (sem item novo no menu). Todas têm a faixa de simulação, o selo "HIPOTÉTICO" e a cor das simulações. A faixa da página da carteira passou a falar do backtest e da projeção.
- Alternativas descartadas: Monte Carlo e faixas de probabilidade (SPEC §13.8, F14); preencher os retornos com o histórico dos ativos, porque viraria uma previsão disfarçada; guardar cada projeção em `hypo_runs` (motivo acima).

### 2026-12-05 — D-68: Ordem das operações no mesmo dia e day trade (REVISAO I-2)

- Decisão: no mesmo dia, as operações seguem o grupo do tipo (`OperationType.sameDayRank`): eventos em ações (bonificação, desdobramento e grupamento), entradas, saída e entrada de transferência, proventos e custos, vendas e vencimento. Só dentro do grupo vale a ordem de criação (id). O motor de posições e a prévia da importação da B3 usam a mesma ordem. Regras em `FORMULAS.md` §1.1.
- **Eventos em ações primeiro (ajuste de 05/12/2026, antes da 1.7.1).** Quem compra na data ex não tem direito ao evento, e quem vende na data ex já vende ações novas. A fonte de eventos da B3 traz a data com (`lastDatePrior`); o app calcula a data ex (dia útil seguinte) e é com ela que os eventos pendentes são lançados. A Movimentação da B3 traz a data do crédito ou débito, na data ex ou depois. Nos dois casos o evento vale antes das operações do seu dia, ou seja, sobre a posição do fim da data com. O campo de data do editor se chama "Data ex" nesses tipos. A primeira versão desta decisão punha os eventos depois das compras do dia, como a importação gravava desde a 1.5.0; isso desdobrava a compra feita na data ex.
- Efeito em dados já gravados: um evento importado da B3 numa data com compra do mesmo ativo e conta tinha a proporção calculada com essa compra incluída; com a nova ordem, a quantidade final desse ativo muda. É raro (compra no dia exato do crédito); se acontecer, o ativo deixa de bater com a Posição da B3 e a proporção do evento deve ser corrigida no editor (ou o evento reimportado). Sem migração automática.
- **Day trade** (compra e venda do mesmo ativo, na mesma conta, no mesmo dia) é apurado pelos preços médios do dia e não passa pelo estoque (`FORMULAS.md` §1.5). O resultado continua no lucro realizado e fica separado em `Position.dayTradePnl` e `PortfolioState.dayTrades`. Não há tela nova: é a base da apuração do IR (N-2).
- Sem mudança de schema. As posições são recalculadas, então a nova ordem vale para todo o histórico na próxima abertura.
- Alternativas descartadas: casar venda a venda na ordem de digitação (o resultado do day trade dependeria da ordem das vendas); eventos depois das compras do dia (desdobraria a compra feita na data ex, que já é em ações novas); apuração por CPF agora (fica em I-3).

### 2026-12-05 — D-69: Eventos em ações pendentes (REVISAO I-4)

- Decisão: desdobramentos, grupamentos e bonificações já guardados da B3 (`market_events`) que não aparecem nas operações viram **sugestões** no Painel e na página do ativo, como os proventos pagos não registrados. Regras em `FORMULAS.md` §12.1. Nada é lançado sozinho: "Lançar" abre o editor de operações com o tipo, a conta, a data, a proporção (ou a quantidade da bonificação) e a nota preenchidos, e só grava ao salvar.
- **Data da operação = data ex.** É quando a quantidade muda no pregão e o fechamento bruto salta. Lançar na data-com faria o patrimônio dobrar por um dia num desdobramento.
- **Já lançado** pela nota com a data-com ou por uma operação do mesmo tipo entre a data-com e 45 dias depois da data ex. A importação da Movimentação grava o evento na data do crédito, que vem alguns dias depois da data ex.
- **Bonificação**: só as ações inteiras; a fração e o custo atribuído ficam com o usuário (a B3 não publica o custo na fonte usada). O mesmo vale para a fração do grupamento, que a tela avisa.
- O editor de operações ganhou um modelo (`template`) para operações novas preenchidas; a edição de operações existentes não mudou. Sem mudança de schema.
- Alternativas descartadas: lançar automaticamente (contraria o pedido e a regra de confirmar o que muda a carteira real); alerta por salto na série não ajustada (fica para depois; os eventos guardados já cobrem os casos com fonte).

### 2026-12-06 — D-70: Apuração por CPF ao lado da visão por corretora (REVISAO I-3)

- Decisão: o motor de posições ganhou o parâmetro `PositionScope`. Por corretora (padrão) nada muda. Por CPF, as classes de renda variável e cripto têm um único estoque por ativo, somando as contas, e o lucro realizado sai do preço médio único, como a Receita exige. Renda fixa, Tesouro, produtos bancários e caixa continuam por conta. Regras em `FORMULAS.md` §1.6.
- **Day trade por corretora.** A IN RFB 1.585/2015 (art. 65, § 1º) define day trade como operações iniciadas e encerradas no mesmo dia, com o mesmo ativo, "em uma mesma instituição intermediadora". O casamento continua por conta; a visão por CPF soma os resultados de todas. Conferir a regra do ano-base antes do relatório do IR (N-1, N-2).
- **Onde aparece:** aba **Realizado** no Painel, com "Por CPF (IR)" (padrão) e "Por corretora", o ano, os totais (operações comuns e day trade), e as tabelas por mês, por ativo (com o preço médio do CPF) e, na visão por corretora, por conta. Na página do ativo, o preço médio e o lucro realizado por CPF aparecem na nota dos cartões quando diferem da soma por corretora. A Carteira e o Painel continuam por corretora.
- Cada resultado realizado vira um `Realization` (`PortfolioState.realizations`), base das duas visões e da apuração futura (N-2). Dados derivados, nada é gravado; sem mudança de schema.
- Alternativas descartadas: trocar a Carteira inteira para o preço médio por CPF (o usuário quer as duas visões, e a da corretora é a que bate com o extrato de cada uma); tratar como uma só conta também o day trade (contraria a definição da Receita); calcular alíquotas, isenção e compensação agora (é a N-2).

### 2026-12-06 — D-71: Desempenho com milhares de lançamentos (REVISAO I-7)

- **Motor incremental.** `PortfolioEngine` ordena as operações uma vez e avança dia a dia; `PortfolioCalculator.compute` passou a usá-lo, com o mesmo resultado. A evolução patrimonial e os proventos sugeridos fazem uma única passada, em vez de recalcular a carteira desde o início em cada dia com operação ou data-com. O teste de 10 anos (6.492 operações, 20 ativos, 3 contas, 2.610 dias úteis de fechamentos) confere o estado incremental contra o recálculo completo em 28 datas.
- **XIRR:** fluxos da mesma data somados antes de resolver, e o desconto de cada fluxo como `v^dias`, com `v = (1+r)^(−1/365)` (uma exponencial por avaliação, não uma por fluxo). Mesmos resultados nos casos de referência.
- **Isolates** (`Isolate.run`, como a evolução e o risco já faziam): o retrato da carteira (`PortfolioQuery`, que já devolve a TIR de cada moeda e o livro por CPF calculados, `PortfolioSnapshot.warmUp`), os proventos sugeridos (`PassiveIncomeService`) e, no save, a geração, a leitura e o plano da mesclagem (`SaveService`). Os ids novos do plano (apelidos de cadastros unificados) saem do mesmo gerador UUID v7, no isolate. A geração do save não decodifica mais o arquivo inteiro só para ler o manifesto (`InvsaveCodec.encodeWithManifest`). As funções enviadas ao isolate são montadas em métodos estáticos, só com dados, para não levar o banco junto. Os testes de tela desligam os isolates (relógio falso), como antes; `test/application/isolates_test.dart` roda os três com isolate.
- **Operações:** a tabela é paginada (100 por página, com "anterior" e "próxima") e a busca espera 200 ms depois da última tecla (M-21). A lista filtrada só é refeita quando o filtro, a ordem ou as operações mudam. Paginação em vez de lista virtualizada: a `DataTable` mantém a ordenação e o visual atuais, e 100 linhas montam rápido.
- **Medido neste PC** (teste `test/performance/large_portfolio_test.dart`, 06/12/2026): evolução patrimonial de 10 anos em 0,3 a 0,6 s (o recálculo antigo, por amostragem, levaria cerca de 46 s só nas posições); XIRR de 2,6 mil datas de 1,6 s para 0,26 s; retrato com as seis TIRs em cerca de 1,7 s, fora da tela; proventos de 10 anos em 0,2 s. O teste tem limites folgados para pegar a volta de uma conta quadrática.
- Alternativas descartadas: guardar posições calculadas no banco (são dados derivados; o motor incremental já resolve); `TableView` de `two_dimensional_scrollables` (dependência nova para um ganho pequeno sobre a paginação).

### 2026-12-06 — D-72: Pasta de dados copiada para outro PC (REVISAO I-5)

- Decisão: o banco guarda a impressão do computador dono dele, o SHA-256 de `MachineGuid|nome do computador` (`WindowsMachineFingerprint`, lido com `reg query` na visão de 64 bits), na chave `device.machine` de `dev_settings`. Ao abrir, se a impressão guardada for de outro computador, o `device_id` é trocado por um novo e o último HLC é mantido (só o dispositivo muda), como a restauração já faz. Só o hash fica guardado, e só localmente: `dev_settings` não vai no save nem em requisições.
- **Sem mudança de schema:** `dev_settings` já existe e não é sincronizável, então um save desta versão continua sendo lido pela 1.7.1.
- **Casos:** banco de versão anterior (sem impressão) grava a atual e mantém o id; impressão ilegível (sem `reg.exe`, erro) não compara nada; restaurar um backup grava a impressão deste PC (o banco restaurado pode ter a de outro); renomear o computador troca o id, o que é inofensivo.
- Limitação: se a pasta foi copiada **antes** desta versão, cada PC grava a própria impressão na primeira abertura com ela e o id repetido continua (não há como saber qual era o original). Nesse caso, a correção é, no segundo PC, apagar a pasta de dados e importar um save do primeiro. Documentado em `SINCRONIZACAO.md`.
- Alternativas descartadas: coluna nova em `dev_identity` (mudança de schema que faria a 1.7.1 recusar os saves desta versão); só o nome do computador (dois PCs podem ter o mesmo nome); só o `MachineGuid` (imagens clonadas do Windows repetem o GUID; o nome ajuda a separar).

### 2026-12-06 — D-73: Ativo com classe diferente nos dois PCs (REVISAO I-6)

- Decisão: nos mercados com ticker (B3, NYSE, NASDAQ, OTC e cripto), a chave natural do ativo passa a ser `símbolo|mercado`, no cadastro e na mesclagem do save (`Asset.keyOf`). A classe vira um dado comum: na unificação, se o registro absorvido foi alterado por último (maior HLC), os dados dele, inclusive a classe, passam para o que ficou, como já acontecia com os outros campos. No mercado manual e no Tesouro, a classe continua na chave (o "código" ali é um nome livre).
- **Cadastro:** o mesmo ticker no mesmo mercado com outra classe é recusado, com a orientação de editar a classe do ativo existente.
- **Compatibilidade entre versões:** não muda o schema. A unificação grava linhas comuns (tombstone no absorvido, alias em `asset_aliases`, referências remapeadas e o canônico com os dados mais recentes), que a 1.7.1 lê normalmente. Um save da 1.7.1 com o mesmo ticker em duas classes é unificado ao ser importado aqui (teste). Duplicatas que já existam num banco só são unificadas na próxima importação de um save, e aparecem na prévia como unificações.
- Alternativas descartadas: manter a classe na chave e só avisar (a posição e as cotações continuariam em dobro); unificar no próprio banco ao abrir (mudaria dados sem prévia nem backup).

### 2026-12-07 — D-74: Imposto de Renda, parte A (declaração anual)

- Decisão: tela **Imposto (IR)** com Bens e Direitos em 31/12, rendimentos por fonte pagadora, lucro isento de ações e renda variável por mês, a partir da apuração por CPF (D-70). Aviso fixo: "Confira com o informe da corretora e com a Receita". Fórmulas em FORMULAS §19.
- **Tabela de regras por ano:** `lib/domain/tax/irpf_rules.dart` (`IrpfRules`), um único arquivo com códigos, limites e alíquotas, e a fonte e a data de cada ano. Ano novo: copiar o bloco, conferir cada valor e registrar aqui.
- **Fontes conferidas em 07/12/2026:**
  - Programa **IRPF2026 v1.5** da Receita (ZIP oficial de `downloadirpf.receita.fazenda.gov.br`, só lido, sem executar): tabelas `tipoBens.xml` (vigência 05/03/2026), `tipoRendIsento.xml` e `tipoRendTributExclusiva.xml`, e a Ajuda do programa (`AjudaIRPF.pdf`). Daí vêm os grupos e códigos (03.01 ações; 04.01 poupança; 04.02 títulos tributados; 04.03 títulos isentos; 04.04 BDRs e outros ativos em bolsa; 07.03 FII; 07.06 ETF; 07.08 ETF de renda fixa; 07.99 fundos no exterior; 08.01, 08.02, 08.03, 08.10 e 08.99 cripto), quais códigos pedem CNPJ (da emissora, do fundo ou da instituição), o limite de obrigatoriedade (R$ 1.000 para ações e aplicações; R$ 5.000 para cripto; saldo acima de R$ 140) e as linhas de rendimentos: isentos 09 (lucros e dividendos), 20 (ganhos em ações até R$ 20.000 no mês) e 99 (outros, onde vão os rendimentos de FII e Fiagro, informados pelo bem 07.02 ou 07.03); exclusiva 10 (JCP). A tabela XML de isentos ainda lista 26 "Outros", mas a Ajuda de 2026 usa a linha 99: segui a Ajuda.
  - Receita, **"Perguntas e Respostas IRPF 2026"** v1.00 (23/04/2026): perguntas 320 (JCP, exclusiva na fonte, 15% até 2025), 473 (cripto), 704 a 715 (ganho líquido, day trade por instituição intermediadora, alíquotas de 15% e 20%, IRRF de 0,005% e 1%, isenção de ações até R$ 20.000 no mês sem day trade nem ETF, compensação de perdas por espécie), 719 e 720 (custo médio único entre corretoras), 730 (DARF 6015 até o último dia útil do mês seguinte), 738 (rendimentos de FII isentos) e 745 (data do pregão para o limite).
  - **Lei 15.270/2025** (Planalto): retenção de 10% sobre o **total** de lucros e dividendos pagos por uma mesma empresa à mesma pessoa física acima de R$ 50.000 no mês, a partir de janeiro de 2026 (art. 6º-A da Lei 9.250/1995), com transição para lucros até 2025 aprovados até 31/12/2025; IRPFM a partir do exercício 2027 para renda anual acima de R$ 600.000 (dividendos entram na base; FII com as condições legais fica fora). **LC 224/2025**, art. 8º: IRRF do JCP de 17,5% a partir de 01/01/2026 (art. 14, III). A **MP 1.303/2025** perdeu a validade em 08/10/2025, então a isenção de R$ 20.000 e as alíquotas de bolsa continuam para 2026.
- **2026 (declaração de 2027):** o programa ainda não saiu; os códigos são os de 2025, `confirmed: false`, e a tela mostra o aviso e as mudanças de lei acima. Atualizar quando a Receita publicar o IRPF2027.
- **Limite de R$ 20.000 e day trade:** a soma das vendas de ações do mês inclui as de day trade (critério conservador; a Receita diz que a isenção não se aplica ao day trade, mas não deixa explícito se essas vendas contam para o limite). O lucro isento é só o das operações comuns. A conferir com o contador; revisitar na parte B.
- **CNPJs:** informados pelo usuário e guardados em `shared_settings` (chave `tax.cnpjs`), por chave natural do ativo (`símbolo|mercado`) e da instituição (nome normalizado), para valerem nos dois PCs mesmo antes da mesclagem unificar ids. **Sem mudança de schema**; versões anteriores ignoram a chave. Validação dos dígitos com o CNPJ alfanumérico (IN RFB 2.229/2024: valor do caractere = código ASCII − 48, mesmos pesos), conferida com o exemplo da Receita 12.ABC.345/01DE-35.
- **Exportação:** CSV em UTF-8 com BOM e ponto e vírgula (Excel em pt-BR), sem pacote novo; PDF com o pacote `pdf` 3.13.1 (Apache-2.0), já aprovado na D-02 para relatórios e trazido agora. Dependências indiretas novas: `barcode` (Apache-2.0), `bidi`, `image` e `path_parsing` (MIT) e `qr` (BSD-3). A fonte Helvetica padrão cobre o Latin-1 (acentos); travessões e símbolos fora dele são trocados. O `printing` (visualizar e imprimir) continua fora: o PDF é salvo pelo diálogo de arquivo.
- **Limitações:** valores em moeda estrangeira não são convertidos para reais; caixa e saldo em conta não entram nos bens; BDR, ETF, exterior e juros não são classificados nos rendimentos; JCP declarado e não pago (99.07) e bonificações (linha 18) não são tratados; o ano só pode ser 2025 ou 2026.
- Alternativas descartadas: colunas de CNPJ em `assets` e `institutions` (mudança de schema que exigiria migração e a 1.8.0 no outro PC); buscar CNPJs em serviço externo (enviaria a lista de ativos, regra 8); códigos "de memória" ou de blogs (divergiam entre si para FII e ETF).

### 2026-12-07 — D-75: Bens no exterior convertidos pela PTAX (ajuste 1 da parte A do IR)

- Decisão: as operações dos ativos em moeda estrangeira são convertidas para reais pela **PTAX de fechamento de venda do Banco Central na data de cada fato** (compra, venda, provento) e passam pelo mesmo motor por CPF. Assim o custo em 31/12, o ganho na venda (com a variação cambial sobre o principal) e os proventos saem em reais. A tela e as exportações mostram também o valor na moeda original.
- **Fontes (consultadas em 07/12/2026):** "Perguntas e Respostas IRPF 2026", pergunta 474 ("Para a conversão em reais deve ser utilizada a cotação de fechamento da moeda estrangeira divulgada para venda pelo Banco Central do Brasil – BCB, para a data do fato gerador (aquisição)"), 171 (regra geral a partir de 2024) e 479; Lei 14.754/2023, art. 15 (cotação de fechamento para venda na data do fato gerador) e art. 4º, § 2º (imposto pago no exterior pela cotação **de compra** do dia do pagamento), texto do Planalto.
- **Imposto retido no exterior** (campo `taxes` de um provento em moeda estrangeira): convertido pela PTAX de compra do dia, conforme o art. 4º, § 2º.
- **Dia sem PTAX** (fim de semana, feriado): vale a PTAX do último dia anterior com cotação, até 7 dias corridos antes, e a discriminação mostra a data usada. É a prática do boletim de fechamento, mas a Receita não detalha o caso: a conferir.
- **Sem a PTAX de alguma data**, o ativo inteiro fica na moeda original, com aviso, e a tela oferece "Baixar PTAX". Só a moeda e o período vão ao Banco Central (regra 8). Só a PTAX do BCB serve: a referência do BCE, guardada para outras telas, não é usada.
- **Cripto em exchange no exterior** (instituição com país diferente de BR) passa a ser bem no exterior, conforme a pergunta 473. Na autocustódia vale a residência do contribuinte (Brasil).
- Rendimentos de ativos do exterior saem dos "sem classificação" e vão para a seção "Exterior (Lei 14.754/2023)", que alimenta a apuração anual da parte B.
- Alternativa descartada: converter o custo médio em US$ pela PTAX de 31/12. Contraria a pergunta 474 e esconderia a variação cambial na venda.

### 2026-12-08 — D-76: Tipo de ETF no cadastro do ativo (ajuste 2 da parte A do IR)

- Decisão: o cadastro do ativo ganha o campo **"Tipo de ETF"** (renda variável ou renda fixa), visível quando a classe é ETF da B3. Ativo novo começa como renda variável. ETF de renda variável vai para o código **07.06** e ETF de renda fixa para o **07.08** da ficha Bens e Direitos. O aviso genérico saiu; fica só um aviso específico nos ETFs antigos sem o tipo informado, considerados de renda variável.
- **Código 07.09:** não existe na tabela do programa IRPF2026 v1.5 (`tipoBens.xml`, grupo 07: 01, 02, 03, 04, 06, 07, 08, 10, 12, 13 e 99). O ETF de ações está no 07.06 ("... ETF - Entidade de investimento - Lei 14.754/2023"). Usei 07.06; se o programa de 2027 mudar o código, basta trocar em `IrpfRules`.
- **Renda fixa:** o ganho do ETF de renda fixa é tributado na fonte, como aplicação de renda fixa (Perguntas e Respostas IRPF 2026, pergunta 736, item 2; Lei 13.043/2014, art. 2º). Por isso ele sai do resumo da renda variável e da apuração mensal.
- **Onde fica:** em `shared_settings` (chave `tax.etf_kinds`, pela chave natural do ativo), como os CNPJs (D-74). Não muda o schema, e o outro PC na 1.8.0 continua lendo o save. A 1.8.0 ignora a chave e não mostra o campo.
- Alternativa descartada: coluna nova em `assets`. Seria uma mudança de schema, e uma edição do ativo na 1.8.0 apagaria o tipo na mesclagem.

### 2026-12-08 — D-77: Configurações do IR (ajuste 3 da parte A)

- Decisão: o critério "vendas de day trade contam no limite de R$ 20 mil" (D-74) virou uma opção em **Configurações do IR** (engrenagem na tela Imposto), **ligada por padrão**, com uma explicação curta. Desligada, o limite soma só as vendas das operações comuns de ações. O lucro isento continua sendo só o das operações comuns.
- As configurações ficam em `shared_settings`, chave `tax.settings` (JSON), e vão no save. Não muda o schema. A mesma chave guarda os prejuízos de antes do app, usados na parte B (D-78).

### 2026-12-08 — D-78: IR parte B, apuração mensal, DARF e exterior

- Decisão: apuração mensal em três grupos com prejuízos próprios: operações comuns (ações, ETF de renda variável e BDR, a 15%), day trade (20%) e FII e Fiagro (20%, comum e day trade juntos, como no demonstrativo próprio do programa). Mais a cripto no Brasil (ganho de capital, DARF 4600) e o exterior (Lei 14.754/2023, ajuste anual a 15%). Fórmulas em FORMULAS §20.
- **Fontes (consultadas entre 07 e 08/12/2026):**
  - "Perguntas e Respostas IRPF 2026": 473 e 653 (cripto, isenção de R$ 35.000 para o conjunto alienado no Brasil ou no exterior, DARF 4600, exterior pela Lei 14.754); 474, 476, 640 e 641 (exterior: 15% no ajuste, sem isenção, perdas compensam no ano e nos seguintes); 574 (alíquotas progressivas; FII a 20%, Lei 8.668/1993, art. 18); 705 a 715 (day trade por instituição, 15% e 20%, IRRF de 0,005% acima de R$ 1,00 e de 1% no day trade, compensação de perdas por espécie, IRRF só até dezembro); 729 (perdas de operações isentas compensam ganhos tributáveis); 730 (DARF 6015, último dia útil do mês seguinte).
  - Ajuda do programa IRPF2026: demonstrativo próprio para FII e Fiagro, com "Resultado negativo até o mês anterior" e alíquota de 20%.
  - Lei 14.754/2023 (Planalto): art. 2º, § 1º (15%); art. 3º (rendimentos, inclusive dividendos e variação cambial); art. 4º (dedução do imposto pago no exterior com acordo ou reciprocidade, limitada; § 2º, PTAX de compra; § 4º, sem passar de ano); art. 9º (perdas); art. 15 (PTAX de venda na data do fato gerador).
  - Lei 9.430/1996, art. 68 (DARF abaixo de R$ 10 acumula com o do mesmo código). Li o resumo da página do Planalto, não o texto literal: conferir. A Ajuda do IRPF2026 confirma o mínimo de R$ 10,00 para DARF.
- **IRRF:** usa as operações do tipo "retenção" lançadas no mês. Sem nenhuma, calcula pelas regras e mostra como "calculado". O limite de R$ 1,00 do 0,005% é aplicado por venda, uma aproximação (a retenção é feita por nota de corretagem).
- **Day trade de FII** entra no grupo FII (alíquota de 20% e o demonstrativo próprio), não no day trade.
- **Cripto no Brasil:** o ganho do mês soma os resultados positivos por ativo. A regra de somar "alienações em partes do mesmo bem" para a faixa da alíquota progressiva não foi feita (só importa acima de R$ 5 milhões). Venda de cripto trocada por outra cripto depende de como a operação foi lançada.
- **Exterior:** a dedução do imposto pago lá fora é limitada ao imposto do ano, sem checar acordo ou reciprocidade com o país (aviso na tela). Perdas de 2024 em diante.
- **Anos sem regra na tabela** (antes de 2025): para levar os prejuízos, usam as regras do ano conferido mais recente, e o mês aparece como "regras não conferidas". Prejuízos de antes das operações lançadas entram pelas Configurações do IR (D-77).
- **Vencimento:** calendário nacional (feriados nacionais). O 31/12 não conta. Feriados estaduais e municipais ficam de fora.

### 2026-12-08 — D-79: DARF com histórico de pagamento e abas da parte B

- Decisão: a tela Imposto ganha as abas **"Apuração mensal e DARF"** e **"Exterior"**. Cada DARF (6015 da bolsa e 4600 da cripto) mostra o período, o código, o vencimento, o valor e a situação: "Não pago", "Vencido: com multa e juros (Sicalc)" ou "Pago em dd/mm/aaaa". Há "Copiar" com os campos do DARF e "Marcar pago", com a data e o valor pago (com multa e juros, se houver), além de "Desmarcar".
- **Onde fica:** `shared_settings`, **uma chave por DARF** (`tax.darf.6015-2025-03`). Marcações em DARFs diferentes feitas nos dois PCs não se sobrescrevem na sincronização. No mesmo DARF, vale a última. Sem mudança de schema.
- O app não gera o DARF nem calcula multa e juros: o pagamento em atraso fica com o Sicalc da Receita.
- **Cabeçalho da tela:** a exportação virou um menu "Exportar" (CSV ou PDF), e o ano fechado mostra só "Ano 2025". Em 1280 px, as ações espremiam o título num retângulo de 15 px de largura. Teste de tela em 1280 × 900 cobre todas as abas.

### 2026-12-08 — D-80: Atualizar o app por dentro, com um clique (M-14 reativado, sem assinatura)

- Decisão do usuário em 08/12/2026: o M-14 volta numa forma mais simples, **sem chave de assinatura** (substitui a D-64 nesse ponto; o link fixo da D-64 continua).
- **Fluxo** (`application/updates/update_installer.dart`, `presentation/services/update_task.dart`):
  1. "Atualizar agora" (Configurações > Sobre e aviso do Início) baixa o `SHA256SUMS.txt` e o `Patrion-instalador.exe` da Release, nessa ordem, com barra de progresso e "Cancelar". A versão tem de ser maior que a instalada e a tag tem de ser `v<versão>`.
  2. Confere o SHA-256 do instalador com a linha `Patrion-instalador.exe` do `SHA256SUMS.txt` (ou, em Releases antigas, a linha do nome com versão, que é o mesmo arquivo). Se não bater, ou se o download for incompleto, cancelado ou sem internet, o arquivo é apagado e nada é instalado.
  3. Confere o hash de novo, faz o backup automático `pre-atualizacao` (pasta de backups da pasta de dados, `%APPDATA%\Patrion\backups`), grava o pedido em `dev_settings` (`updates.pending`, com as notas) e inicia o instalador destacado com `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS /WAITAPP /LOG=<logs>\atualizacao-X.log /RELAUNCH=<patrion.exe> [/DATADIR=… /CACHEDIR=…]`. Depois fecha o banco (`db.close()`) e encerra o app. *(Substituído em parte pela D-83: o fechamento, o nome do log e o `/APPPID`.)*
  4. O `patrion.iss` espera o app fechar (`/WAITAPP`: até 60 s pelo mutex `PatrionAppMutex`, em `InitializeSetup`), instala por usuário sem pedir administrador e, em `DeinitializeSetup`, reabre o app também em modo silencioso (`/RELAUNCH`), com as mesmas pastas, tenha instalado ou não (se falhar, a versão anterior abre e avisa). *(Substituído em parte pela D-83: espera 30 s e depois encerra o app; e pela D-84: `/SILENT`, reabertura no `ssDone` e janela na frente.)*
  5. Na abertura seguinte, o Início mostra "Atualizado para a versão X" com as novidades, uma vez; ou "A atualização para a versão X não foi concluída", com o log e "Abrir página de download".
- **Só baixa do repositório:** o primeiro endereço tem de ser `https://github.com/LuccaBueno/patrion/releases/download/…` (sem porta, sem `..`); os redirecionamentos só podem ir para `github.com` e `*.githubusercontent.com`, por HTTPS, no máximo 5. Teto de 500 MB; 60 s sem receber bytes é download interrompido.
- **Versão portátil:** só a instalação do instalador tem o marcador `patrion.instalado` ao lado do `.exe`; sem ele (ZIP ou build de desenvolvimento), a tela mostra "Abrir página de download" e explica.
- **Modelo de confiança (limitação aceita pelo usuário):** o hash vem do mesmo lugar do instalador, então protege contra download corrompido ou incompleto, **não contra adulteração** de quem controlar a conta do GitHub (SPEC §19). A proteção é a do HTTPS e a da conta do GitHub (senha e 2FA). Sem assinatura de código, o SmartScreen avisa quando o usuário baixa o instalador pelo navegador; o arquivo gravado pelo app não recebe a marca de "baixado da internet", então a atualização silenciosa normalmente não mostra esse aviso (a conferir na primeira atualização real).
- **Notas formatadas:** Markdown próprio e pequeno (`presentation/widgets/markdown_text.dart`: títulos, listas com recuo, tabelas, negrito, itálico, código e links como texto), sem dependência nova (o `flutter_markdown` foi descontinuado). As seções fixas do modelo da Release (requisitos, arquivos, instalação…) não aparecem no app.
- **SHA256SUMS:** o `build_release.ps1` gera a cópia `Patrion-instalador.exe` e põe a soma dela no `SHA256SUMS.txt` (antes, o workflow copiava e a soma ficava fora).
- Alternativas: assinatura Ed25519 (D-62, cancelada pelo usuário); baixar e deixar o usuário executar (não resolve o "um clique"); instalar ao fechar o app (fica para depois, se o usuário pedir).
- Verificado com instalador de teste (AppId e mutex próprios, sem associação de arquivo, numa pasta temporária): esperou o "app" soltar o mutex, instalou em modo silencioso e reabriu o `.exe` com `--data-dir` (pasta com espaço) e `--cache-dir`.

### 2026-12-08 — D-81: Versão nova pelo SemVer, não pela "Latest" do GitHub

- **Causa:** o verificador consultava `/releases/latest`. O GitHub marca como "Latest" a Release publicada por último (salvo escolha manual), não a de maior versão. A 1.8.0 foi publicada em 06/12/2026 e a 1.7.1 em 08/12/2026: a 1.7.1 virou "Latest", e o app oferecia a 1.7.1 a quem estava na 1.7.0 (e não oferecia a 1.8.0). O link fixo do README (`releases/latest/download/Patrion-instalador.exe`) também passou a baixar a 1.7.1.
- **Decisão:** o app sempre consulta `/releases?per_page=30` e escolhe a **maior versão SemVer** (`pub_semver`, compara números: 1.10.0 > 1.9.0) entre as publicadas, sem rascunhos; pré-lançamentos (marcados no GitHub ou com sufixo `-beta`/`-rc` na tag) só com "Incluir versões de teste". A data de publicação e a marca "Latest" não contam.
- **Link do README:** continua dependendo da "Latest" do GitHub. Ao publicar uma versão mais antiga depois de uma nova, desmarque "Set as the latest release" (ou rode `gh release edit vX.Y.Z --latest` na maior).

### 2026-12-08 — D-82: Ajustes do IR (mínimo do IRRF por mês, saldo na declaração, países com acordo)

- **Mínimo de R$ 1,00 do IRRF de 0,005%:** a retenção calculada soma as vendas comuns do **mês** em cada corretora e só conta quando passa de R$ 1,00. A Lei 11.033/2004, art. 2º, dispensa a retenção de até R$ 1,00 (§ 4º) e manda somar as operações do mesmo mês da mesma pessoa para esse limite (§ 5º). A responsável pela retenção é a instituição que recebe a ordem (§ 6º), por isso a soma é feita por corretora: cada uma só vê as próprias operações (interpretação do app, a conferir com o informe). A primeira versão desta decisão (por dia e corretora, com a IN RFB 1.585/2015, art. 63) estava errada e foi corrigida antes do lançamento. O day trade continua com 1% do resultado de cada dia e corretora (P&R 712). O IRRF lançado continua valendo no lugar do calculado.
- **Saldo de IRRF na declaração anual:** a aba Renda variável mostra o IRRF de cada mês, o descontado nos DARFs e o saldo não compensado até dezembro, com "Copiar" e tabela no CSV e no PDF. O texto orienta: o IRRF de cada mês vai no Demonstrativo de Apuração de Ganhos – Renda Variável (P&R 729). O saldo do 0,005% pode ser compensado na declaração de ajuste anual (Lei 11.033/2004, art. 2º, § 7º, III). O do day trade não passa de ano, mas pode ser pedido em restituição (P&R 715). O Perguntas e Respostas não dá o nome do campo, e o app não o cita.
- **Acordo ou reciprocidade por país:** opção nas Configurações do IR (`credit_countries` em `tax.settings`, vai no save), com os EUA marcados por padrão. No exterior, só o imposto pago em países marcados é deduzido; o de outros países aparece separado. Configuração salva antes fica com os EUA. O país vem do cadastro do ativo. Base dos EUA: Ato Declaratório SRF nº 28, de 26/04/2000 (DOU de 27/04/2000). Ele reconhece a reciprocidade com os EUA para compensar o imposto de renda pago lá, nos limites da IN SRF 73/1998, e não vale para tributos estaduais e municipais dos EUA.
- **Teste da isenção:** teste garante que a isenção de R$ 20 mil é só para ações (ETF, BDR e FII não somam no limite nem ficam isentos). O código já fazia isso; P&R 707 confirma (a isenção não vale, entre outras, para fundos de índice).
- Sem mudança de schema.
- **Fontes consultadas em 08/12/2026:**
  - Lei 11.033/2004, art. 2º, §§ 1º, 4º, 5º, 6º e 7º: https://www.planalto.gov.br/ccivil_03/_ato2004-2006/2004/lei/l11033.htm (texto oficial lido).
  - Perguntas e Respostas IRPF 2026, v1.00 de 23/04/2026, perguntas 706, 707, 712, 714, 715 e 729: https://www.gov.br/receitafederal/pt-br/centrais-de-conteudo/publicacoes/perguntas-e-respostas/dirpf/p-r-irpf-2026-v1-00-2026-04-23.pdf (PDF oficial lido). A 706 cita a IN RFB 1.585/2015, arts. 57, 63 e 65, para o 0,005%.
  - IN RFB 1.585/2015: o site normas.receita.fazenda.gov.br não abriu o texto pela ferramenta (página montada por JavaScript). O artigo não foi lido, e a decisão se apoia na lei.
  - Ato Declaratório SRF nº 28/2000: o texto oficial não abriu pelo mesmo motivo. Foi lido numa transcrição não oficial (https://www.contabeis.com.br/legislacao/5990/ato-declaratorio-srf-28-2000/), sem nota de revogação. **A vigência não foi confirmada em fonte oficial.**

### 2026-12-08 — D-83: "Atualizar agora" com tempo-limite em cada etapa, fechamento que não trava e instalador que fecha o app

- **O que aconteceu** (primeiro uso real, 1.9.0 → 1.9.1, em 08/12/2026): a tela ficou quase 2 horas em "Fazendo o backup e abrindo o instalador", com o botão desabilitado. Pelos logs: o backup foi feito e o instalador iniciado em 1 s (`Instalador da versão 1.9.1 iniciado; fechando`, 14:31:17 UTC), mas o app **não fechou**: continuou atualizando cotações até ser fechado à mão. O instalador esperou os 60 s do `/WAITAPP`, saiu sem instalar e "reabriu" o app, que só trouxe a janela para frente (`Outra instância pediu a janela`, 14:32:21). Na segunda tentativa, com o app recém-aberto, tudo levou 4 s. O log do instalador da primeira tentativa se perdeu: a segunda gravou no mesmo arquivo (`atualizacao-1.9.1.log`).
- **Causa** (reproduzida em teste): o `appQuit` fazia `await db.close()` antes do `exit(0)`. O `close()` do Drift fecha antes cada consulta observada e espera os ouvintes receberem o fim; o fim nunca chega a uma assinatura **pausada**, e o Riverpod 3 pausa as assinaturas dos provedores ouvidos só por telas invisíveis. Com alguma tela assim, o `close()` não termina, e o `exit(0)` nunca roda.
- **Decisão:**
  1. **Fechar:** `AppDatabase.closeForExit()` fecha só a conexão com o SQLite (`executor.close()`), com 5 s de limite; depois, `exit(0)` de qualquer jeito (encerra janela, isolates e conexões; o app não tem ícone na bandeja nem processos filhos). Se o arquivo não fechar a tempo, o SQLite desfaz o que estiver pela metade na abertura seguinte, e o backup acabou de ser feito.
  2. **Etapas com limite e "Cancelar"** (`UpdateTask`): download (15 s para conectar, 60 s sem bytes, como antes), backup (3 min), abrir o instalador (30 s), fechar (15 s). A tela mostra "Etapa N de 3" e o "Cancelar" em todas: no backup e na abertura do instalador, cancela (o instalador já aberto é encerrado com `taskkill /F /T /PID`, e o pedido é apagado); ao fechar, ele fica desabilitado, porque o banco já está sendo fechado (dura no máximo 5 s). Se o app não fechar em 15 s, a tela diz o que fazer e mostra o caminho do log do instalador.
  3. **Instalador** (`patrion.iss`): espera o mutex por 30 s; se o app não fechar, encerra o processo dele: pelo `/APPPID=` (o app passa o próprio PID; `taskkill` só se a imagem for `patrion.exe`, nunca a árvore, porque o instalador é filho do app) ou, sem ele (apps da 1.9.1 e anteriores), o `patrion.exe` que roda do caminho do `/RELAUNCH=`, que é o arquivo que a instalação vai substituir. Espera mais 10 s; se o mutex continuar, sai sem instalar, registra o motivo e **não** "reabre" (o app já está aberto).
  4. **Log do instalador** com a versão e o instante no nome (`%APPDATA%\Patrion\logs\atualizacao-<versão>-<AAAA-MM-DD_hh-mm-ss>Z.log`), mostrado na tela quando algo falha e no aviso "não foi concluída".
- **Atualização 1.9.1 → 1.9.2:** roda o código da 1.9.1, que ainda pode travar ao fechar. O instalador da 1.9.2 resolve: depois de 30 s, encerra o `patrion.exe` pelo caminho, instala e reabre. A partir da 1.9.2, o app fecha sozinho.
- Alternativas: `db.close()` com tempo-limite (continuaria esperando os 5 s em toda atualização e não fecharia o arquivo); desmontar as telas antes de fechar, como no bloqueio (depende de todas as assinaturas serem canceladas, o que não é garantido); `taskkill /IM patrion.exe` sem filtro (fecharia outras cópias, como a portátil).
- O bloqueio e a restauração continuam com `db.close()`, depois de desmontar as telas (as assinaturas são canceladas, não pausadas); não travaram nos testes.
### 2026-12-08 — D-84: "Atualizar agora" mostra o instalador e reabre o app na frente

- **O que aconteceu** (1.9.1 → 1.9.2, em 08/12/2026, 23:04 UTC): pelo log, o app fez o backup e iniciou o instalador em 0,1 s e registrou "fechando". Esse fechamento ainda era o código da 1.9.1, que trava (D-83). Ele terminou 11,4 s depois, antes dos 30 s em que o instalador o fecharia: foi fechado à mão. O instalador instalou em 1,5 s, registrou "Reabrindo" e a 1.9.2 iniciou 2 s depois (23:04:37,7). Em 0,4 s veio "Outra instância pediu a janela": o app foi aberto à mão de novo, porque nada aparecia na tela. O instalador rodava com `/VERYSILENT`, sem janela. A janela reaberta, aberta por um processo em segundo plano, não ganha o foco no Windows e pode ficar atrás das outras.
- **Decisão:**
  1. O app roda o instalador com **`/SILENT`** (e não `/VERYSILENT`): sem perguntas, mas com a janela de progresso entre o app fechar e reabrir. O `[Run]` do assistente (`postinstall skipifsilent`) continua sem rodar no modo silencioso.
  2. O instalador **reabre o app no `ssDone`** (`CurStepChanged`), com a própria janela ainda aberta e com o foco, depois de `AllowSetForegroundWindow(ASFW_ANY)`. O `DeinitializeSetup` só reabre se o `ssDone` não reabriu (a instalação falhou ou foi cancelada). Nunca reabre duas vezes.
  3. A reabertura passa **`--apos-atualizacao`**. Com ele, o app põe a janela por um instante em "sempre visível" e chama `focus()`, e o log registra "(reaberto pelo instalador)". Versões anteriores ignoram opções desconhecidas.
  4. A etapa 3 da tela diz que o instalador vai aparecer e que o app reabre sozinho, sem ser preciso fazer nada.
- **Por que não pelo `[Run]`:** o `[Run]` só roda se a instalação der certo. A reabertura do código também cobre a falha (a versão anterior abre e avisa) e o "não reabre" quando o app continua aberto.
- **Teste real** (instaladores de teste com AppId próprio em `C:\dev\pe2e-run`, depois desinstalados; tempos a partir do clique; o foco e a janela por cima conferidos com `GetForegroundWindow` e `WindowFromPoint` 3 s depois):
  - app com o código da 1.9.2 (`/VERYSILENT`) → instalador novo: backup 0,5 s; instalador iniciado 0,6 s; app fechado 0,7 s ("Esperou o app fechar por 0 ms"); instalação de 1,1 a 2,2 s; reaberto 2,3 s; janela da versão nova visível em 4,2 s, **com o foco e por cima das outras**;
  - app com o código novo (`/SILENT`) → instalador novo: o mesmo até 1,0 s; janela do instalador visível em 1,1 s; instalação de 1,2 a 2,7 s; reaberto 2,8 s; janela visível em 4,5 s, **com o foco e por cima das outras**, sem ficar presa em "sempre visível".
  - Antes do `AllowSetForegroundWindow` e da reabertura no `ssDone`, o cenário `/SILENT` reabriu **sem o foco** (o foco voltou para outra janela quando a do instalador fechou). Por isso a mudança 2.

### 2026-12-08 — D-85: Página de apresentação no GitHub Pages

- **Onde:** `docs-site/` (um `index.html` sem framework nem dependência externa, com CSS próprio, e as imagens em `docs-site/img/`). A pasta `docs/` continua só para a documentação técnica. Publicação pelo workflow `.github/workflows/pages.yml` (`upload-pages-artifact` + `deploy-pages`), em todo push no `main` que mude `docs-site/`. Endereço: https://luccabueno.github.io/patrion/.
- **Conteúdo:** paleta do app (fundo `#0F1113`, esmeralda `#1F6B4F`; dourado `#C9A86A` só no símbolo e no nome), botão "Baixar para Windows" para `releases/latest/download/Patrion-instalador.exe`, a versão lida de `api.github.com/repos/LuccaBueno/patrion/releases/latest` (sem rede, fica "Versão mais recente"), o passo a passo do SmartScreen e o aviso "Auxílio ao controle de investimentos; não é recomendação nem substitui contador.".
- **Capturas:** geradas por `test/site/site_shots_test.dart` (pulado no CI; roda com `PATRION_SITE_SHOTS_OUT`), sobre um banco **em memória** com empresas, tickers, preços, CDI e proventos inventados, com a fonte "dados fictícios". Não lê a pasta de dados do usuário nem bancos copiados. Cada imagem é conferida antes de entrar no repositório.
- **Rótulos da barra lateral:** a família da fonte do sistema (Segoe UI no Windows) passou a ser explícita no tema do `NavigationRail`. No app não muda nada (já era a fonte padrão), mas nas capturas de teste os rótulos saíam como blocos.
