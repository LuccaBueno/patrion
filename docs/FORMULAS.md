# Fórmulas financeiras

Estado em 17/10/2026 (Fase 4). Este documento descreve as fórmulas que o código usa hoje: posições (§1 a §3, Fase 3) e o motor financeiro da SPEC §9 (§4 a §10, Fase 4).

Toda fórmula daqui tem teste. Os casos de referência estão em `CASOS_DE_TESTE.md`.

## 0. Precisão e arredondamento (DECISIONS D-03)

- Valores, quantidades, preços, taxas e câmbio usam `Decimal`, nunca ponto flutuante.
- Divisões internas: 20 casas decimais, meio para o par (`DecimalMath.divide`, `lib/core/money/decimal_math.dart`). A divisão é feita só com inteiros (o resultado é o mesmo da fração exata arredondada), e `rescale` devolve a forma compacta do número, para cadeias longas de multiplicações (o índice do TWR de 10 anos) não crescerem a cada passo.
- Exibição: 2 casas para moeda, meio para cima (`Fmt.money`). Percentuais com 2 casas na tela.
- Somas, subtrações e multiplicações são exatas.

## 1. Posições e caixa (`PortfolioCalculator`, `lib/domain/portfolio/portfolio_calculator.dart`)

As posições não são gravadas: são recalculadas a partir de todas as operações vivas sempre que algo muda. Por isso, editar uma operação antiga atualiza tudo o que vem depois dela (SPEC §7).

Séries diárias (evolução patrimonial, proventos sugeridos) usam o mesmo motor de forma incremental (`PortfolioEngine`, `PortfolioCalculator.statesAt`; REVISAO I-7): as operações são ordenadas uma vez e aplicadas dia a dia, e o estado de cada data é o mesmo de recalcular tudo até ela (teste com 10 anos de operações).

### 1.1 Ordem de processamento

1. Data da operação (`trade_date`).
2. No mesmo dia, o grupo do tipo (`OperationType.sameDayRank`; REVISAO I-2, 05/12/2026), para que o preço médio e o lucro realizado não dependam da ordem de digitação:
   1. bonificação, desdobramento e grupamento (ver abaixo);
   2. entradas: compra, aporte, reinvestimento, ajuste manual e depósito;
   3. saída de transferência;
   4. entrada de transferência (as duas pontas têm a mesma data, então a entrada sempre recebe o custo levado pela saída);
   5. proventos, amortização, custos, impostos e retirada;
   6. venda e resgate;
   7. vencimento.
3. Dentro do mesmo grupo, a ordem de criação (`id`, UUID v7).

A importação da B3 usa a mesma ordem (§15).

**Eventos em ações e a data ex** (ajuste de 05/12/2026): quem compra na data ex não tem direito ao evento, e quem vende na data ex já vende ações novas. A operação do evento tem a **data ex** (a sugerida pelos eventos pendentes, §12.1, e a informada no editor, cujo campo se chama "Data ex" nesses tipos) ou a data do crédito ou débito na Movimentação da B3 (§15), que é a data ex ou depois. Por isso o evento vale **antes** de todas as operações do seu dia: aplica-se à posição do fim da véspera (a data com ou depois). A fonte de eventos da B3 traz a **data com** (`lastDatePrior`); a data ex é calculada como o dia útil seguinte (`B3EventsProvider`). Exemplo (teste): 100 cotas; na data ex, compra de 50 e venda de 30, e o desdobramento 1:2: ficam 100 × 2 + 50 − 30 = 220.

### 1.2 Notação

Para cada operação: `V` = valor bruto (o informado ou quantidade × preço unitário), `C` = custos + impostos informados, `L = V − C` (líquido). Para cada posição (conta + ativo): `Q` = quantidade, `K` = custo total, `R` = lucro realizado.

Preço médio: `PM = K ÷ Q` (só quando `Q > 0`).

### 1.3 Efeito de cada tipo

| Tipo | Posição | Caixa da conta |
|---|---|---|
| Compra, aporte, reinvestimento | `Q += q`; `K += V + C` | `−(V + C)` |
| Venda; resgate com quantidade | `B = K × q ÷ Q`; `Q −= q`; `K −= B`; `R += L − B` | `+L` |
| Resgate sem quantidade | `f = min(1, V ÷ S)`, com `S` = último saldo informado até a data (ou `K`, se não houver); `B = K × f`; `K −= B`; `R += L − B`; se `f = 1`, `Q = 0` | `+L` |
| Depósito | — | `+V` |
| Retirada | — | `−(V + C)` |
| Transferência de dinheiro | — | origem `−(V + C)`; destino `+L` |
| Transferência de ativo (custódia) | origem: `B = K × q ÷ Q`, `Q −= q`, `K −= B` (sem lucro); destino: `Q += q`, `K += B` | origem `−C` |
| Dividendo, JCP, rendimento de FII, juros | proventos brutos `+= V`, líquidos `+= L`; `PM` não muda | `+L` |
| Amortização | `A = min(V, K)`; `K −= A`; `R += L − A` | `+L` |
| Bonificação | `Q += q`; `K += V` (custo atribuído, se informado) | `−C` |
| Desdobramento e grupamento (de `a` para `b`) | `Q = Q × b ÷ a` (`Splits.apply`, 20 casas, meio para o par); `K` não muda | `−C` |
| Vencimento | `R += L − K`; `Q = 0`; `K = 0` | `+L` |
| Taxa, imposto, retenção | — | `−(V + C)` |
| Ajuste manual com ativo | `Q += q`; `K += V` (podem ser negativos) | — |
| Ajuste manual sem ativo | — | `+V` (pode ser negativo) |

Convenções brasileiras (SPEC §9): o preço médio inclui os custos de compra; proventos não alteram o preço médio; custos de venda reduzem o valor recebido; desdobramento e grupamento mantêm o custo total.

### 1.4 Inconsistências sinalizadas

- Venda, resgate ou transferência maior que a posição na data (`oversold`).
- Entrada de transferência sem a ponta de saída.
- Ativo inexistente; moeda da operação diferente da moeda da posição.

O serviço de operações recusa gravar, editar ou excluir uma operação que crie uma inconsistência nova.

### 1.5 Day trade (`DayTrade`, `Position.dayTradePnl`; REVISAO I-2, 05/12/2026)

Day trade é a compra e a venda do mesmo ativo, na mesma conta, no mesmo dia. Ele é apurado à parte e **não passa pelo estoque**: não muda o preço médio do que fica na carteira.

- Só entram compras e vendas (`buy` e `sell`) com quantidade. Aporte, resgate e reinvestimento (fundos) ficam de fora.
- No dia, com `Bq` e `Bk` = quantidade e custo (valor + custos) das compras, e `Sq` e `SL` = quantidade e valor líquido (valor − custos) das vendas: quantidade de day trade `D = min(Bq, Sq)`; custo `Bk × D ÷ Bq`; receita `SL × D ÷ Sq`; resultado = receita − custo. São os preços médios do dia, então o resultado não depende da ordem das operações.
- As vendas do dia são apuradas juntas, na primeira delas: a quantidade `D` sai da posição pelo custo médio das compras do dia, e o resto das vendas, `Sq − D`, sai do estoque pelo preço médio (§1.3), com a receita restante `SL × (Sq − D) ÷ Sq`. Se `Bq > Sq`, a sobra das compras fica no estoque pelo custo médio das compras do dia.
- O resultado do day trade entra no lucro realizado da posição (`realizedPnl`) e também fica separado em `dayTradePnl`. `PortfolioState.dayTrades` guarda um registro por conta, ativo e dia, base para a apuração do IR (N-2).
- Eventos em ações vêm antes das compras do dia (§1.1), então não interferem. Uma saída de transferência no meio do dia interrompe o casamento: as vendas depois dela saem do estoque.
- O casamento é por conta (corretora), como na definição da Receita (§1.6). Na visão por CPF, os resultados do day trade de todas as corretoras são somados.

Exemplo (teste): estoque de 100 a R$ 10; no dia, compra de 100 a R$ 12 e venda de 150 a R$ 13. Day trade de 100: 100 × (13 − 12) = R$ 100. As outras 50 saem do estoque: 50 × (13 − 10) = R$ 150. Ficam 50 cotas a R$ 10, e o lucro realizado é R$ 250, qualquer que seja a ordem de digitação.

### 1.6 Apuração por CPF (`PositionScope.taxpayer`, `TaxLedger`, `RealizedReport`; `lib/domain/tax/realized_report.dart`; REVISAO I-3, 06/12/2026)

A Receita apura o ganho de capital com **um único preço médio por ativo para o CPF**, somando todas as corretoras. O motor da §1 tem duas visões, com as mesmas regras e a mesma ordem:

- **Por corretora** (`PositionScope.account`, o padrão): uma posição por conta e ativo. É o que a Carteira e o Painel mostram.
- **Por CPF** (`PositionScope.taxpayer`): nas classes de renda variável e cripto (ações, FII, ETF, BDR, ações, ETFs e REITs do exterior, cripto), as posições de todas as contas viram uma só (conta `*`), com custo e quantidade somados. Renda fixa, Tesouro, produtos bancários e caixa continuam por conta, porque cada aplicação tem o seu custo. O caixa continua por conta.

Na visão por CPF:

- O preço médio de um ativo é `Σ custo ÷ Σ quantidade` de todas as contas, e toda venda (de qualquer corretora) baixa o custo por ele.
- O day trade continua casado **dentro de cada corretora** (compra e venda do mesmo ativo, no mesmo dia, na mesma instituição intermediadora, IN RFB 1.585/2015, art. 65, § 1º). Compra numa corretora e venda em outra no mesmo dia não é day trade: a venda sai do estoque do CPF.
- Transferência entre corretoras sai e entra pelo mesmo custo médio, então não muda o preço médio.

