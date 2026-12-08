# Changelog

Formato baseado em [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/). Versões seguem [SemVer](https://semver.org/lang/pt-BR/).

## [Não lançado]

## [1.9.3] - 2026-12-08

Atualização que conclui sozinha e página de apresentação.

### Corrigido

- **Atualizar agora** conclui sem nenhuma ação sua: o Patrion fecha, a janela do instalador aparece com a barra de progresso e o app reabre sozinho na versão nova, **na frente** das outras janelas. Antes, o instalador trabalhava sem janela e a janela reaberta podia ficar atrás das outras, parecendo que nada tinha acontecido. Vale a partir da atualização para a 1.9.3.
- A etapa "Fechando o Patrion" avisa que o instalador vai aparecer e que o app reabre sozinho em alguns segundos.

### Adicionado

- Página de apresentação e download: https://luccabueno.github.io/patrion/ (capturas de tela só com dados fictícios).
- README com a lista de funcionalidades e as capturas.

## [1.9.2] - 2026-12-08

Correção do "Atualizar agora".

### Corrigido

- **Atualizar agora** podia ficar parado em "Fazendo o backup e abrindo o instalador", sem saída: o backup era feito e o instalador abria, mas o Patrion não fechava (o fechamento do banco esperava telas que não estavam visíveis). Agora o app fecha em poucos segundos, e o instalador, se o app não fechar em 30 s, fecha-o e instala. Isso vale também para a atualização a partir da 1.9.1.
- A tela mostra cada etapa ("Etapa 1 de 3: Fazendo o backup dos dados", "Abrindo o instalador", "Fechando o Patrion"), cada uma com tempo-limite e mensagem clara, e o **Cancelar** em todas (até o momento em que o app já está fechando).
- O log do instalador tem a data e a hora no nome (`atualizacao-<versão>-<data>_<hora>Z.log`, em `%APPDATA%\Patrion\logs`), para uma tentativa não apagar o log da anterior, e o caminho aparece na tela quando algo falha.

## [1.9.1] - 2026-12-08

Ajustes do imposto de renda.

### Adicionado

- Imposto (IR), Renda variável: o IRRF ("dedo-duro") de cada mês, o descontado nos DARFs e o **saldo não compensado até dezembro**, para pedir na declaração anual, com "Copiar" e na exportação em CSV e PDF.
- Configurações do IR: **países com acordo ou reciprocidade** para a dedução do imposto pago no exterior. Os EUA vêm marcados; o imposto pago em países não marcados aparece separado e não é deduzido.

### Corrigido

- IRRF calculado de 0,005%: o mínimo de R$ 1,00 agora vale para a soma das vendas do mês em cada corretora (Lei 11.033/2004, art. 2º, §§ 4º e 5º), e não para cada venda. Várias vendas pequenas no mês passam a ter a retenção contada.

## [1.9.0] - 2026-12-08

Imposto de renda (declaração anual, apuração mensal e DARF) e atualização do app com um clique.

### Adicionado

- **Atualizar agora**, em Configurações > Sobre e no aviso de versão nova do Início: o app baixa o instalador da página de Releases do Patrion no GitHub (com o progresso e a opção de cancelar), confere o SHA-256 com o `SHA256SUMS.txt` da mesma versão, faz um backup dos dados, fecha com segurança, instala em modo silencioso (só para o seu usuário, sem pedir administrador) e reabre sozinho. Na primeira abertura depois de atualizar, aparece "Atualizado para a versão X" com as novidades. Se algo falhar (sem internet, download incompleto ou arquivo que não confere), nada é instalado, a versão atual continua funcionando e a tela oferece "Abrir página de download". A versão portátil continua se atualizando pela página de download.
- As notas da versão aparecem formatadas (títulos, listas e negrito), sem os sinais do Markdown.
- Tela **Imposto (IR)**, um auxílio ao preenchimento da declaração anual a partir da apuração por CPF, com o aviso fixo "Confira com o informe da corretora e com a Receita". Ela não substitui o contador nem o programa da Receita.
  - **Bens e Direitos** em 31/12: grupo e código do programa da Receita, CNPJ da emissora, do fundo ou da custodiante (você informa uma vez e ele vale nos dois PCs), código de negociação, discriminação pronta para copiar (quantidade, ativo, corretoras e custo médio) e a situação em 31/12 do ano anterior e do ano escolhido, pelo custo de aquisição.
  - **Rendimentos** por fonte pagadora: dividendos e rendimentos de FII (isentos) e JCP (tributação exclusiva), com bruto, imposto retido e líquido, a partir dos proventos lançados.
  - **Renda variável:** lucro isento de ações nos meses com vendas até R$ 20 mil (linha 20) e o resumo por mês em ações, day trade, FII, ETF, BDR, exterior e cripto.
  - Botão "Copiar" em cada linha e exportação em CSV e PDF.
  - **Configurações do IR** (engrenagem na tela): a opção "Vendas de day trade contam no limite de R$ 20 mil" vem ligada por padrão e pode ser desligada.
  - **Apuração mensal e DARF:** ações (operações comuns), ETF e BDR a 15%, day trade a 20% e FII a 20%, cada grupo com os seus prejuízos acumulados. Inclui a isenção das ações até R$ 20 mil no mês (o prejuízo de mês isento também compensa) e o IRRF ("dedo-duro"), o lançado ou, sem lançamento, o calculado. O DARF abaixo de R$ 10 acumula para o mês seguinte. Cripto no Brasil acima de R$ 35 mil de vendas no mês paga ganho de capital (DARF 4600). Cada DARF tem código, vencimento (último dia útil do mês seguinte), valor, "Copiar" e o histórico de "pago/não pago".
  - **Exterior (Lei 14.754/2023):** ganhos e perdas das vendas (com a variação cambial) e os dividendos do ano, a 15% no ajuste anual, com as perdas levadas aos anos seguintes e a dedução do imposto pago lá fora.
  - Prejuízos de antes das operações lançadas no app entram pelas Configurações do IR.
  - Campo "Tipo de ETF" (renda variável ou renda fixa) no cadastro do ativo: o ETF de renda variável vai para o código 07.06 e o de renda fixa para o 07.08, que também fica fora da renda variável.
  - Bens e rendimentos no exterior em reais, convertidos pela PTAX de venda do Banco Central na data de cada compra, venda ou recebimento, com o valor em US$ ao lado. Se faltar a cotação de alguma data, o botão "Baixar PTAX" busca o período no Banco Central.
  - Anos de 2025 (regras conferidas no programa IRPF2026 e no "Perguntas e Respostas IRPF 2026") e 2026 (códigos provisórios até a Receita publicar o programa de 2027, com o aviso do JCP a 17,5% e da retenção sobre dividendos acima de R$ 50 mil no mês).

### Corrigido

- O aviso de versão nova oferecia a 1.7.1 a quem tinha a 1.7.0, em vez da 1.8.0: o app seguia a Release marcada como "mais recente" no GitHub, que é a publicada por último (a 1.7.1 foi publicada depois da 1.8.0). Agora o app compara as versões pelo número (SemVer) e oferece sempre a maior versão publicada.

## [1.8.0] - 2026-12-06

Correções da revisão geral (itens I-3, I-5, I-6 e I-7 de `docs/REVISAO.md`).

### Corrigido

- Pasta de dados copiada de um PC para outro: os dois passavam a ter a mesma identidade, e a sincronização podia tratar o save do outro como "deste PC" e deixar edições sem convergir. Agora o Patrion percebe que o banco veio de outro computador e dá a este PC uma identidade nova. O caminho recomendado para montar o segundo PC continua sendo instalar e importar um save.

- Ativo cadastrado com classes diferentes nos dois PCs (por exemplo, ETF num e ação, com a classe estimada pela importação da B3, no outro) virava dois ativos depois da sincronização, com a posição e os proventos sugeridos em dobro. Agora, na B3, nos EUA e em cripto, o mesmo código no mesmo mercado é um único ativo, e vale a classe alterada por último. O cadastro também não aceita mais o mesmo código com outra classe: edite a classe do ativo existente.

### Alterado

- Desempenho com milhares de lançamentos: a evolução patrimonial e os proventos sugeridos são calculados numa única passada pelas operações (antes, a carteira era recalculada do início a cada dia com operação), a TIR ficou cerca de seis vezes mais rápida, e o retrato da carteira, os proventos e o save (gerar, ler e mesclar) rodam fora da tela, sem travá-la. Com 10 anos e 6,5 mil operações fictícias, a evolução sai em menos de 1 segundo.
- **Operações** mostra 100 linhas por página, com "anterior" e "próxima", e a busca espera você parar de digitar.

### Adicionado

- Aba **Realizado** no Painel: o lucro realizado e o day trade somados entre todas as corretoras, com um único preço médio por ativo para o CPF, como a Receita apura ("Por CPF (IR)"), ou cada corretora com o seu preço médio ("Por corretora"). Totais por ano ou desde o início, separados em operações comuns e day trade, e tabelas por mês, por ativo e por corretora. Na página do ativo, o preço médio e o lucro realizado por CPF aparecem quando diferem dos da corretora. É um auxílio ao preenchimento: não calcula imposto, isenção nem compensação de prejuízos.

## [1.7.1] - 2026-12-05

Correções da revisão geral (itens I-1, I-2, I-4 e I-8 de `docs/REVISAO.md`).

### Adicionado

- **Eventos pendentes** no Painel e na página do ativo: desdobramentos, grupamentos e bonificações já baixados da B3 que não aparecem nas suas operações, com a proporção, a data ex, a quantidade antes e depois e o aviso de fração. O botão "Lançar" abre o editor de operações preenchido para você revisar e confirmar; nada é lançado sozinho.
- Day trade separado do estoque: a compra e a venda do mesmo ativo, na mesma conta e no mesmo dia, são apuradas pelos preços médios do dia e não mudam o preço médio do que fica na carteira. O resultado continua no lucro realizado e fica guardado à parte, como base para o IR.

### Corrigido

- "Hoje" do Painel (e a variação do dia na Carteira e na página do ativo) contava como ganho a compra feita no próprio dia: a variação partia do fechamento de ontem também para as cotas compradas hoje. Agora a compra do dia parte do preço pago, a venda do dia termina no preço de venda, e um ativo vendido todo no dia continua no "Hoje".
- Operações do mesmo dia eram processadas na ordem em que foram digitadas: uma venda lançada antes de uma compra do mesmo dia saía do estoque antigo, mudando o preço médio e o lucro realizado, ou acusava uma falsa "venda maior que a posição". Agora, no mesmo dia, as compras vêm antes das vendas (e só depois vale a ordem de digitação), também na importação da B3.
- Desdobramento, grupamento e bonificação passam a valer antes das operações da sua data (a data ex): quem compra na data ex não tem direito ao evento, e a compra desse dia não é mais multiplicada. Vale também na prévia da importação da B3, e o campo de data desses tipos no editor se chama "Data ex".
- A prévia da importação da B3 calculava a quantidade depois de um grupamento com menos casas decimais que a Carteira. Depois de um grupamento com dízima (por exemplo, 3 para 1), sobravam resíduos como 0,0000000001, que viravam um saldo inicial proposto ou uma falsa "venda maior que a posição". Agora as duas usam a mesma conta.

### Observações

- O banco não muda: as posições são recalculadas, então a nova ordem do dia e o day trade valem para todo o histórico ao abrir.
- Se um desdobramento importado da B3 caiu no mesmo dia de uma compra do mesmo ativo e conta, a proporção gravada considerava essa compra: confira a quantidade desse ativo com a Posição da B3 e corrija a proporção do evento, se for preciso.
- O day trade é apurado por conta; a Receita apura por CPF, somando as corretoras (fica para o relatório do IR).

## [1.7.0] - 2026-11-28

Projeções e simuladores (Fase 10).

### Adicionado

- **Projeção** na página de cada carteira hipotética: prazo de 1, 3, 5, 10, 20 ou 30 anos (ou outro), capital, valores nominais ou em dinheiro de hoje, com a composição, os aportes e saques, o rebalanceamento e os proventos da carteira.
  - Cenários pessimista, base e otimista editáveis, e personalizados: retorno por classe ou por ativo, inflação, rendimento do caixa, câmbio, taxa de administração, custo por operação e IR estimado no resgate.
  - Gráfico por cenário com o dinheiro aplicado e uma tabela com patrimônio final, em dinheiro de hoje, ganho, custos, IR estimado e líquido.
- **Simuladores**, numa aba da tela Simulações:
  - juros compostos;
  - aposentadoria e independência financeira (patrimônio necessário, aporte necessário, renda que o patrimônio sustenta e até quando o dinheiro dura);
  - metas (aporte mensal necessário, ou em quanto tempo um aporte chega lá);
  - comparador de investimentos (rentabilidade, custos, IR estimado, liquidez e risco no mesmo prazo).
- As premissas dos simuladores e dos cenários podem ser guardadas e vão para o outro computador pelo save.
- O último CDI e o IPCA de 12 meses já guardados aparecem ao lado dos campos, com data e fonte, e só entram na conta se você clicar em "Usar".

### Observações

- Tudo é hipotético: são as suas premissas, não previsão nem recomendação, e nada altera a carteira real.
- As premissas iniciais dos cenários são exemplos para começar; revise-as antes de usar.
- O IR é uma estimativa simplificada (só no resgate final; sem IOF, come-cotas nem a isenção de R$ 20 mil em ações).
- O banco não muda nesta versão.

### Corrigido

- "Hoje" do Painel (e a variação do dia na Carteira, na página do ativo e em Maiores altas e baixas) comparava a cotação nova com um fechamento de dias atrás quando o app ficava dias fechado e os fechamentos ainda estavam chegando. Agora a variação do dia só usa o fechamento do pregão anterior; sem ele, o ativo fica sem a variação e o "Hoje" aparece como parcial.

## [1.6.0] - 2026-11-20

Carteiras hipotéticas e backtest (Fase 9).

### Adicionado

- **Simulações** no menu: monte carteiras hipotéticas por percentual, valor ou quantidade, com caixa, custos, proventos reinvestidos ou retirados, IR do JCP, rebalanceamento (mensal, trimestral, semestral, anual ou por banda) e aportes e saques (fixos, reajustados pelo IPCA ou em % do patrimônio). Elas podem ser criadas, editadas, duplicadas, renomeadas, arquivadas e excluídas.
- **Composição:** o que a carteira compraria numa data, com as quantidades teóricas, a sobra dos arredondamentos, os custos, a distribuição por classe, país e moeda e a concentração.
- **Backtest** com o histórico, os proventos e os eventos já guardados:
  - patrimônio e dinheiro aplicado separados;
  - retorno total (TWR), retorno só de preço, anualizado, CAGR, TIR, volatilidade e queda máxima;
  - comparação com os índices em base 100, de onde veio o resultado (valorização, câmbio, proventos, custos e fluxos), resultado por ativo e alocação ao longo dos anos;
  - negociações teóricas (nunca ordens reais) e avisos de lacunas nos dados.
- **Execuções guardadas:** cada backtest guarda os parâmetros e os dados usados (fonte e datas). "Refazer e conferir" diz se o resultado é idêntico.
- **Comparar** duas ou mais carteiras hipotéticas e índices no mesmo período.
- "Ativo fora da lista": inclui um ativo no catálogo pelo código, sem operação na carteira real, e baixa o histórico dele em segundo plano.

### Observações

- Tudo nas Simulações é hipotético: resultados passados não garantem resultados futuros, e nada ali altera a carteira real.
- O banco passa para a versão 5 (só uma tabela nova). O app faz um backup automático antes de migrar.
- A fonte da B3 traz só os últimos 12 meses de rendimentos de FII. Antes disso, o backtest fica sem os rendimentos e mostra um aviso.
- O IR sobre vendas não é calculado, e o caixa da carteira hipotética não rende.

## [1.5.0] - 2026-11-14

Importação dos extratos da B3 (parte da Fase 11).

### Adicionado

- **Importar da B3** (em Operações): lê os extratos de Negociação, Movimentação e Posição da Área do Investidor (`.xlsx`) e mostra uma prévia antes de gravar, com compras, vendas, proventos, desdobramentos, grupamentos, bonificações e transferências de custódia. Lançamentos já registrados aparecem como "já registrado" e não são gravados de novo.
- Custodiantes e ativos que faltam são criados na importação. O custodiante é casado pelo nome da instituição, e você pode associá-lo a um já cadastrado.
- Com o extrato de Posição, o app confere a quantidade de cada ativo e propõe um saldo inicial onde faltam compras anteriores ao extrato. Você informa o preço médio.
- Os saldos iniciais do cadastro rápido podem ser substituídos pelo histórico importado.
- Os lançamentos que o app não sabe classificar aparecem como "não importados", com o motivo.
- Backup automático antes de gravar. A importação é tudo ou nada: se alguma posição ficasse negativa, nada é gravado.

### Observações

- O extrato da B3 não traz corretagem nem emolumentos, então as compras entram sem custos e o preço médio pode ficar um pouco abaixo do da corretora.
- Tesouro Direto, renda fixa, opções, direitos de subscrição e aluguel de ações não são importados.

## [1.4.2] - 2026-11-10

Correção do TWR e link fixo para baixar a versão mais recente (ajuste M-15).

### Adicionado

- **Link fixo de download:** cada Release traz também `Patrion-instalador.exe`, e o link no topo do README sempre baixa a versão estável mais recente (ajuste M-15).

### Corrigido

- **"No ano" com milhares por cento no Painel:** numa compra a preço diferente da cotação do dia, a diferença virava retorno do capital que já estava na carteira. Uma compra grande numa carteira pequena multiplicava o TWR. Agora ela rende sobre o capital que entrou. O ganho total não muda; a rentabilidade (TWR) de quem tem compras assim muda.

## [1.4.1] - 2026-11-04

Criptomoedas com cotação automática e tipos de custódia (ajuste M-13).

### Adicionado

- **Criptomoedas no "Adicionar ativo":** digite BTC, ETH ou SOL e o app reconhece a moeda pela Binance e pela CoinGecko, com cotação automática em reais e histórico diário desde a listagem do par.
- **Valor total pago:** em cripto, informe a quantidade e o total; o app calcula o preço unitário e mostra antes de salvar. Na venda, o valor total recebido.
- **Tipos de custódia:** ao criar um custodiante, escolha Corretora, Banco, Exchange de cripto, Autocustódia ou Outro. Para cripto, exchanges e autocustódia vêm primeiro nas sugestões.
- **"Corrigir para cotação automática"** em "Dados do ativo", para cripto já cadastrada no mercado errado. As operações não mudam.

### Alterado

- A quantidade de cripto aparece com a unidade ("0,01234567 BTC", não "cota"), com até 8 casas e sem arredondar.
- O gráfico "Por corretora" do Painel e o agrupamento da Carteira passam a se chamar "Por custodiante", com o tipo.
- A Binance passa a dar a cotação de cripto, sem chave. A CoinGecko continua como alternativa.

### Corrigido

- **Cripto ficava sem cotação e sem histórico:** o cadastro gravava o ativo no mercado B3, onde as fontes de cripto não atuam, sem nenhum aviso. Agora o mercado acompanha a classe, e o app não aceita cripto em mercado de bolsa.

## [1.4.0] - 2026-10-24

Painel único com abas, números coerentes e o fim do piscar (ajustes M-10 a M-12).

### Alterado

- **Painel com abas:** Visão geral · Rentabilidade · Comparação · Risco. O **Desempenho saiu do menu** (agora: Painel, Carteira, Renda passiva, Operações); as três abas de desempenho têm o mesmo conteúdo de antes e o mesmo período. Benchmarks passou a se chamar Comparação. O endereço antigo leva à Rentabilidade.
- **Visão geral mais simples:** o patrimônio em número grande; numa linha, ganho total, hoje e total aplicado; lucro realizado, proventos de 12 meses e TIR (com a rentabilidade no ano); a evolução patrimonial; distribuição e aportes; proventos e altas e baixas; câmbio e indicadores no rodapé. "Mais números" e "Maiores posições" saíram por serem repetidos; o que só existia lá está no ícone (i) do patrimônio. Cabe em até 2 telas em 1280 × 800.
- **Uma definição de ganho:** ganho total = patrimônio − total aplicado + proventos, igual no Painel, no título do gráfico em "Tudo" e na Carteira (que ganhou a linha "Carteira toda"). Nos outros períodos, o gráfico diz "ganho no período" e mostra os aportes à parte (aporte não é ganho).
- O **saldo inicial conta como aporte** na data informada.
- Os textos longos dos gráficos foram para o ícone (i).

### Adicionado

- **Olho para ocultar valores** ao lado do patrimônio: troca todos os valores em reais do app por "R$ ••••" (inclusive gráficos) e fica lembrado neste computador.

### Corrigido

- A tela **Desempenho piscava** e voltava à primeira aba durante a atualização e o download do histórico: a tela agora fica com os números anteriores enquanto recalcula, e o cálculo só roda de novo quando os dados mudam de verdade.
- O título do gráfico falava em "patrimônio cresceu" somando os aportes; o ganho do período deixava de fora o ganho do primeiro dia.
- A linha do **total aplicado** aparecia como uma linha vertical no fim do gráfico quando havia poucos dias.
- Períodos que começam antes dos registros diziam "desde 31/12/2025"; agora dizem a data real ("desde <data da primeira operação>, início dos registros").
- **CDI do período** aparecia como 0,00% quando o dia ainda não tinha sido publicado; agora soma os dias publicados e diz até quando, ou "indisponível" com o motivo. O IPCA do mês anterior ao início ficava de fora.
- **TIR** em poucos dias aparecia como "indisponível" sem explicação; agora exige 30 dias e diz isso. Todo "indisponível" mostra o motivo.
- "Maiores altas e baixas" mostram a data do fechamento de referência.
- Sharpe e beta de 1 ano ficavam indisponíveis nos fins de semana.

## [1.3.0] - 2026-10-23

Fase 8: desempenho, benchmarks, risco, renda passiva e análises por classe.

### Adicionado

- **Desempenho** (menu): o mesmo período para três abas, com 1M, 3M, 6M, YTD, 1A, 3A, 5A, 10A, Tudo e Personalizado (só aparecem os períodos que os dados sustentam).
  - **Rentabilidade:** tabela mês a mês com o ano e o acumulado, o CDI do ano e o "% do CDI"; rentabilidade do período (TWR), CDI, retorno real (descontado o IPCA), taxa anual equivalente e a TIR para comparar.
  - **Benchmarks:** CDI, Selic, IPCA, IGP-M, Ibovespa, IFIX, Bitcoin, S&P 500 e Nasdaq contra a carteira no mesmo intervalo, com fonte, moeda, período, metodologia, retorno acumulado e ao ano e a diferença em pontos percentuais; gráfico em base 100 com até 4 índices. IMA e IDkA aparecem como indisponíveis (histórico pago na ANBIMA); S&P 500 e Nasdaq dependem da fonte Yahoo, que vem desligada.
  - **Risco:** volatilidade, queda máxima (com pico, fundo e recuperação), Sharpe e beta da carteira; volatilidade e queda de cada ativo pelo preço ajustado; correlação entre os ativos; concentração (maior posição, cinco maiores, HHI) por ativo, classe, setor, país e moeda; exposição cambial; liquidez; e **alocação-alvo por classe**, com a distância até o alvo em pontos e em reais (vale em todos os computadores).
- **Renda passiva** (menu): recebido em 12 meses, média mensal, renda sobre o patrimônio e sobre o custo; recebido, anunciado e projetado separados; proventos por mês; próximos pagamentos; por ano e por ativo.
- **Lançar proventos pagos:** a B3 publica os proventos dos seus ativos; o app mostra os já pagos que não estão registrados, com a quantidade que você tinha na data-com (pelas operações, por corretora), e grava só depois da prévia e da confirmação, com o IR do JCP informado na hora. Se a posição foi lançada como saldo inicial depois da data-com, o provento não é sugerido e a tela explica por quê.
- **Visões por classe na Carteira:** FIIs (P/VP pelo informe da CVM, DY de 12 meses, rendimentos por mês, liquidez, recebido/anunciado/estimado), Renda fixa (saldo informado, projeção pelo indexador e valor de mercado lado a lado, rentabilidade e % do CDI), Cripto e Internacional (retorno na moeda, efeito do câmbio e em reais).
- Novos índices guardados: **IFIX** (B3), **Bitcoin** (Binance) e S&P 500 e Nasdaq (Yahoo, opcional).
- Faixa compacta de **câmbio e indicadores** no rodapé do Painel (o clique leva a Fontes de dados).

### Alterado

- Painel: "Comparar com" ganhou o IFIX.
- Gravar uma preferência sincronizada (como os alvos) não recalcula mais a carteira inteira; só o controle de caixa recalcula.

### Corrigido

- Consulta de índices no Yahoo (o "^" de `^GSPC` era codificado duas vezes).
- O Bitcoin da Binance não grava mais o candle do dia ainda aberto como fechamento.

## [1.2.0] - 2026-10-23

Histórico de 10 anos, página do ativo em tela cheia, Painel com a evolução do patrimônio e corretora escolhida na hora.

### Adicionado

- **Histórico completo de cotações em segundo plano:** ao adicionar um ativo e ao abrir o app, os fechamentos diários dos últimos 10 anos (ou desde a listagem) de todos os ativos com cotação automática, com os proventos e eventos. Na B3, um arquivo anual do COTAHIST serve a todos os ativos e é apagado depois de lido. O andamento aparece no rodapé do menu; se o app for fechado, continua na próxima abertura. Em Configurações > Fontes de dados, cada ativo mostra desde quando há histórico, com o botão "Baixar histórico completo".
- **Página do ativo em tela cheia** (clique na linha da Carteira): valor da posição, lucro e variação do dia no topo, com Comprar e Vender; gráfico grande só com o desempenho do ativo no mercado (1M, 6M, 1A, 5A, 10A e Tudo), com a variação do período, máxima e mínima, tooltip e a opção "Preço ajustado por proventos" (calculado, sem as quedas falsas das datas ex e dos desdobramentos); cartões com os números da posição e a divisão por corretora; abas Operações, Proventos e Dados do ativo.
- **Evolução patrimonial no Painel:** o patrimônio dia a dia com o total aplicado em degraus (o espaço entre os dois é o ganho), períodos 6M, 1A, 5A e Tudo e a opção "Comparar com" CDI, Ibovespa e IPCA: em R$, quanto você teria com os mesmos aportes no índice (simulação hipotética); em %, a rentabilidade da carteira (TWR) contra os índices.
- Faixa no topo do Painel: patrimônio, total aplicado, ganho e rentabilidade no ano.
- **Ibovespa** diário, pela B3, atualizado com os demais indicadores.
- **Corretora / custodiante** no "Adicionar ativo" e no Comprar: escolha uma das usadas ou digite uma nova (o app cria a corretora e a conta "Principal" ao salvar).
- **Carteira por corretora:** filtro (lembrado entre aberturas) e "Agrupar por corretora", com subtotais; o mesmo ativo em duas corretoras continua numa linha só.
- **Transferir de corretora** na página do ativo, mantendo o preço médio.

### Alterado

- O histórico, o câmbio e os indicadores passam a começar 10 anos antes (eram 5), salvo se você escolheu outro ano em Fontes de dados.
- O painel lateral de detalhes da Carteira foi substituído pela página do ativo.
- Painel: distribuição numa rosca só, com seletor (ativo, classe, setor, corretora) e o total no centro; aportes com compras em verde e vendas em cinza; os demais números ficam em "Mais números".
- **Cadastros saiu do menu:** agora é Configurações > Corretoras e ativos, para corrigir cadastros.
- Cálculos com muitas multiplicações em sequência (como a rentabilidade de 10 anos) ficaram muito mais rápidos, com os mesmos resultados.

## [1.1.0] - 2026-10-22

Ajustes de uso real: adição rápida pelo ticker, menu reorganizado, caixa opcional, Carteira com painel de detalhes e Painel com gráficos.

### Adicionado

- **Adicionar ativo pelo ticker** (Carteira e Cadastros): digite o ticker (ex.: "ativo1"), a quantidade e o preço; o app busca nome, classe, ISIN, setor e segmento na B3 e na brapi e registra o ativo e a compra numa tela só. Ativo já cadastrado: só a compra. Opção "Posição que já tenho (saldo inicial)" para copiar quantidade e preço médio da corretora (padrão na carteira vazia). Ticker não encontrado ou sem internet: aviso e cadastro manual. Funciona sem internet com os dados já baixados. Renda fixa, cripto e internacional continuam no "Cadastro completo".
- **Painel de detalhes do ativo** na Carteira, sem trocar de tela: lucro em R$, total aplicado, variação do dia, gráfico da cotação (1S a Tudo) com a linha do preço médio, % da carteira, proventos, operações e os botões Comprar e Vender.
- **Painel com gráficos:** patrimônio, resultado total e variação do dia em destaque; distribuição por ativo, classe, setor e instituição; aportes do mês e do ano com barras dos últimos 12 meses; proventos por mês; maiores altas e baixas do dia ou do mês.
- Opção **"Controlar saldo em caixa"** em Configurações > Geral (vale nos computadores sincronizados).

### Alterado

- **Caixa opcional, desligado por padrão:** compras e vendas não movimentam caixa e o patrimônio é o valor de mercado das posições, sem patrimônio negativo por falta de depósitos. Ligando a opção, volta o comportamento da 1.0.0. A rentabilidade (TIR) não muda.
- **Menu:** Painel (antigo Início), Carteira, Operações e Cadastros em cima; Sincronizar e Configurações no rodapé. Sincronizar leva direto ao save e avisa quando a última sincronização tem 7 dias ou mais.
- **Configurações** em seções: Geral, Segurança, Fontes de dados, Backup, Sincronização e Sobre (as telas de Backup, Fontes de dados e Sincronização passaram para cá).
- **Carteira:** um item por ativo (somando as contas), do maior valor para o menor, com valor da posição, preço médio, cotação atual (com fonte e data) e valorização; ativos sem cotas ficam no fim, em cinza.
- Tickers digitados em minúsculas são gravados em maiúsculas; o código do fracionário ("ATIVO1F") vira o do lote padrão.

### Corrigido

- "Atualizar agora" passou a buscar a cotação de um ativo recém-cadastrado com cotação automática que ainda não tem operações, e a página do ativo mostra essa cotação.
- Cartões de aviso vazios (como "Nenhuma posição") não ocupam mais a altura toda da tela.

## [1.0.0] - 2026-10-22

Primeira versão utilizável: carteira real, motor financeiro, backup e sincronização por arquivo, bloqueio opcional, dados de mercado e instalador.

### Alterado

- Carteira: na janela de 1280 px, a tabela inteira (até a coluna "Resultado") aparece sem rolar para o lado. A classe fica embaixo do ativo, a conta embaixo da instituição e o percentual embaixo do resultado.
- Carteira: coluna "Preço médio / Atual", com o preço médio e, embaixo, o preço atual por unidade, para comparar de relance; a fonte e a data da cotação aparecem ao passar o mouse, e sem cotação aparece "indisponível". No detalhe do ativo, o preço atual fica em destaque ao lado do preço médio.
- A prévia da importação de um save avisa, antes de aplicar, quando a carteira resultante fica inconsistente (por exemplo, uma venda maior que a posição depois de vendas feitas nos dois computadores), e recalcula o aviso quando a versão de um conflito muda.
- O SQLite do app passou a ser o build do SQLCipher (sem chave, ele funciona como o SQLite comum).
- Dashboard: os valores dos cards ficam sempre numa linha (a fonte diminui se não couber); o percentual do resultado não realizado passou para a nota do card.
- Temas claro e escuro refeitos: fundo e superfícies neutros (grafite no escuro, branco e cinza-claro no claro), verde-esmeralda só em destaques e dourado só no símbolo e no nome (DECISIONS D-18).

### Corrigido

- Indicadores do Banco Central (SGS): a atualização não mostra mais "erro inesperado" nem "formato inesperado" quando ainda não há dado novo (o app pede a partir do último dado guardado), e repete as consultas quando o serviço responde, de forma passageira, uma página de erro. Se uma série falhar, as outras são atualizadas normalmente e aparece um aviso só, com o nome das séries que ficaram sem dado.

### Adicionado

- Fase 7 (distribuição):
  - Instalador para Windows 10 e 11 (x64): instala só para o seu usuário, sem pedir administrador (ou para todos, se preferir), com atalho no Menu Iniciar e atalho opcional na área de trabalho. A nova versão instala por cima da anterior, e o instalador pede para fechar o app se ele estiver aberto.
  - A desinstalação não apaga os dados (`%APPDATA%\Patrion`) e mostra onde eles ficaram.
  - Versão portátil em ZIP, com `LEIA-ME.txt` explicando onde ficam os dados.
  - Arquivos `.invsave` abrem com o Patrion: o duplo clique leva à Sincronização com a prévia da importação, que pede a confirmação antes de aplicar. Com o bloqueio ativo, a importação espera o desbloqueio.
  - Uma janela por pasta de dados: abrir o app (ou um `.invsave`) com ele já aberto traz a janela existente para a frente, em vez de abrir uma segunda cópia sobre o mesmo banco.
  - Verificador de atualizações em Configurações > Atualizações: consulta as Releases do GitHub ao abrir o app (no máximo uma vez por dia, pode ser desligado) ou em "Verificar agora", mostra as notas da versão e o link de download, permite ignorar uma versão e, por padrão, ignora as versões de teste (beta e rc). O Início avisa quando há versão nova. Sem internet, nada acontece.
  - O runtime do Visual C++ vai junto do app, que abre num Windows sem o "Visual C++ Redistributable".
  - Workflow de release no GitHub Actions: na tag `vX.Y.Z`, gera o instalador, o ZIP portátil e as somas SHA-256 e cria a Release como rascunho (tags `-beta` e `-rc` viram pré-lançamento).
  - Avisos de terceiros: Configurações > Sobre > "Licenças de terceiros" (com o SQLCipher e o OpenSSL, além das bibliotecas do Flutter) e o arquivo `AVISOS_DE_TERCEIROS.txt` junto do app, com as fontes de dados e as suas licenças.
  - `docs/DISTRIBUICAO.md` e `docs/SOLUCAO_DE_PROBLEMAS.md`.
- Fase 6 (dados de mercado):
  - Cotações automáticas: ações, FIIs, ETFs e BDRs da B3 (brapi e fechamento oficial do COTAHIST), Tesouro Direto (Tesouro Transparente), cripto (CoinGecko e Binance) e ações e ETFs dos EUA (Finnhub e Twelve Data, com chave; Yahoo opcional, desligado por padrão). Cada preço aparece com a fonte, a data e, ao passar o mouse, o tipo, a coleta e o atraso; um preço antigo aparece com a data e um ícone de desatualizado.
  - Câmbio (PTAX do Banco Central, com a referência do BCE como alternativa) e indicadores (CDI, Selic, meta Selic, IPCA e IGP-M do Banco Central; IPCA também pelo IBGE), com CDI anualizado e IPCA em 12 meses calculados. Painel "Câmbio e indicadores" no Início.
  - Patrimônio total em reais no Início quando a carteira tem mais de uma moeda, pelo câmbio mais recente guardado (com a data e a fonte do câmbio).
  - Atualização automática com o app aberto (ao abrir e a cada 30 minutos, configurável ou desligada) e manual: "Atualizar agora", "Atualizar este ativo" e "Baixar histórico" no detalhe do ativo, e "Testar conexão" em cada provedor.
  - Tela "Fontes de dados": o que cada provedor fornece e o que recebe (só códigos de ativos e de séries), licença, limites, estado (último acesso, erro, uso da cota), ligar e desligar, chave de API e ano inicial do histórico.
  - Chaves de API digitadas na tela e guardadas só neste computador, protegidas pelo Windows; nunca vão no save, nos backups nem no log.
  - Histórico da B3 pelo COTAHIST: só os anos (ou dias) que faltam, e o arquivo baixado é apagado depois de extraído.
  - Sem internet, o app avisa "sem conexão" e continua com os últimos dados guardados, cada um com a sua data; a atualização para cedo quando o computador está sem rede.
  - Cadastro de ativo com a escolha "cotação automática" ou "preço ou saldo informado" (sugerida pela classe), e ação em "Fontes de dados" para passar os ativos antigos para a cotação automática.
  - O arquivo de save pode levar os dados de mercado já baixados (opção marcada por padrão), para o outro computador funcionar sem internet. Com eles, o arquivo usa o formato 2.
  - brapi na atualização automática só em horário de pregão da B3 (dias úteis, 10:00 às 18:30 de Brasília) e no máximo a cada 30 minutos por ativo; "Fontes de dados" mostra quanto da cota mensal da brapi já foi usado, o app avisa a partir de 80% e, com a cota esgotada, os ativos da B3 usam o fechamento oficial do COTAHIST.
- Fase 5B (bloqueio do app):
  - Bloqueio opcional, por computador, em Configurações: o banco de dados passa a ser criptografado (SQLCipher) e só abre com a senha. A conversão de um banco existente faz um backup antes, é conferida e pode ser desfeita ("Desativar o bloqueio", com a senha).
  - Tela de desbloqueio na abertura; "Bloquear agora"; bloqueio por inatividade (padrão 15 minutos; 1, 5, 30, 60 minutos ou nunca), que fecha o banco e descarta os dados da memória.
  - Chave de recuperação mostrada uma única vez ao ativar; "Esqueci a senha" libera os dados com ela e define uma nova senha. Também é possível trocar a senha e gerar nova chave de recuperação.
  - Desbloqueio opcional pelo Windows Hello (rosto, digital ou PIN), com a chave protegida pela conta do Windows.
  - Backups criptografados com o bloqueio ativo, cada um com uma cópia do arquivo de chaves; ao ativar, os backups antigos da pasta de backups também são criptografados. Backups de uma chave anterior são restaurados com a senha da época.
  - Senha do arquivo de save: ao salvar, o arquivo pode ser protegido (AES-256-GCM, chave Argon2id); ao importar, o app pede a senha.
  - `docs/BLOQUEIO.md`.
- Fase 5 (backup e save):
  - Arquivo de save `.invsave` para sincronizar computadores sem servidor: "Salvar arquivo de save", "Importar save" e "Importar e gerar novo save", com nome padrão `Patrion_<PC>_<data>.invsave`.
  - Importação com prévia: registros novos, alterados e excluídos por tabela, conflitos (com a escolha da versão de cada lado), cadastros repetidos que serão unificados e possíveis operações duplicadas (só sinalizadas).
  - Mesclagem por registro com relógio lógico (HLC): importar o mesmo arquivo de novo não muda nada, um arquivo antigo não desfaz alterações, os dois PCs terminam iguais e relógios desacertados não fazem perder edições.
  - Ativos, instituições e contas cadastrados separadamente nos dois PCs viram um só, com as operações dos dois ligadas a ele.
  - Arquivo conferido por SHA-256 antes de importar; corrompido, alterado, de versão mais nova ou protegido por senha é recusado sem tocar no banco. Importação numa única transação: se algo falhar, nada muda.
  - Saves de versões anteriores do banco são convertidos na importação.
  - Tela Sincronização com os computadores sincronizados e o histórico; aviso no Início quando a última sincronização tem 7 dias ou mais.
  - Tela Backup: backup manual (na pasta de backups ou em outra pasta), lista dos backups e restauração com confirmação explícita e backup automático do estado atual antes. A restauração reabre o banco sem fechar o app.
  - Backups automáticos antes de importar um save e de restaurar, com retenção dos 10 mais recentes de cada tipo; backups manuais nunca são apagados. Todo backup é conferido e tem metadados (data, versão, SHA-256) num arquivo `.json` ao lado.
  - Banco no schema versão 3, com migração automática.
  - `docs/BACKUP.md` com o procedimento de recuperação; `docs/SINCRONIZACAO.md` com o formato do arquivo e as regras da mesclagem.
- Fase 4 (motor financeiro):
  - Juros simples e compostos, equivalência de taxas, taxa nominal e efetiva, bases de 252 dias úteis, /365, /360 e 30/360.
  - Calendário de dias úteis com os feriados nacionais (Carnaval, Sexta-feira Santa e Corpus Christi calculados pela Páscoa).
  - CDI e Selic acumulados na base 252, com percentual do indexador e taxa adicional.
  - XIRR com datas irregulares, TWR, retorno simples, acumulado, real e anualizado (CAGR), retornos por dia, mês e ano, e separação do efeito cambial.
  - Potências, logaritmos e exponenciais calculados com decimais exatos, sem ponto flutuante.
  - Dashboard: cards "Resultado total" e "Rentabilidade (TIR)", com o período e a explicação da metodologia.
  - Detalhe do ativo: card "Desempenho" com resultado e TIR com e sem proventos e antes de custos.
  - `docs/FORMULAS.md` com as fórmulas do motor financeiro.
- Fase 3 (carteira real):
  - Cadastro de instituições, contas (com arquivamento) e ativos de todas as classes, incluindo as características de títulos de renda fixa.
  - Todos os tipos de operação da SPEC §7: compra, venda, aporte, resgate, depósito, retirada, transferência entre contas (dinheiro ou custódia), dividendos, JCP, rendimentos de FII, juros, amortização, bonificação, desdobramento, grupamento, vencimento, taxas, impostos, retenções, reinvestimento e ajuste manual com justificativa.
  - Validação por tipo de operação, aviso de possível duplicata e recusa de alterações que deixariam uma posição negativa.
  - Preço unitário e saldo informados manualmente, sempre com a data de referência; sem preço, o valor de mercado aparece como "indisponível".
  - Posições recalculadas a partir das operações (preço médio com custos, lucro realizado, proventos, desdobramentos e grupamentos), e caixa por conta.
  - Telas: dashboard inicial (patrimônio, valor investido, valor de mercado, caixa, resultado, proventos, alocação por classe e instituição, maiores posições e vencimentos próximos), Carteira, Detalhe do ativo, Operações (busca, filtros e ordenação) e Cadastros.
  - Banco no schema versão 2, com migração automática a partir da versão 1.
  - Backup automático do banco antes de qualquer migração, com verificação de integridade e retenção dos 10 mais recentes. Se o backup falhar, o banco não é migrado.
  - `docs/FORMULAS.md` com as fórmulas de posição, valor de mercado e totais.
- Fase 2 (fundação):
  - Camadas do projeto (`core`, `domain`, `application`, `data`, `infrastructure`, `presentation`) com teste automático das regras de dependência.
  - Banco SQLite com Drift (schema versão 1: `dev_identity`, `dev_settings`, `shared_settings`), snapshot do schema e teste de schema.
  - Infraestrutura de sincronização: UUID v7, Hybrid Logical Clock, `device_id`, tombstones e repositório base que preenche os campos de sincronização.
  - Pastas de dados em `%APPDATA%\Patrion` e cache em `%LOCALAPPDATA%\Patrion\cache`, com `--data-dir` e `--cache-dir`.
  - Logs técnicos rotativos em `%APPDATA%\Patrion\logs` e erros por tipo (rede, dados, cálculo, interno).
  - Navegação lateral, temas claro e escuro (seguindo o Windows por padrão) e tela de Configurações com as pastas em uso.
  - Tela de erro quando o app não consegue iniciar.
  - Ícone do app (16 a 256 px) gerado a partir do símbolo.
  - CI no GitHub Actions: formatação, análise, testes e build Windows.
- Fase 1: projeto Flutter para Windows com app vazio (nome e subtítulo).
- Documentação: fontes de dados, decisões técnicas, modelo de dados.
- Proposta de símbolo vetorial do app (`assets/branding/patrion-simbolo.svg`).

### Problemas conhecidos

- O instalador e o app não são assinados digitalmente: o Windows SmartScreen mostra um aviso na primeira execução ("Mais informações" > "Executar assim mesmo").
- A atualização pelo app confere o SHA-256 publicado na própria Release: isso detecta um download corrompido ou incompleto, mas não protege contra uma Release adulterada por quem controlar a conta do GitHub (não há assinatura própria; DECISIONS D-80).
- O desbloqueio pelo Windows Hello ainda não foi testado num computador com o Hello configurado.
- Se outro programa já tiver sido escolhido no Windows para abrir arquivos `.invsave`, o Windows mantém essa escolha; use "Abrir com" > Patrion.