Cada resultado realizado (venda, resgate, amortização, vencimento e a parte de day trade) vira um `Realization` com conta, ativo, data, quantidade, valor líquido recebido, custo baixado e se é day trade. `RealizedReport` soma por moeda, por mês, por ativo e por conta, separando "operações comuns" (swing trade) e day trade. A soma por conta é igual ao `realizedPnl` das posições (teste).

Exemplo (teste): 100 a R$ 10 na corretora A e 100 a R$ 20 na B; venda de 100 a R$ 25 na B. Por corretora, o custo é R$ 2.000 e o lucro R$ 500. Por CPF, o preço médio é R$ 15, o custo R$ 1.500 e o lucro R$ 1.000; ficam 100 a R$ 15 no CPF.

Auxílio ao preenchimento, não orientação fiscal: não aplica alíquotas, a isenção de vendas até R$ 20 mil, a compensação de prejuízos nem o IRRF (N-2).

## 2. Valor de mercado (`PortfolioValuator`)

Para a data de hoje (`asOf`), conforme a fonte de preço do ativo:

**Ativo com preço informado** (`price_source = manual`):

1. Se há saldo informado para a conta e o ativo, vale o mais recente com data ≤ `asOf`.
2. Senão, `valor = Q × P`, com `P` = preço unitário informado mais recente com data ≤ `asOf`.

**Ativo com cotação automática** (`price_source = market`): vale o mais recente entre o saldo informado, o preço informado e o preço de mercado (§2.1). Na mesma data, vale o informado pelo usuário. Com o preço de mercado, `valor = Q × P` e a posição guarda a fonte, a data, o tipo e o atraso do preço.

Em todos os casos:

3. Sem preço nem saldo: **indisponível** (regra 1). O valor nunca é estimado pelo custo.
4. Preço ou saldo em moeda diferente da posição é ignorado (o valor da posição não é convertido).
5. Saldo com data anterior à última operação da posição é marcado como desatualizado.

### 2.1 Preço de mercado (`MarketPricing`, `MarketPriceBook`; `lib/domain/market/market_price.dart`)

Montado só com o que está guardado no banco (sem rede):

- **Candidatos**: as cotações guardadas do ativo (uma por fonte) e o último fechamento guardado (`mkt_prices`, tipo fechamento, preço bruto da fonte).
- **Escolha**: vale a data de referência mais recente; na mesma data, a de instante mais novo. A data de uma cotação é o dia do instante dela no horário de Brasília (UTC−3).
- **COTAHIST**: o preço vem por lote de `fator de cotação` ações; preço unitário = fechamento ÷ fator.
- **Tesouro Direto**: o título cadastrado é ligado ao do Tesouro Transparente pelo produto (Selic, Prefixado, IPCA+, com ou sem juros semestrais, Renda+, Educa+) e pelo vencimento. Só com uma correspondência única; o preço é o PU de venda da manhã (o que o Tesouro paga no resgate antecipado), ou o PU base se faltar.
- **Desatualizado**: a data de referência é anterior ao último dia útil (calendário B3) antes de hoje; em cripto, que não fecha, anterior a ontem. O valor continua aparecendo, com a data e um ícone.

### 2.2 Indicadores derivados (`MarketIndicators`, `lib/domain/market/market_indicators.dart`)

- **CDI anualizado**: `(1 + d ÷ 100)^252 − 1`, com `d` = último CDI diário publicado (% ao dia). Exemplo: 0,055131% a.d. → 14,90% a.a.
- **IPCA em 12 meses**: `∏(1 + mᵢ ÷ 100) − 1` sobre os 12 meses terminados no último mês publicado. Se faltar algum mês, fica **indisponível** (nada é preenchido). Exemplo: 0,5% em 12 meses → 6,1678%.

### 2.3 Patrimônio total em reais (`ConsolidatedEquity`)

`Σ patrimônio(moeda) × câmbio(moeda)`, com o patrimônio em reais somado sem conversão e o câmbio mais recente guardado de cada moeda contra o real (PTAX de fechamento; na mesma data, a PTAX antes da referência do BCE), pelo valor de venda (ou de compra, se faltar o de venda). Arredondado a 2 casas, meio para cima. Se faltar o câmbio de alguma moeda, o total fica **indisponível**; é **parcial** se algum patrimônio somado for parcial. Os totais por moeda (§3) continuam sem conversão.

### 2.4 Carteira por ativo e variação do preço (`Holdings`, `lib/domain/portfolio/holdings.dart`; `MarketPricing.withReferences`)

- Cada ativo soma as posições de todas as contas: quantidade, **total aplicado** (custo da posição atual, com custos de compra), **valor da posição** (soma dos valores de mercado; **indisponível** se alguma conta não tem preço nem saldo), lucro realizado e proventos.
- **Preço médio** = total aplicado ÷ quantidade (20 casas, half-even).
- **Valorização** = (cotação atual − preço médio) ÷ preço médio. Sem preço unitário (avaliação por saldo): valor da posição ÷ total aplicado − 1. Não inclui proventos.
- **Lucro em R$** = (valor da posição − total aplicado) + lucro realizado.
- **% da carteira** = valor da posição ÷ soma dos valores das posições com preço na mesma moeda.
- **Variação do dia**: por unidade, cotação atual − último fechamento guardado **antes** da data da cotação; na posição, quantidade × essa diferença; em %, a diferença ÷ o fechamento. **Variação no mês**: o mesmo contra o último fechamento até o fim do mês anterior. Os fechamentos são os brutos guardados (COTAHIST e outros), por unidade (`unitClose`), dos últimos 45 dias. Sem o fechamento de referência, a variação é **indisponível** (nunca estimada). O fechamento da variação do dia precisa ser o do **pregão imediatamente anterior** à data da cotação (cripto: o dia anterior; B3 e demais: o dia útil anterior pelo calendário brasileiro; NYSE e Nasdaq: até 4 dias corridos antes). Com o histórico atrasado (app dias fechado, fechamentos ainda chegando), o ativo fica sem a variação do dia e o "Hoje" do Painel aparece como parcial, em vez de mostrar a variação de vários dias como se fosse do dia (regra 1; correção de 28/11/2026).
- **Compras e vendas no dia da cotação** (`DayMove`, `DayActivity`; REVISAO I-1, 05/12/2026): a compra feita no dia não estava na carteira ontem, então parte do **preço pago**, e a venda do dia termina no **preço de venda**. Com `Q` = quantidade de hoje, `P` = cotação, `F` = fechamento anterior, `B` e `VB` = quantidade e valor bruto (quantidade × preço, sem custos) das compras, aportes e reinvestimentos do dia, `S` e `VS` = o mesmo das vendas e resgates do dia: **variação** = `(Q − B) × (P − F) + (B × P − VB) + (VS − S × F)`; **base** = `(Q − B + S) × F + VB`. Sem negociação no dia, fica `Q × (P − F)` sobre `Q × F`. A conta soma as contas do ativo, inclusive a conta encerrada por uma venda de tudo no dia. Se as negociações são de uma data **depois** da cotação (por exemplo, cotação de ontem e compra de hoje), vale a quantidade de antes delas, `Q − B + S`. Exemplo: fechamento 28, compra hoje de 100 a 30, cotação 30: variação 0 (antes, +200). Bonificações, desdobramentos e transferências do dia entram na quantidade da véspera.
- **Ordem da lista**: com posição, pelo valor da posição, decrescente (sem cotação, pelo total aplicado; outras moedas convertidas pelo câmbio mais recente guardado, só para ordenar); ativos com zero cotas no fim, pelo código.

### 2.5 Gráfico do ativo e preço ajustado (`PriceSeries`, `lib/domain/market/price_series.dart`; M-07)

- **Fechamentos**: o preço publicado de cada pregão, por unidade (`unitClose`, que divide pelo fator de cotação), um por data.
- **Preço ajustado por proventos e eventos** (tipo "calculado"; nunca é o preço negociado): para trás, cada preço anterior à data ex de um evento é multiplicado pelo fator do evento; os fatores se acumulam, e o último preço não muda.
  - provento em dinheiro (dividendo, JCP, rendimento de FII, amortização, outros) de valor `D` por ação: `1 − D ÷ P`, com `P` o último fechamento antes da data ex (a data com). JCP pelo valor bruto;
  - desdobramento, grupamento ou bonificação de multiplicador `q` (2 num 1:2; 0,1 num grupamento 10:1; 1,1 numa bonificação de 10%): `1 ÷ q`;
  - ficam de fora: eventos suspeitos, sem valor ou fator, fora da série e proventos com `D ≥ P`.
  - Exemplo real (BBAS3, desdobramento 1:2 em 16/04/2024): 56,46 em 15/04 vira 28,23; 27,91 em 16/04 fica igual. Sem o ajuste, a queda de −50,6% aparece no gráfico com um aviso.
- **Saltos suspeitos**: variação de pregão para pregão a partir de −40% ou +66,7% sem evento em ações com data ex entre o dia seguinte ao primeiro pregão e três dias depois do segundo. O gráfico avisa; o ajuste não corrige (`FONTES_DE_DADOS.md` §1).
- **Período**: a partir de hoje menos 31, 183, 366, 1.827 ou 3.653 dias (1M a 10A), ou a série toda; disponível se o primeiro fechamento for até 10 dias depois do início. **Variação do período** = último ÷ primeiro − 1; máxima e mínima com as datas.

## 3. Totais do dashboard (`PortfolioSummary`)

Calculados separadamente para cada moeda (o total em reais está em §2.3):

- Valor investido = Σ `K` das posições abertas.
- Valor de mercado = Σ valor das posições com preço ou saldo.
- Caixa = Σ caixa das contas na moeda.
- Patrimônio = valor de mercado + caixa, com o **controle de caixa ligado**. Com ele desligado (padrão desde a 1.1.0, DECISIONS D-44), o caixa não entra: **patrimônio = valor de mercado das posições**, e dinheiro parado entra como um ativo da classe Caixa com saldo informado. É **parcial** quando há posições sem preço; o custo delas aparece à parte. A TIR e o resultado não dependem do controle de caixa (compras e vendas são sempre fluxos).
- Resultado não realizado = valor de mercado − custo das posições com valor de mercado.
- Retorno simples = resultado não realizado ÷ custo das posições com valor de mercado. Não inclui proventos e não é TWR nem MWR (para esses, ver §8 e §10).
- Lucro realizado e proventos = soma de todas as posições, inclusive encerradas.
- Alocação = valor de mercado de cada grupo (mais o caixa, na alocação por classe) ÷ total. Posições sem preço ficam fora.

### 3.1 Painel (`DashboardMetrics`, `lib/domain/portfolio/dashboard_metrics.dart`; M-04)

- **Ganho total** (definição única, M-12; Painel, gráfico em "Tudo" e Carteira) = **patrimônio − total aplicado + proventos recebidos** = resultado total (§10: realizado + não realizado + proventos, líquidos). O lucro das vendas já está dentro, porque a venda sai do aplicado; aportes não são ganho. Só com os ativos que têm valor: com posição sem preço, patrimônio, aplicado e ganho ficam **parciais** (sem esses ativos), e a tela diz isso. **Ganho %** = ganho total ÷ dinheiro aportado (compras e aportes, com custos, desde o início, dos mesmos ativos).
- **Total aplicado** = aportes (compras com custos, inclusive o saldo inicial) − resgates (vendas líquidas de custos).
- **Ganho no período** (gráfico, períodos que não são "Tudo"): `(patrimônio no fim − patrimônio no dia-base) − (aplicado no fim − aplicado no dia-base) + proventos depois do dia-base`. Em "Tudo", o dia-base é antes da primeira operação (patrimônio e aplicado zero): é o ganho total.
- **Rótulos de período**: quando os registros começam depois do início pedido (por exemplo, "no ano" com a primeira operação em outubro), o rótulo diz a data real: "desde <data da primeira operação>, início dos registros".
- **Variação do dia da carteira** = Σ variação do dia de cada ativo (§2.4, com as compras e vendas do dia) dos ativos com cotação de mercado e fechamento anterior guardado; em %, ÷ Σ base do dia desses ativos (quantidade da véspera × fechamento anterior + valor pago nas compras do dia). Ativos sem a variação ficam fora e o valor aparece como **parcial**; sem nenhum, **indisponível**.
- **Aportes do mês** = Σ (valor + custos) das compras, aportes e reinvestimentos com data no mês, na moeda; **no ano**, do 1º de janeiro até hoje. A compra de **saldo inicial** (cadastro rápido) conta, na data informada (M-12; antes não contava). **Vendas** = Σ (valor − custos) de vendas e resgates. **Proventos** = Σ (valor − custos) de dividendos, JCP, rendimentos e juros, pela data registrada.
- **Distribuição** = §3 (alocação), por ativo, classe, setor (do cadastro; sem setor, "Sem setor informado") e instituição. Até 7 fatias; o resto vira "Outros".
- **Maiores altas e baixas** = ativos com a variação do dia (ou do mês, §2.4) calculada, ordenados pela variação %; cada um mostra a data do fechamento de referência.

### 3.2 Evolução patrimonial (`WealthHistory`, `lib/domain/portfolio/wealth_history.dart`; M-09)

- Um ponto por dia útil (e por dia com operação), da primeira operação até hoje, em reais.
- **Patrimônio do dia** = soma, por ativo, da quantidade no fim do dia (o motor de posições até a data, §1) × o último fechamento até a data (`unitClose`), ou o preço ou saldo informado mais recente, pelas mesmas regras da Carteira (§2 e §2.1); outras moedas pelo câmbio do dia (último até a data; PTAX antes da referência do BCE). O último dia usa os valores do retrato da Carteira: os números finais são os mesmos.
- **Total aplicado** = Σ compras, aportes, reinvestimentos e ajustes manuais (valor + custos) − Σ vendas, resgates, amortizações e vencimentos (valor − custos), acumulados. Proventos não entram (saem da carteira; o patrimônio não inclui o caixa). **Ganho** = patrimônio − aplicado; em % sobre o aplicado.
- **Ativo sem preço num dia** (comprado antes do primeiro fechamento guardado, ou com preço informado só depois): fica fora do patrimônio e do aplicado até o primeiro preço; então entra com o aplicado acumulado até ali e, no TWR, como um aporte do próprio valor (sem retorno inventado). **Sem nenhum preço até hoje**: fora da evolução (o gráfico diz quais).
- **TWR** (§8.3) com os fluxos do dia no fim do dia: `antes = patrimônio − (aportes − resgates) − diferença da compra + proventos`, fator `antes ÷ patrimônio da véspera`. Os proventos contam como retorno (saem como retirada). Dia que começa com a carteira vazia não tem retorno: o índice começa no fechamento do primeiro dia, e a diferença entre o preço pago e esse fechamento fica no ganho, não no TWR. **Rentabilidade no ano** = TWR de 31/12 do ano anterior até hoje.
- **Diferença da compra** = valor de fim do dia da quantidade líquida comprada no dia (compras − vendas do dia) − o custo dela (com custos da operação). A compra é um subperíodo próprio: o capital da véspera rende `antes ÷ patrimônio da véspera`, e o capital depois do aporte rende `patrimônio ÷ (patrimônio − diferença)`. Exemplo: carteira de R$ 1.100 que fecha em R$ 1.200 e compra por R$ 340.000 um ativo que fecha em R$ 430.000: `1200 ÷ 1100 × 431200 ÷ 341200` (+51,7%), e não `91200 ÷ 1100` (82,9×). Compra pelo fechamento não tem diferença. Vendas não precisam disso: o capital da véspera já inclui o ativo vendido. Ativo avaliado por saldo informado não tem preço unitário e fica sem a diferença.

### 3.3 Comparação com índices (`IndexLevels`, `Benchmark`, `lib/domain/finance/benchmark.dart`; M-09)

- **Nível do índice** por data: CDI = Π(1 + taxa diária ÷ 100) dos dias úteis publicados; IPCA = Π(1 + variação mensal ÷ 100), com cada mês distribuído de forma geométrica pelos dias corridos (`(1 + v)^(1/dias)` por dia; o último dia do mês fica exato) e parado depois do último mês publicado; Ibovespa = os próprios pontos de fechamento. Sem dado num dia, vale o nível anterior.
- **Em R$, "os mesmos aportes no índice"** (hipotético): `S(d) = S(d−1) × nível(d) ÷ nível(d−1) + (aplicado(d) − aplicado(d−1))`. Só existe se o índice cobre o primeiro dia da carteira. Os proventos não entram (como no patrimônio).
- **Em %**: carteira = TWR do período; índice = nível(fim) ÷ nível(início) − 1; os dois começam em 0% no início do período. A diferença aparece em pontos percentuais.
- Exemplo (teste): aportes de 1.000 no dia 1 e 1.200 no dia 3, CDI fictício de 1% ao dia: 1.000; 1.010; 2.220,10; 2.242,301.

### 3.4 Rentabilidade por período e mês a mês (`ReturnTable`, `PeriodPerformance`, `lib/domain/portfolio/performance_report.dart`; F8)

Tudo sai do índice do TWR da evolução patrimonial (§3.2), com os proventos como retorno.

- **Mês e ano** (§8.4): `índice no último ponto do mês (ou do ano) ÷ índice no último ponto antes dele − 1`. Mês sem nenhum ponto fica em branco. O primeiro mês e o primeiro ano começam no primeiro ponto (parciais); o ano corrente vai até o último ponto. **Acumulado** do ano = `índice no fim do ano ÷ índice no primeiro ponto − 1`.
- **CDI do ano**: crescimento do nível do CDI (§3.3) entre a mesma base e o mesmo fim do retorno do ano (o último ponto do ano anterior, ou o primeiro ponto, até o último ponto do ano). **% do CDI** = `TWR do ano ÷ CDI do ano` (só com CDI positivo).
- **Período** (1M a 10A, YTD, Tudo, personalizado): dia-base = hoje menos o período (YTD: 31/12 do ano anterior; personalizado: a véspera do primeiro dia escolhido); o retorno conta do fim do dia-base (o último ponto até ele) até o último ponto. Um período só aparece se a carteira já existia no dia-base.
- **CDI e IPCA do período**: `nível(até) ÷ nível(base) − 1`, onde `até` = o fim do período ou, se ele ainda não foi publicado, o último dia publicado (a tela diz até quando). **Sem nenhum dia publicado depois do dia-base**, o índice do período é **indisponível** com o motivo (o CDI de cada dia sai no dia útil seguinte; o IPCA, por volta do dia 10 do mês seguinte), nunca 0%. Sem o índice, o retorno real também fica indisponível. **Retorno real** = `(1 + TWR) ÷ (1 + IPCA) − 1` (§8.1).
- **CAGR** (só em períodos de mais de 366 dias): `(1 + TWR)^(365 ÷ dias) − 1`.
- **TIR do período** (§7): fluxos = `−patrimônio` no fim do dia-base, `proventos − (aportes − resgates)` em cada dia seguinte e `+patrimônio` no último dia. Em menos de 365 dias, mostrada como o equivalente do período (`(1 + taxa)^(dias ÷ 365) − 1`), porque anualizar prazos curtos exagera o resultado. **Só com 30 dias ou mais** entre o dia-base e o fim (M-12): em poucos dias, a taxa que equilibra os fluxos não tem significado; antes disso, indisponível com o motivo (o mesmo vale para a TIR do Painel, contada da primeira operação).
- Exemplos (testes): +10% em jan, fev e dez de 2025 dão 33,1% no ano e, com CDI de 10%, 331% do CDI; o caso de `CASOS_DE_TESTE.md` §6 dá TWR −1,00% e TIR −3,7093% a.a.

### 3.5 Benchmarks (`BenchmarkComparison`, `IndexLevels`; `lib/domain/finance/benchmark_comparison.dart` e `benchmark.dart`; F8)

- **Nível de cada índice** pela unidade publicada (§3.3): taxa diária (CDI, Selic) = Π(1 + taxa ÷ 100); variação mensal (IPCA, IGP-M) = Π(1 + v ÷ 100), distribuída pelos dias do mês e parada no último mês publicado; pontos (Ibovespa, IFIX, S&P 500, Nasdaq) e preço (Bitcoin em US$) = o próprio valor. Sem dado num dia, vale o último até a data.
- **Índices em dólar** (Bitcoin, S&P 500, Nasdaq) em reais, calculado: `nível_R$(d) = nível_US$(d) × PTAX(d)`, com a PTAX de venda do último dia útil até `d`. Datas antes da primeira PTAX ficam de fora. O retorno em dólar aparece ao lado, e `(1 + r_R$) = (1 + r_US$) × (1 + r_câmbio)` (§9).
- **Intervalo**: do fim do dia-base do período (o mesmo da Rentabilidade, §3.4) até `fim = mín(último dia do período, último dia com dado do índice)`. O índice precisa ter dado até o dia-base; senão fica indisponível, com a data desde quando há dados.
- **Retorno acumulado** = `nível(fim) ÷ nível(base) − 1`; **ao ano** (só acima de 366 dias) = `(1 + acumulado)^(365 ÷ dias) − 1`; **carteira** = TWR do mesmo intervalo (base até `fim`); **diferença** = carteira − índice, em pontos percentuais.
- **Série normalizada** (gráfico): `100 × nível(d) ÷ nível(base)`, com 100 no dia-base; a carteira usa o índice do TWR.
- Exemplos (testes): Ibovespa de 100 a 110 com a carteira de 1.000 a 1.200: índice +10%, carteira +20%, diferença +10 p.p.; Bitcoin de US$ 100 a 110 com a PTAX de 5,00 a 5,50: +21% em reais e +10% em dólar; CDI de 21% em 731 dias: 9,99% ao ano.

## 4. Potências, logaritmos e exponenciais (`DecimalMath`, DECISIONS D-26)

- `ln x`, `e^x` e `b^e` com expoente fracionário são calculados sem ponto flutuante: ponto fixo com 60 casas internas, resultado com 20 casas, meio para o par.
- `b^e` com `e` inteiro: multiplicações sucessivas (aceita base negativa). Com `e` fracionário: `e^(e × ln b)`, só para `b > 0`.
- `ln`, `exp` e `pow` lançam erro nos casos indefinidos (`ln 0`, `0^−1`, base negativa com expoente fracionário).

## 5. Juros e bases de contagem (`Interest`, `BusinessCalendar`; `lib/domain/finance/`)

Taxas em fração (0,12 = 12%).

| Conceito | Fórmula |
|---|---|
| Juros simples | `M = PV × (1 + i × n)` |
| Juros compostos | `M = PV × (1 + i)^n` (`n` pode ser fracionário) |
| Taxa equivalente | `i_destino = (1 + i_origem)^(p_origem ÷ p_destino) − 1`, com `p` = períodos por ano (12% a.a. → a.m.: `1,12^(1/12) − 1`) |
| Nominal → efetiva | `(1 + j ÷ m)^m − 1`, com `m` capitalizações por ano |
| Efetiva → nominal | `m × ((1 + i)^(1/m) − 1)` |
| Fator de uma taxa anual entre duas datas | `(1 + i)^(dias ÷ dias do ano)`; linear: `1 + i × dias ÷ dias do ano` |

Bases (`DayCount`):

| Base | Dias | Dias do ano |
|---|---|---|
| `bus252` | dias úteis de `início` (incluído) a `fim` (excluído) | 252 |
| `act365` | dias corridos | 365 |
| `act360` | dias corridos | 360 |
| `30_360` | 30E/360: `360 × Δano + 30 × Δmês + (d₂ − d₁)`, com dia 31 → 30 | 360 |

Uma taxa anual nunca é dividida por 365 como regra geral: o prazo é convertido pela base do instrumento.

Calendário de dias úteis (`BusinessCalendar.brazil`): segunda a sexta, menos os feriados nacionais do calendário da ANBIMA:

- fixos: 1/1, 21/4, 1/5, 7/9, 12/10, 2/11, 15/11, 20/11 (a partir de 2024) e 25/12;
- móveis, contados da Páscoa (algoritmo de Meeus/Jones/Butcher): segunda e terça de Carnaval (−48 e −47 dias), Sexta-feira Santa (−2) e Corpus Christi (+60).

Feriados estaduais e municipais não entram. Datas extraordinárias podem ser acrescentadas.

## 6. CDI e Selic (`IndexAccrual`)

- Fator diário de uma taxa anual `r` (base 252) a `p` do indexador: `1 + p × ((1 + r)^(1/252) − 1)`.
- Acumulado de uma série diária (uma taxa por dia útil): produto dos fatores diários.
- Taxa constante por `du` dias úteis: a 100%, `(1 + r)^(du/252)`; com outro `p`, fator diário`^du`.
- Taxa adicional (CDI + s): o fator do indexador é multiplicado por `(1 + s)^(du/252)`.
- Precisão total. Os truncamentos da B3 (fator diário com 8 casas, acumulado com 16) não são aplicados; a diferença fica abaixo de um centavo em valores usuais.

Exemplo (`CASOS_DE_TESTE.md` §4): 10,65% a.a. por 21 dias úteis → `1,1065^(21/252) − 1 = 0,846915%`; R$ 1.000,00 → R$ 1.008,47.

## 7. XIRR (`Xirr`, `lib/domain/finance/cash_flow.dart`)

Fluxos do ponto de vista do investidor: negativo quando o dinheiro sai (compra, aporte), positivo quando volta (venda, provento, valor final).

`Σ Fᵢ ÷ (1 + r)^((dᵢ − d₀) ÷ 365) = 0`

- Dias corridos ÷ 365, a convenção do XIRR do Excel (`CASOS_DE_TESTE.md` §5: 366 dias dão 9,9714% a.a., não 10%).
- Fluxos da mesma data são somados antes de resolver (REVISAO I-7): o valor presente não muda e cada avaliação custa uma conta por data, não por operação. As trocas de sinal são contadas depois da soma.
- Solução: o valor presente é avaliado numa grade de −99% a 100.000% a.a.; no intervalo com troca de sinal mais perto de 10%, Newton protegido por bisseção até a taxa variar menos de 10⁻¹².
- Sem fluxos positivos e negativos, ou com todos na mesma data: sem solução ("indisponível").
- Fluxos com mais de uma troca de sinal podem ter mais de uma TIR: o resultado é sinalizado (`multipleSignChanges`).

## 8. Retornos (`Returns`, `Twr`, `PeriodReturns`; `lib/domain/finance/returns.dart`)

Toda métrica de retorno tem uma metodologia (`ReturnMethod`), e a tela diz qual está mostrando.

### 8.1 Simples, acumulado e real

- Simples: `final ÷ inicial − 1`.
- Acumulado: `Π(1 + rᵢ) − 1`.
- Real: `(1 + nominal) ÷ (1 + inflação) − 1`.

### 8.2 Anualização e CAGR

- Anualizar um retorno do período: `(1 + r)^(base ÷ dias) − 1`, com base 365 (dias corridos, padrão) ou 252 (dias úteis).
- Desanualizar: `(1 + a)^(dias ÷ base) − 1`.
- CAGR: `(final ÷ inicial)^(365 ÷ dias) − 1`.
- Não anualiza com prazo zero nem com retorno ≤ −100%.

### 8.3 TWR

Pontos com o valor da carteira no fim do dia antes do fluxo (`Vᵢ`) e o fluxo externo do dia (`Fᵢ`: aporte +, retirada −):

`TWR = Π (Vᵢ ÷ (Vᵢ₋₁ + Fᵢ₋₁)) − 1`

- Subperíodo sem capital (valor anterior e atual zero) é pulado.
- Valor que surge do zero sem aporte: retorno indefinido ("indisponível").
- Exemplo (`CASOS_DE_TESTE.md` §6): `1100 ÷ 1000 × 1890 ÷ 2100 − 1 = −1,00%`, enquanto o MWR dos mesmos fluxos é −3,7093% a.a. O TWR mede os ativos; o MWR mede o investidor, que aportou mais antes da queda.

### 8.4 Retornos diários, mensais e anuais

A partir do índice do TWR (1 no primeiro ponto, multiplicado pelo fator de cada subperíodo): retorno do período = `índice no último ponto do período ÷ índice no último ponto antes dele − 1`. O primeiro período começa no primeiro ponto (pode ser parcial).

## 9. Câmbio (`FxDecomposition`)

`(1 + r_BRL) = (1 + r_ativo) × (1 + r_câmbio)`, então `r_BRL = r_ativo + r_câmbio + r_ativo × r_câmbio`.

- `r_ativo`: retorno na moeda original.
- `r_câmbio`: variação da cotação da moeda em BRL.
- Efeito cruzado: `r_ativo × r_câmbio`.

Exemplo (`CASOS_DE_TESTE.md` §7): US$ 100 → 110 e câmbio 5,00 → 5,50: ativo 10%, câmbio 10%, cruzado 1%, total em BRL 21%.

## 10. Desempenho de ativos e da carteira (`PerformanceCalculator`, `lib/domain/portfolio/performance.dart`)

Fluxos do investidor por ativo (somando todas as contas) ou por moeda (todos os ativos da moeda). `V` = valor bruto, `C` = custos + impostos.

| Operação | Líquido | Bruto (antes de custos) | Sem proventos |
|---|---|---|---|
| Compra, aporte, reinvestimento | `−(V + C)` | `−V` | igual ao líquido |
| Venda, resgate, amortização, vencimento | `+(V − C)` | `+V` | igual ao líquido |
| Dividendo, JCP, rendimento, juros | `+(V − C)` | `+V` | fora |
| Taxa, imposto, retenção do ativo | `−(V + C)` | fora | igual ao líquido |
| Bonificação, desdobramento, grupamento, transferência entre contas | `−C` | fora | igual ao líquido |
| Ajuste manual com ativo | `−V` | `−V` | igual ao líquido |
| Depósito e retirada | fora (caixa) | fora | fora |
| Valor final | `+` valor de mercado das posições abertas | igual | igual |

- Data do valor final: a mais recente entre a dos preços e saldos usados e a da última operação.
- Sem preço ou saldo em alguma posição aberta: valor final e TIR "indisponíveis" (nunca estimados pelo custo).
- Resultado total = valor final + Σ fluxos líquidos (vendas + proventos − aplicações − custos). Sem proventos: o mesmo sem os proventos.
- MWR = XIRR dos fluxos (§7). Com menos de 365 dias, a tela mostra o equivalente no período: `(1 + TIR)^(dias ÷ 365) − 1`.
- O caixa parado nas contas não entra: é a TIR dos investimentos.

## 11. Risco (`Risk`, `Concentration`, `lib/domain/finance/risk.dart`; `RiskService`; F8)

Séries de nível: a carteira pelo índice do TWR (§3.2), cada ativo pelo preço ajustado por proventos e eventos (§2.5), os índices pelos níveis de §3.3. A janela do período começa no último nível até o dia-base (§3.4).

- **Retornos**: `rᵢ = nívelᵢ ÷ nívelᵢ₋₁ − 1`, entre níveis consecutivos.
- **Retornos por ano** observados: `n × 365,25 ÷ (dias corridos da amostra)` (≈ 252 em pregões da B3, 365 em cripto); usados para anualizar.
- **Volatilidade** = desvio padrão amostral (n − 1) dos retornos × √(retornos por ano). Mínimo de 20 retornos.
- **Queda máxima (drawdown)** = mín(`nível ÷ maior nível anterior − 1`), com o pico, o fundo e a **recuperação** (primeiro dia, depois do fundo, em que o nível volta ao do pico; sem recuperação até o fim do período, diz isso).
- **Correlação** (Pearson) dos retornos entre as datas que as duas séries têm em comum; mínimo de 60 retornos em comum. Os 10 maiores ativos da carteira.
- **Beta** = `cov(r_carteira, r_Ibovespa) ÷ var(r_Ibovespa)`, nas datas em comum. **Sharpe** = média ÷ desvio dos retornos em excesso ao CDI do mesmo intervalo (`rᵢ − CDI(dᵢ₋₁, dᵢ)`), × √(retornos por ano). Os dois só com 12 meses (360 dias entre o primeiro e o último pregão, tolerando o fim de semana e os feriados nas pontas, e mais de 200 retornos); sem o índice, indisponíveis.
- **Concentração** (por ativo, classe, setor, país ou moeda; valores em reais da Carteira): maior peso, soma dos cinco maiores, **HHI** = Σ pesoᵢ² (de 1/n a 1) e o número efetivo `1 ÷ HHI`.
- **Exposição cambial** e **liquidez**: peso de cada moeda e de cada liquidez do cadastro (sem ela, a padrão da classe: diária para bolsa, cripto, Tesouro e caixa; "não informada" para renda fixa e produtos bancários).
- **Alocação-alvo**: para cada classe, `peso − alvo` em p.p. e `patrimônio × alvo − valor da classe` em reais (quanto falta, +, ou sobra, −). Informação, não recomendação.
- Exemplos (testes): ±1% em 20 dias corridos dão 19,61% a.a.; níveis 100, 120, 90, 100, 125 dão queda de 25% recuperada no último dia; retornos 1,5 × os do mercado dão beta 1,5; CDI + 0,1% ± 1% ao dia dá Sharpe 1,9088; pesos 50/30/20 dão HHI 0,38 (2,63 posições efetivas).

## 12. Renda passiva (`IncomeTotals`, `IncomeEventMatch`, `lib/domain/portfolio/passive_income.dart`; F8)

- **Recebido**: as operações de dividendo, JCP, rendimento de FII e juros, líquidas (`valor − custos − impostos`), em reais (outras moedas à parte). Por tipo, ano e ativo; **12 meses** = do dia 1 do mês de 11 meses atrás até hoje (os mesmos meses das barras do Painel); **média mensal** = 12 meses ÷ 12.
- **Renda sobre o patrimônio** = 12 meses ÷ valor de mercado das posições em reais hoje; **sobre o custo** = 12 meses ÷ custo das posições abertas em reais.
- **Anunciado** (proventos da B3 com pagamento depois de hoje): `quantidade × valor por cota`, bruto; a quantidade é a do fim da data-com, pelas operações (ou a de hoje, se a data-com ainda não chegou).
- **Projetado** = média mensal × 12. Hipotético (regra 3).
- **Proventos pagos não registrados** (pagamento até hoje; dividendo, JCP, rendimento e "outros" em dinheiro; amortização e eventos em ações ficam de fora): para cada conta com quantidade positiva no fim da data-com (motor de posições até a data, §1), sugere `quantidade × valor por cota` (bruto, arredondado a 2 casas), a menos que a conta já tenha uma operação do mesmo tipo e ativo com a nota daquela data-com ou com data entre a data-com e 10 dias depois do pagamento.
- **Saldo inicial depois da data-com** (cadastro rápido, `InitialBalance`): a quantidade naquela data não é conhecida, então o provento não é sugerido; a tela agrupa esses casos por ativo e explica (decisão do usuário em 23/10/2026).
- **Lançamento** (depois da prévia e da confirmação): uma operação por conta, na data de pagamento, com o bruto da B3 e, no JCP, o IR retido = bruto × a alíquota informada na prévia (padrão 15%, arredondado a 2 casas).
- Exemplos (testes): 100 cotas na conta A e 40 na B na data-com, dividendo de R$ 0,50: R$ 50,00 e R$ 20,00; JCP de R$ 0,30 × 100 com 15%: bruto R$ 30,00, IR R$ 4,50, líquido R$ 25,50.

### 12.1 Eventos em ações pendentes (`CorporateActionMatch`, `lib/domain/portfolio/corporate_actions.dart`; REVISAO I-4, 05/12/2026)

Desdobramentos, grupamentos e bonificações já baixados da B3 que não aparecem nas operações. Aparecem no Painel e na página do ativo, com o botão **Lançar**, que abre o editor de operações preenchido. Nada é gravado sem a confirmação do usuário.

- **Entram** os eventos com fator, data-com e **data ex até hoje**, não marcados como suspeitos, com o fator coerente com o tipo (maior que 1 no desdobramento e na bonificação; entre 0 e 1 no grupamento).
- **Por conta**: para cada conta com quantidade `Q > 0` no fim da data-com (motor de posições até a data, §1).
- **Já lançado** (não sugere): a conta tem uma operação do mesmo tipo e ativo com a nota daquela data-com ("Lançado dos eventos da B3 (data-com dd/mm/aaaa)") ou com data entre a data-com e 45 dias depois da data ex. A janela cobre o evento importado da Movimentação da B3, gravado na data do crédito.
- **Saldo inicial depois da data-com**: a quantidade daquele dia não é conhecida; o evento não é sugerido e a tela explica, como nos proventos.
- **Proporção** (desdobramento e grupamento): o fator `f` da B3 vira `de:para` pela fração reduzida (2 → 1:2; 1,5 → 2:3; 0,01 → 100:1). Quantidade depois: `Splits.apply(Q, de, para)` (§1.3).
- **Bonificação**: ações recebidas = parte inteira de `Q × (f − 1)`. O custo atribuído não vem da B3: o usuário confere no aviso da empresa e preenche o valor (§1.3).
- **Fração**: na bonificação, a sobra de `Q × (f − 1)`; no grupamento, a parte decimal da quantidade final. A B3 vende em leilão e credita o dinheiro depois; a tela avisa para lançar a venda.
- **Data da operação**: a **data ex**, quando a quantidade muda no pregão e o fechamento não ajustado salta. Assim o patrimônio da evolução (§3.2) não dá um salto falso. O evento vale antes das operações do dia (§1.1): a compra na data ex, já em ações novas, não é multiplicada.
- Exemplo (teste): 100 cotas no fim da data-com 09/03/2026 e desdobramento com fator 2: sugere "Desdobramento 1:2" em 10/03/2026, de 100 para 200 cotas.

## 13. Visões por classe (`FiiMetrics`, `FixedIncomeView`, `ForeignReturn`; `lib/domain/portfolio/class_views.dart`; F8)

### 13.1 FIIs

- **P/VP** = cotação da Carteira ÷ valor patrimonial por cota do informe mensal mais recente da CVM (o mês aparece ao lado). Sem informe ou sem ISIN: indisponível.
- **DY de 12 meses** = Σ rendimentos por cota com data-com entre o dia 1 do mês de 11 meses atrás e hoje (B3) ÷ cotação.
- **Rendimento por cota mês a mês**: soma dos rendimentos com data-com em cada um dos 12 meses.
- **Liquidez** = média do volume financeiro do dia (COTAHIST) nos últimos 30 pregões guardados.
- **Estimado por mês** = último rendimento por cota × quantidade de hoje (hipotético).
- **Vacância e emissões**: indisponíveis (decisão aprovada em 23/10/2026).

### 13.2 Renda fixa

- **Projeção bruta** (antes de IR, IOF e custos): Σ fluxo × fator do fluxo até hoje (ou o vencimento), com aportes positivos e resgates, amortizações e vencimentos negativos.
  - Prefixado: `(1 + taxa)^(prazo na base do título)` (§5).
  - CDI ou Selic a `p`%: Π(1 + p × CDIᵢ ÷ 100) dos dias úteis publicados de `início` (incluído) a `fim` (excluído); com taxa adicional, × `(1 + s)^(du ÷ 252)`. Para no último dia publicado (a tela mostra "até").
  - IPCA ou IGP-M + s: `(1 + p × variação do índice até o último mês publicado) × (1 + s)^(du ÷ 252)` (a taxa real até hoje).
- **Rentabilidade a.a.** = TIR (§7) dos fluxos com o valor de hoje: o da Carteira (saldo informado ou preço de mercado do Tesouro) ou, sem ele, a projeção.
- **% do CDI** = TIR do título ÷ TIR dos mesmos fluxos aplicados no CDI até o último dia publicado (hipotético).
- Grupos: prefixados, pós-fixados (CDI, Selic) e inflação (IPCA, IGP-M).

### 13.3 Outras moedas (cripto e internacional)

- Câmbio de custo = média dos câmbios das compras, ponderada pelo valor (o câmbio da operação ou a PTAX do dia); câmbio de hoje = a última PTAX guardada.
- Retorno na moeda = valor ÷ custo − 1; câmbio = câmbio de hoje ÷ câmbio de custo − 1; em reais = `(1 + na moeda) × (1 + câmbio) − 1` (§9). Exemplo (CASOS §7): US$ 1.000 → 1.100 e 5,00 → 5,50: +10%, +10% e +21%.

## 14. Operação pelo valor total (`TradeTotal`, `lib/domain/portfolio/trade_total.dart`; M-13)

Na compra ou venda de cripto, o usuário pode informar o valor total em vez do preço unitário.

- **Compra:** o total pago já inclui os custos. `V = total − custos`.
- **Venda:** o total recebido já descontou os custos. `V = total + custos`.
- **Preço unitário** = `V ÷ quantidade`, com 12 casas, meio para o par.
- `V` é gravado como valor bruto e é ele que entra nas posições (§1); o preço unitário é informativo. Assim, o total aplicado é exato, sem erro de arredondamento do preço.
- `V` precisa ser maior que zero.
- Exemplo: 0,01234567 BTC por R$ 6.789,00, sem custos: `V = 6.789,00`; preço unitário ≈ R$ 549.909,40.
- Quantidades de cripto têm até 8 casas, gravadas e mostradas sem arredondar.

## 15. Eventos importados da B3 (`B3ImportPlanner`, `lib/domain/imports/b3_import_plan.dart`; D-65)

A Movimentação da B3 traz a **quantidade creditada ou debitada** no evento, não a proporção. A proporção vem da posição `P` do ativo no custodiante, logo antes do evento (operações já registradas e lançamentos importados até ali, na ordem do motor de posições, §1.1). A Movimentação traz a data do crédito ou débito, que é a data ex ou depois, então o evento vale antes das operações do seu dia: `P` é a posição do fim da véspera, sem as compras e vendas do dia, que já são em ações novas.

- **Desdobro** (crédito de `q`): de `P` para `P + q`. Exemplo: 100 cotas e crédito de 100 dão a proporção 100 → 200 (1 para 2).
- **Grupamento** (débito de `q`): de `P` para `P − q`. Exige `q < P`.
- **Bonificação** (crédito de `q`): `Q += q`, com o custo atribuído `q × preço unitário` quando o extrato traz o preço (§1.3).
- A quantidade depois de um desdobramento ou grupamento já registrado usa a mesma conta do motor (`Splits.apply`, §1.3), para a prévia e a Carteira chegarem ao mesmo número, sem resíduos como 0,0000000001 (REVISAO I-8, 05/12/2026; antes, a prévia usava 10 casas).
- Se `P ≤ 0`, a posição antes do evento é desconhecida e o evento não é importado. Com o extrato de Posição, se a quantidade final do ativo não bater com a Posição, o histórico está incompleto e os eventos do ativo também ficam de fora.

**Saldo inicial proposto:** `diferença = quantidade na Posição − quantidade depois da importação` (sem os eventos excluídos). Se `diferença > 0`, a prévia propõe uma compra marcada como saldo inicial, com essa quantidade e o preço médio informado pelo usuário, na data do primeiro lançamento importado do ativo (gravada antes dos lançamentos do dia).

## 16. Backtest das carteiras hipotéticas (`Backtest`, `lib/domain/hypothetical/backtest.dart`; F9, D-66)

Tudo é calculado com `Decimal` (20 casas, `DecimalMath`) e exibido com 2 casas. É hipotético (regra 3).

### 16.1 Calendário e preços

- Pregões: as datas com fechamento de algum ativo, de `início efetivo` até o fim. `início efetivo = máx(início pedido, primeiro fechamento de cada ativo, primeiro câmbio de cada moeda)`.
- Preço de um ativo em `t`: o último fechamento unitário (`PriceSeries.closes`) até `t`. Preço na moeda-base: `p × câmbio(t)`, com `câmbio(t) = PTAX→BRL(moeda, t) ÷ PTAX→BRL(base, t)`, cada uma a última até `t`.
- Patrimônio `V(t) = caixa + a receber + Σ qᵢ × pᵢ(t) × câmbioᵢ(t)`.

### 16.2 Composição e negociações

- Pesos-alvo `wᵢ`: na composição por percentual, `wᵢ = %ᵢ ÷ 100` e o caixa-alvo é `c = %caixa ÷ 100`, com `Σ%ᵢ + %caixa = 100`. Por valor ou quantidade, os pesos são os da compra inicial: `wᵢ = valorᵢ ÷ V`, `c = caixa ÷ V`.
- Custo de uma negociação de valor `B`: `custo = B × custo% ÷ 100 + custo fixo`.
- Compra com orçamento `O` (custos incluídos): `B = (O − fixo) × 100 ÷ (100 + custo%)` e `q = arredondar(B ÷ p)`. O arredondamento é para baixo: inteiro sem frações, 8 casas em cripto e exato com frações. O caixa diminui `q × p + custo(q × p)`.
- Venda de `q`: o caixa aumenta `q × p − custo(q × p)`.
- Rebalanceamento: com `V` no fechamento, vende `arredondar((valorᵢ − V × wᵢ) ÷ p)` dos que passaram do alvo. Depois compra o que falta, `Fᵢ = V × wᵢ − valorᵢ`, com `disponível = caixa − V × c`. Se `Σ(Fᵢ + custo(Fᵢ)) > disponível`, cada orçamento vira `disponível × (Fᵢ + custo(Fᵢ)) ÷ Σ(...)`.
- Banda de `b` p.p.: rebalanceia quando algum `|valorᵢ ÷ V − wᵢ| > b ÷ 100`. Periódico: quando o pregão está num período (mês, trimestre, semestre ou ano) diferente do pregão anterior.
- `CASOS_DE_TESTE.md` §8: 1.000 em 50/50, com X de 10 → 20 → 10 e Y sempre 10. Sem rebalanceamento, o patrimônio é 1.000 → 1.500 → 1.000. Com o rebalanceamento em t1, a carteira fica com 37,5 X e 75 Y e termina em 1.125.

### 16.3 Eventos e proventos

- Na data ex `t` (eventos com `ex ∈ (pregão anterior, t]`, exceto os `suspect`):
  - Provento de `D` por ação: `bruto = q(t−1) × D × câmbio(t)`; `IR = bruto × IR% ÷ 100` só no JCP; `líquido = bruto − IR` vai para **a receber**.
  - Desdobramento, grupamento ou bonificação de fator `f`: `q ← q × f`. Sem frações, `q ← piso(q)`, e `(q − piso(q)) × p(t) × câmbio(t)` vai para o caixa sem custo.
- No pagamento (`data de pagamento`, ou a data ex sem ela), o líquido sai do a receber e:
  - reinvestir: entra no caixa e compra o mesmo ativo com orçamento = líquido;
  - retirar: sai da carteira como fluxo do investidor.

### 16.4 Aportes e saques

- Datas agendadas: `início + k × meses` (mensal 1, trimestral 3, anual 12; "uma vez" só o início), até o fim da regra. Cada uma é executada no primeiro pregão a partir dela.
- Valor fixo reajustado pelo IPCA: `valor × Π(1 + IPCAₘ ÷ 100)` dos meses `m` desde o mês do início da regra com `dia 15 de m+1 ≤ t`. Percentual: `V(t) × pct ÷ 100`.
- Aporte: entra no caixa e compra `aporte × wᵢ` de cada ativo. Saque: sai do caixa e, se faltar `F`, vende de cada ativo `(F × valorᵢ ÷ Σvalor + fixo) × 100 ÷ (100 − custo%)` (arredondado para cima). O saque fica limitado ao caixa resultante, com aviso.

### 16.5 Retornos e risco

- **TWR (retorno total):** `FORMULAS.md` §8.3, com o fluxo do dia `fluxo(t) = aportes − saques − proventos retirados`, valor antes do fluxo `V(t) − fluxo(t)`. Proventos retirados contam no retorno.
- **Retorno de preço:** o mesmo produto, sem os proventos reconhecidos no dia: `fator(t) = (V(t) − fluxo(t) − proventos líquidos com data ex em t) ÷ V(t−1)`.
- TWR anualizado (acima de 366 dias): `(1 + TWR)^(365 ÷ dias) − 1`. CAGR: o mesmo com `V(fim) ÷ capital`, sem descontar os fluxos.
- **TIR (MWR):** XIRR (§5) de `−capital` no início, `−aporte`, `+saque`, `+provento retirado` nas datas e `+V(fim)`.
- Volatilidade e queda máxima: §11 sobre o índice do TWR.
- **Lucro ou prejuízo** = `V(fim) − capital − aportes + saques + proventos retirados`.

### 16.6 Decomposição e índices

- Por ativo e por pregão, com `q′` a quantidade depois dos eventos do dia: `variação = q′ × p(t) × câmbio(t) − q(t−1) × p(t−1) × câmbio(t−1)`, `câmbio = q′ × p(t) × (câmbio(t) − câmbio(t−1))` e `valorização = variação − câmbio`.
- Identidade: `V(fim) − capital = (aportes − saques − retirados) + Σ valorização + Σ câmbio + proventos líquidos − custos`.
- Índices: níveis de §3.3 convertidos para a moeda-base pela PTAX; base 100 no primeiro pregão e retorno até o último dado do índice (nunca depois do fim). A carteira é comparada pelo TWR até a mesma data.
- Prévia da composição: o mesmo motor num pregão só (o último até a data pedida), sem fluxos nem rebalanceamento.

## 17. Projeção das carteiras hipotéticas (`Projection`, `lib/domain/projection/projection.dart`; F10, D-67)

Tudo em `Decimal` (20 casas), hipotético (regra 3). Percentuais ao ano.

- **Taxa mensal:** `iₘ = (1 + a)^(1/12) − 1`, com `a > −100%`.
- **Fator de cada ativo:** `gᵢ = 1 + iₘ(retornoᵢ)`, com `retornoᵢ` o do ativo ou, sem ele, o da classe. Ativo em moeda diferente da base: `gᵢ × (1 + iₘ(câmbio))`. Caixa: `1 + iₘ(caixa)`. Deflator: `Dₘ = Π(1 + iₘ(inflação))`.
- **Compra inicial:** `vᵢ = capital × wᵢ ÷ (1 + custo%)`; caixa = `capital × c`. A diferença é custo.
- **A cada mês `m`, nesta ordem:**
  1. `vᵢ ← vᵢ × gᵢ`. Com proventos retirados, sai `vᵢ(início do mês) × iₘ(proventos)`. Taxa de administração: `vᵢ ← vᵢ × (1 − f)`, com `f = 1 − (1 − adm)^(1/12)`.
  2. Aportes e saques do mês (mensal: todo mês; trimestral: meses 3, 6…; anual: 12, 24…; uma vez: mês 1). Valor fixo reajustado: `valor × Dₘ`. Percentual: `V × pct`. Aporte: a parte `c` vai para o caixa e cada ativo recebe `aporte × wᵢ ÷ (1 + custo%)`. Saque: sai do caixa e, se faltar `F`, vende `F ÷ (1 − custo%)` na proporção do valor de cada ativo; fica limitado ao patrimônio (aviso).
  3. Rebalanceamento (periódico: nos meses múltiplos do período; banda: quando algum `|vᵢ ÷ V − wᵢ| > banda`): `custo = custo% × Σ|V × wᵢ − vᵢ|`; depois `vᵢ = (V − custo) × wᵢ` e caixa = `(V − custo) × c`.
- **Valor real:** `V ÷ Dₘ`. **Aplicado:** capital + aportes − saques.
- **Custo de aquisição:** começa no capital, soma os aportes e, num saque, vira `custo × V(depois) ÷ V(antes)`.
- **IR estimado:** `IR% × máx(0, V(fim) − custo de aquisição)`, arredondado a 2 casas. **Líquido:** `V(fim) − IR`; em dinheiro de hoje, `líquido × V(fim, real) ÷ V(fim)`.
- **Ganho:** `V(fim) − capital − aportes + saques + proventos retirados`.
- Testes: 12% a.a. por 12 meses dá 11.200 e IR de 180 com 15%; 50/50 com 0% e 21% a.a. em 24 meses dá 12.320,50 sem rebalancear e 12.210,25 com rebalanceamento anual; custo de 1% na compra deixa 9.900,99; 1% a.a. de administração sem rendimento dá 9.900.

## 18. Simuladores (`lib/domain/simulators/`; F10, D-67)

Séries uniformes (`Annuity`), com pagamentos no fim de cada mês e taxa mensal `i` (§17):

- Valor futuro: `VF = VP × (1+i)ⁿ + PMT × ((1+i)ⁿ − 1) ÷ i` (com `i = 0`: `VP + PMT × n`).
- Pagamento para chegar a `VF`: `PMT = (VF − VP × (1+i)ⁿ) × i ÷ ((1+i)ⁿ − 1)`, zero se o resultado for negativo.
- Valor presente de `n` pagamentos: `VP = PMT × ((1+i)ⁿ − 1) ÷ (i × (1+i)ⁿ)`. Pagamento sustentável: o inverso.

### 18.1 Juros compostos

Saldo: `Sₘ = Sₘ₋₁ × (1 + i) + aporteₘ`, com `aporteₘ = aporte × Dₘ` se reajustado. Real: `Sₘ ÷ Dₘ`. Juros: saldo − aplicado.

### 18.2 Aposentadoria (em dinheiro de hoje)

- `N = (idade de aposentadoria − idade atual) × 12`; `i₁` e `i₂` são as taxas mensais dos retornos reais antes e depois de aposentar.
- Patrimônio na aposentadoria: `VF(patrimônio, aporte, i₁, N)`.
- Necessidade mensal: `máx(0, renda desejada − outras rendas)`.
- Patrimônio necessário: com idade final, `VP(necessidade, i₂, M)`, com `M` os meses até ela; sem idade final (perpétua), `necessidade ÷ i₂`, só com `i₂ > 0` (senão, "indisponível").
- Aporte necessário: `PMT(necessário, patrimônio, i₁, N)`. Renda sustentável: `PMT sustentável(projetado, i₂, M) + outras rendas` (perpétua: `projetado × i₂ + outras rendas`).
- Série: aportes até `N`; depois, `W ← W × (1 + i₂) − necessidade`. O mês em que `W ≤ 0` dá a idade em que o dinheiro acaba.

### 18.3 Metas

Objetivo no prazo: `objetivo × (1 + iₘ(inflação))ⁿ` se em dinheiro de hoje. Aporte necessário: `PMT(objetivo no prazo, guardado, i, n)`. Com um aporte pretendido: o primeiro mês em que o saldo alcança o objetivo (corrigido mês a mês), até 100 anos.

### 18.4 Comparador

- Taxa bruta ao ano: fixa; `% do CDI`: `d = (1 + CDI)^(1/252) − 1` e `(1 + d × pct)^252 − 1`; IPCA + taxa: `(1 + IPCA) × (1 + taxa) − 1`.
- `t = meses ÷ 12`. Bruto: `valor × (1 + g)ᵗ`. Antes do IR: `valor × (1 − entrada) × ((1 + g) × (1 − adm))ᵗ`. Custos: bruto − antes do IR.
- IR sobre o ganho (`antes do IR − valor`, se positivo): regressivo pelos dias corridos de hoje até o fim (22,5% até 180 dias, 20% até 360, 17,5% até 720 e 15% acima), isento, 15%, 20% ou a alíquota informada.
- Líquido ao ano: `(líquido ÷ valor)^(12 ÷ meses) − 1`. Real: `(1 + líquido a.a.) ÷ (1 + IPCA) − 1`.
- Teste: 10.000 a 100% do CDI de 10% por 2 anos dá bruto de 12.100, IR de 15% sobre 2.100 = 315 e líquido de 11.785.

### 18.5 Referências guardadas

CDI: `(1 + último valor diário ÷ 100)^252 − 1`. IPCA de 12 meses: `Π(1 + IPCAₘ ÷ 100) − 1` dos 12 últimos meses guardados, só se forem seguidos.

## 19. Imposto de Renda: declaração anual (`IrpfAnnualReport`, `lib/domain/tax/irpf_report.dart`; IR parte A, DECISIONS D-74)

Auxílio ao preenchimento, não orientação fiscal. Os códigos, limites e alíquotas de cada ano ficam em `IrpfRules` (`lib/domain/tax/irpf_rules.dart`), um único arquivo com a fonte e a data de cada ano. A tabela tem 2025 (conferido) e 2026 (códigos repetidos de 2025 e marcados como não confirmados até sair o programa de 2027).

### 19.1 Bens e Direitos

- A carteira é recalculada até 31/12 do ano anterior e até 31/12 do ano escolhido (`PortfolioCalculator.statesAt`) na visão por CPF (§1.6): renda variável e cripto somadas entre as contas, com um único preço médio; renda fixa, Tesouro e produtos bancários por conta. Caixa não entra.
- Situação em cada 31/12 = custo de aquisição que resta (`K` da §1.3), na moeda do ativo. Valores em outra moeda ficam marcados: a declaração pede reais, convertidos pela cotação de cada compra.
- Entra todo ativo com posição aberta em uma das duas datas; o vendido no ano aparece com a situação atual zero. Comprado e vendido dentro do ano não entra.
- Grupo e código por classe: ação (Brasil e exterior) 03.01; BDR 04.04; FII 07.03; ETF 07.06 (renda variável) ou 07.08 (renda fixa), pelo "Tipo de ETF" do cadastro (D-76; sem o tipo, 07.06 com aviso); ETF e REIT do exterior 07.99 (aviso para conferir); Tesouro e renda fixa tributada 04.02; LCI, LCA, CRI, CRA e títulos com regime isento 04.03; produto bancário 04.02 (aviso: poupança é 04.01); cripto: BTC 08.01, stablecoins (USDT, USDC, BRZ, BUSD, DAI, TUSD, GUSD, PAX, PAXG, USDP) 08.03, as demais 08.02.
- CNPJ pedido: da emissora (03, 04.04 e renda fixa), do fundo (07) ou da custodiante (cripto em exchange); nenhum no exterior e na autocustódia (conta do tipo carteira de cripto). Os CNPJs vêm de `TaxIds` (informados pelo usuário).
- Discriminação: quantidade, código e nome, onde está custodiado (cada corretora com a sua quantidade e o CNPJ, se informado), custo médio por unidade (`K ÷ Q`, exceto produtos acompanhados por saldo) e custo total.
- Marca "abaixo do valor obrigatório" quando as duas situações ficam abaixo de R$ 1.000 (grupos 03 e 04, exceto poupança) ou de R$ 5.000 (cripto).

### 19.2 Rendimentos

Proventos com data no ano, somados por fonte pagadora (o ativo) e tratamento: dividendo de ação brasileira → isento, linha 09; rendimento de FII (ou dividendo lançado num FII) → isento, linha 99 "Outros"; JCP de ação brasileira → tributação exclusiva, linha 10. O resto (BDR, ETF, exterior, juros, outra moeda) fica "sem classificação automática". Bruto = `V`; imposto retido = impostos lançados no provento; líquido = `V − C`.

### 19.3 Lucro isento de ações e renda variável por mês

- Cada resultado realizado do ano na visão por CPF (§1.6) entra numa categoria: cripto; exterior (ações, ETFs e REITs de fora, ou ativo da bolsa em outra moeda); day trade (§1.5); ações; FII; ETF; BDR. Renda fixa e ETF de renda fixa (tributado na fonte, D-76) não entram.
- Valor de venda (alienação) = valor bruto da operação, na proporção da quantidade quando a venda foi dividida entre day trade e estoque: `V × q ÷ Q_op`; sem quantidade, `V`.
- Ações (classe ação brasileira, em reais), por mês: vendas = soma das vendas de ações do mês, **inclusive as de day trade** quando a opção "Vendas de day trade contam no limite" está ligada (padrão, critério conservador; D-77). Desligada, só as vendas das operações comuns; resultado = soma dos resultados das operações comuns. O mês é isento se `vendas ≤ R$ 20.000` (Lei 11.033/2004, art. 3º, I); lucro isento = `máx(0, resultado)` nos meses isentos. A soma vai para a linha 20 dos Rendimentos Isentos.
- Exemplo (teste): estoque de 1.000 a R$ 10; no dia, compra de 1.000 a R$ 12 e venda de 1.500 a R$ 13. Vendas de ações do mês: 19.500 (isento); day trade: vendas de 13.000 e resultado de 1.000; comum: vendas de 6.500 e lucro isento de 1.500.
- Apuração mensal com alíquotas, compensação de prejuízos, IRRF e DARF: parte B.

### 19.4 Moeda estrangeira em reais (`BrlConversion`, `FxTable`; `lib/domain/tax/brl_conversion.dart`; D-75)

- Cada operação de um ativo em moeda estrangeira vira uma operação em reais: preço, valor, custos e impostos × `PTAX_venda(data)`. O imposto retido num provento usa `PTAX_compra(data)`. Quantidades e proporções não mudam.
- `PTAX(data)` = a do dia ou, se não houver, a do último dia anterior com cotação, até 7 dias antes. Sem ela, o ativo fica na moeda original e aparece em "falta PTAX".
- O motor por CPF (§1.6) roda sobre as operações convertidas. Custo em reais = soma das compras convertidas, baixado pelo preço médio em reais nas vendas. Ganho na venda = `L × PTAX_venda(venda) − custo médio em reais`, que inclui a variação cambial.
- Exemplo (teste): compra de 1 a US$ 100 com PTAX de 5,00 e venda de 1 a US$ 100 com PTAX de 6,00. O custo é R$ 500, a venda R$ 600 e o ganho R$ 100, todo de câmbio.

## 20. Imposto de Renda: apuração mensal, DARF e exterior (`TaxLedgerMonthly`, `lib/domain/tax/monthly_tax.dart`; IR parte B, D-78)

Auxílio, não orientação fiscal. Usa os resultados realizados por CPF (§1.6), com o exterior em reais (§19.4), de todos os meses até dezembro do ano escolhido, porque os prejuízos passam de um ano para o outro.

### 20.1 Grupos e alíquotas (bolsa, DARF 6015)

| Grupo | O que entra | Alíquota | Prejuízo compensa com |
|---|---|---|---|
| Operações comuns | ações (fora do lucro dos meses isentos), ETF de renda variável e BDR | 15% | operações comuns |
| Day trade | day trade de ações, ETF e BDR | 20% | day trade |
| FII e Fiagro | cotas de FII (comum e day trade) | 20% | FII |

- Ações: o mês é isento se as vendas de ações ficam até R$ 20.000 (§19.3, com a opção do day trade). Só ações: as vendas de ETF, BDR e FII não somam no limite e o lucro delas nunca é isento (teste com os três abaixo de R$ 20 mil e com ações isentas e ETF no mesmo mês). No mês isento, o **lucro** das operações comuns com ações fica fora; o **prejuízo** entra nas operações comuns e compensa depois (P&R 729).
- ETF de renda fixa e renda fixa não entram (tributados na fonte).
- Por grupo, a cada mês: se o resultado `R > 0`, compensado `c = mín(P, R)`, base `R − c` e `P −= c`; se `R ≤ 0`, `P += −R`. `P` começa com o prejuízo informado nas configurações (D-77).
- Imposto do mês = Σ base × alíquota.

### 20.2 IRRF, DARF mínimo e vencimento

- IRRF do mês = o lançado (operações do tipo "retenção" em ativos da bolsa) ou, sem lançamento, o calculado: 0,005% da soma das vendas comuns do **mês em cada corretora**, só quando passa de R$ 1,00 (Lei 11.033/2004, art. 2º, §§ 4º a 6º; P&R 706; D-82), mais 1% do lucro de day trade de cada dia e corretora (P&R 712). Exemplo (teste): duas vendas de R$ 12.000 no mesmo mês e corretora retêm R$ 1,20; uma em cada corretora, R$ 0,60 cada, dispensados.
- Disponível = IRRF do mês + saldo dos meses anteriores do mesmo ano; usado = `mín(disponível, imposto)`. O saldo de dezembro não passa de ano: o do 0,005% pode ser compensado na declaração de ajuste anual (Lei 11.033/2004, art. 2º, § 7º, III); o do day trade pode ser pedido em restituição (P&R 714 e 715). A aba Renda variável (declaração anual) mostra o IRRF de cada mês, o descontado nos DARFs e o saldo não compensado (`IrrfYear`; D-82), também na exportação.
- A pagar = imposto − IRRF usado + o que ficou abaixo do mínimo antes. Abaixo de R$ 10,00 não há DARF e o valor passa para o mês seguinte (Lei 9.430/1996, art. 68).
- Vencimento: último dia útil do mês seguinte (P&R 730), pelo calendário nacional (§5). O 31/12 não conta, porque não há expediente bancário ao público.

### 20.3 Cripto no Brasil (ganho de capital, DARF 4600)

- Vendas do mês = todas as alienações de cripto, no Brasil e no exterior (P&R 653). Até R$ 35.000, isento.
- Ganho = soma, por ativo, dos resultados positivos do mês. As perdas não compensam, porque é ganho de capital. Imposto pelas alíquotas progressivas (15% até R$ 5 milhões, 17,5% até 10, 20% até 30 e 22,5% acima; P&R 574). Mesmo mínimo de R$ 10,00 e o mesmo vencimento, com saldo pendente próprio do código 4600.
- Cripto em exchange no exterior vai para o exterior (§20.4). Na autocustódia, conta como Brasil.

### 20.4 Exterior (Lei 14.754/2023, ajuste anual)

- A partir de 2024, por ano: ganhos e perdas das vendas (em reais, com a variação cambial, §19.4), mais os dividendos e outros rendimentos convertidos pela PTAX de venda do dia.
- Base = `máx(0, ganhos − perdas + rendimentos − perdas de anos anteriores)`. A sobra de perda passa para os anos seguintes (art. 9º). Imposto = base × 15% (art. 2º, § 1º).
- Dedução do imposto pago no exterior (PTAX de compra do dia, art. 4º, § 2º) até o valor do imposto. Só o imposto pago em países marcados nas Configurações do IR como tendo acordo ou reciprocidade é deduzido (art. 4º; D-82). Os EUA vêm marcados (Ato Declaratório SRF nº 28/2000; vigência a conferir, D-82). O país é o do ativo. Exemplo (teste): R$ 30 retidos nos EUA, imposto de R$ 165: dedução de R$ 30 com os EUA marcados; sem nenhum país marcado, dedução zero e R$ 165 a pagar. O imposto não deduzido não passa de ano.
- Exemplo (teste): ganho de R$ 500, perda de R$ 500 e dividendo de R$ 100 com R$ 30 retidos lá fora. Base de R$ 100, imposto de R$ 15, dedução de R$ 15 e nada a pagar.
