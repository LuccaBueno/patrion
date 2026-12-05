import 'package:decimal/decimal.dart';

import '../../core/time/local_date.dart';
import '../portfolio/codes.dart';
import '../portfolio/entities.dart';
import '../portfolio/operation_type.dart';
import '../portfolio/splits.dart';
import 'b3_statements.dart';

/// Dados de um ativo que a importação vai criar.
class B3AssetInfo {
  const B3AssetInfo({
    required this.symbol,
    required this.name,
    required this.assetClass,
    this.estimated = false,
    this.isin,
    this.sector,
    this.segment,
  });

  final String symbol;
  final String name;
  final AssetClass assetClass;

  /// Classe estimada pelo código ou pela aba da Posição (nenhuma fonte
  /// respondeu): o usuário confere em Cadastros.
  final bool estimated;
  final String? isin;
  final String? sector;
  final String? segment;
}

/// Escolhas do usuário na prévia. Tudo o que não está aqui segue o padrão.
class B3ImportOptions {
  const B3ImportOptions({
    this.institutions = const {},
    this.replaceInitial = const {},
    this.initialPrices = const {},
    this.skipInitial = const {},
  });

  /// Instituição do arquivo ([B3ImportPlanner.institutionKey]) → id de uma
  /// instituição já cadastrada, ou nulo para criar uma nova.
  final Map<String, String?> institutions;

  /// Id da operação de saldo inicial → substituir (ou não).
  final Map<String, bool> replaceInitial;

  /// Preço médio de cada saldo inicial proposto ([B3InitialBalance.key]).
  final Map<String, Decimal> initialPrices;

  /// Saldos iniciais propostos que o usuário desmarcou.
  final Set<String> skipInitial;

  B3ImportOptions copyWith({
    Map<String, String?>? institutions,
    Map<String, bool>? replaceInitial,
    Map<String, Decimal>? initialPrices,
    Set<String>? skipInitial,
  }) => B3ImportOptions(
    institutions: institutions ?? this.institutions,
    replaceInitial: replaceInitial ?? this.replaceInitial,
    initialPrices: initialPrices ?? this.initialPrices,
    skipInitial: skipInitial ?? this.skipInitial,
  );
}

/// O que a importação recebe: os extratos lidos e o estado atual do banco.
class B3ImportInput {
  const B3ImportInput({
    required this.statements,
    required this.institutions,
    required this.accounts,
    required this.assets,
    required this.operations,
    required this.today,
    this.assetInfo = const {},
  });

  final List<B3Statement> statements;
  final List<Institution> institutions;
  final List<Account> accounts;
  final List<Asset> assets;

  /// Operações vivas da carteira real.
  final List<Operation> operations;

  /// Dados dos tickers que ainda não estão cadastrados (consulta às fontes).
  final Map<String, B3AssetInfo> assetInfo;
  final LocalDate today;
}

/// Instituição do arquivo e o custodiante que ela vai usar.
class B3InstitutionChoice {
  const B3InstitutionChoice({
    required this.key,
    required this.fileName,
    this.matchedId,
    this.chosenId,
  });

  final String key;

  /// Nome como veio no extrato.
  final String fileName;

  /// Instituição cadastrada com o mesmo nome, se houver.
  final String? matchedId;

  /// Instituição escolhida; nula: criar uma nova com [fileName].
  final String? chosenId;
}

enum B3EntryStatus {
  /// Será gravado.
  ready,

  /// Igual a uma operação já registrada: não será gravado.
  duplicate,
}

/// Lançamento que a importação grava (ou que já existe).
class B3PlannedEntry {
  B3PlannedEntry({
    required this.type,
    required this.date,
    required this.symbol,
    required this.institutionKey,
    required this.accountRef,
    required this.assetRef,
    required this.description,
    this.source,
    this.toInstitutionKey,
    this.toAccountRef,
    this.quantity,
    this.unitPrice,
    this.grossAmount,
    this.ratioFrom,
    this.ratioTo,
    this.notes,
    this.status = B3EntryStatus.ready,
  });

  final OperationType type;
  final LocalDate date;
  final String symbol;
  final String institutionKey;

  /// `inst:<id>` (instituição cadastrada) ou `new:<chave>` (a criar).
  final String accountRef;

  /// Id do ativo cadastrado ou `new:<código>`.
  final String assetRef;

  /// Tipo como veio no extrato ("Compra", "Dividendo", "Saldo inicial").
  final String description;

  /// Nula no saldo inicial proposto.
  final B3Source? source;

  /// Transferência de custódia: o destino.
  final String? toInstitutionKey;
  final String? toAccountRef;
  final Decimal? quantity;
  final Decimal? unitPrice;
  final Decimal? grossAmount;
  Decimal? ratioFrom;
  Decimal? ratioTo;
  final String? notes;
  B3EntryStatus status;

  bool get isTransfer => toAccountRef != null;

  bool get isEvent =>
      type == OperationType.split ||
      type == OperationType.reverseSplit ||
      type == OperationType.bonusShares;

  /// Valor bruto: o informado ou quantidade × preço.
  Decimal get amount =>
      grossAmount ??
      (quantity != null && unitPrice != null
          ? quantity! * unitPrice!
          : Decimal.zero);

  String get positionKey => '$accountRef|$assetRef';
}

/// Lançamento que não será importado, com o motivo.
class B3Skipped {
  const B3Skipped({
    required this.description,
    required this.reason,
    this.source,
    this.date,
    this.symbol,
    this.institution,
  });

  final String description;
  final String reason;
  final B3Source? source;
  final LocalDate? date;
  final String? symbol;
  final String? institution;
}

/// Saldo inicial proposto onde a Posição tem mais do que o histórico
/// importado explica (compras antes do período do extrato).
class B3InitialBalance {
  const B3InitialBalance({
    required this.key,
    required this.symbol,
    required this.institutionKey,
    required this.quantity,
    required this.date,
    required this.enabled,
    this.price,
    this.priceFromReplaced = false,
  });

  /// `<código>|<instituição>`.
  final String key;
  final String symbol;
  final String institutionKey;
  final Decimal quantity;
  final LocalDate date;
  final bool enabled;

  /// Preço médio informado; sem ele, o saldo não é gravado.
  final Decimal? price;

  /// O preço veio do saldo inicial que está sendo substituído.
  final bool priceFromReplaced;

  bool get missingPrice => enabled && (price == null || price! <= Decimal.zero);
}

/// Saldo inicial já registrado que o histórico importado pode substituir.
class B3Replacement {
  const B3Replacement({
    required this.operationId,
    required this.symbol,
    required this.institutionKey,
    required this.date,
    required this.quantity,
    required this.selected,
    required this.matches,
    this.price,
  });

  final String operationId;
  final String symbol;
  final String institutionKey;
  final LocalDate date;
  final Decimal quantity;
  final Decimal? price;
  final bool selected;

  /// A quantidade depois da importação bate com a de hoje (a opção vem
  /// marcada).
  final bool matches;
}

/// Conferência com o extrato de Posição.
class B3PositionCheck {
  const B3PositionCheck({
    required this.symbol,
    required this.institutionKey,
    required this.expected,
    required this.computed,
  });

  final String symbol;
  final String institutionKey;

  /// Quantidade na Posição.
  final Decimal expected;

  /// Quantidade depois da importação (com os saldos iniciais marcados).
  final Decimal computed;

  bool get ok => expected == computed;
}

/// Prévia da importação: nada é gravado até a confirmação.
class B3ImportPlan {
  const B3ImportPlan({
    required this.institutions,
    required this.newAssets,
    required this.entries,
    required this.skipped,
    required this.initialBalances,
    required this.replacements,
    required this.checks,
    required this.warnings,
    required this.hasPosition,
  });

  final List<B3InstitutionChoice> institutions;
  final List<B3AssetInfo> newAssets;

  /// Lançamentos novos e duplicados, na ordem em que serão gravados.
  final List<B3PlannedEntry> entries;
  final List<B3Skipped> skipped;
  final List<B3InitialBalance> initialBalances;
  final List<B3Replacement> replacements;
  final List<B3PositionCheck> checks;
  final List<String> warnings;
  final bool hasPosition;

  Iterable<B3PlannedEntry> get ready =>
      entries.where((e) => e.status == B3EntryStatus.ready);

  Iterable<B3PlannedEntry> get duplicates =>
      entries.where((e) => e.status == B3EntryStatus.duplicate);

  /// Saldos iniciais que serão gravados.
  Iterable<B3InitialBalance> get acceptedBalances =>
      initialBalances.where((b) => b.enabled && !b.missingPrice);

  bool get missingPrices => initialBalances.any((b) => b.missingPrice);

  int get writeCount =>
      ready.length +
      acceptedBalances.length +
      replacements.where((r) => r.selected).length;

  bool get canCommit => writeCount > 0 && !missingPrices;

  String institutionName(String key) => institutions
      .firstWhere(
        (i) => i.key == key,
        orElse: () => B3InstitutionChoice(key: key, fileName: key),
      )
      .fileName;
}

/// Monta a prévia da importação dos extratos da B3 (SPEC §17.1; DECISIONS
/// D-65). Função pura: refeita a cada escolha do usuário na prévia.
abstract final class B3ImportPlanner {
  /// Palavras que não distinguem uma instituição ("XP INVESTIMENTOS CCTVM
  /// S/A" → "xp").
  static const _noise = {
    's', 'a', 'sa', 'cctvm', 'ctvm', 'dtvm', 'ltda', 'corretora', 'de', //
    'valores', 'mobiliarios', 'titulos', 'e', 'cambio', 'distribuidora',
    'do', 'da', 'investimentos', 'me', 'eireli',
  };

  /// Chave para comparar nomes de instituição.
  static String institutionKey(String name) {
    final words = B3StatementParser.headerKey(name).split(' ');
    final kept = words.where((w) => w.isNotEmpty && !_noise.contains(w));
    final key = kept.join(' ');
    return key.isEmpty ? B3StatementParser.headerKey(name) : key;
  }

  static const _liquidation =
      'Liquidação de compra ou venda: a operação vem do extrato de '
      'Negociação.';
  static const _noTicker =
      'Produto sem código de negociação da B3 (Tesouro Direto, renda fixa, '
      'fundos não listados): registre-o pelo app.';
  static const unknownPosition =
      'Posição antes do evento desconhecida (histórico incompleto): '
      'registre o evento pelo app.';
  static const incompleteHistory =
      'Posição antes do evento desconhecida: o histórico importado não bate '
      'com o extrato de Posição (faltam lançamentos anteriores ao extrato). '
      'Registre o evento pelo app.';

  static const _knownSkips = <String, String>{
    'fracao em ativos':
        'Fração de ação: o app não registra frações; o valor vendido vem '
        'no "Leilão de Fração".',
    'leilao de fracao':
        'Venda de frações em leilão: não importada (registre como venda, se '
        'quiser).',
    'atualizacao': 'Lançamento informativo da B3, sem efeito na posição.',
    'direito': 'Direitos e subscrições não são importados.',
    'cessao de direitos': 'Direitos e subscrições não são importados.',
    'recibo de subscricao': 'Direitos e subscrições não são importados.',
    'subscricao': 'Direitos e subscrições não são importados.',
    'emprestimo': 'Empréstimo (aluguel) de ações não é importado.',
    'reembolso': 'Reembolso de empréstimo (aluguel) não é importado.',
    'incorporacao': 'Incorporação muda o ativo: registre-a pelo app.',
    'cisao': 'Cisão muda o ativo: registre-a pelo app.',
    'resgate': 'Resgate não é importado.',
    'vencimento': 'Vencimento não é importado.',
  };

  static B3ImportPlan plan(
    B3ImportInput input, [
    B3ImportOptions options = const B3ImportOptions(),
  ]) {
    final skipped = <B3Skipped>[];
    final warnings = <String>[];

    // -- Instituições -------------------------------------------------------
    final names = <String, String>{};
    void seen(String name) {
      if (name.trim().isEmpty) return;
      names.putIfAbsent(institutionKey(name), () => name.trim());
    }

    for (final s in input.statements) {
      for (final t in s.trades) {
        seen(t.institution);
      }
      for (final m in s.movements) {
        seen(m.institution);
      }
      for (final p in s.positions) {
        seen(p.institution);
      }
    }
    final choices = <String, B3InstitutionChoice>{};
    for (final e in names.entries) {
      final matched = input.institutions
          .where((i) => institutionKey(i.name) == e.key)
          .firstOrNull;
      final chosen = options.institutions.containsKey(e.key)
          ? options.institutions[e.key]
          : matched?.id;
      choices[e.key] = B3InstitutionChoice(
        key: e.key,
        fileName: e.value,
        matchedId: matched?.id,
        chosenId: input.institutions.any((i) => i.id == chosen) ? chosen : null,
      );
    }
    String accRef(String instKey) {
      final chosen = choices[instKey]?.chosenId;
      return chosen != null ? 'inst:$chosen' : 'new:$instKey';
    }

    final institutionOfAccount = {
      for (final a in input.accounts) a.id: a.institutionId,
    };
    String accRefOfAccount(String accountId) =>
        'inst:${institutionOfAccount[accountId] ?? accountId}';

    // -- Ativos -------------------------------------------------------------
    final bySymbol = <String, Asset>{};
    for (final a in input.assets) {
      final s = a.symbol.trim().toUpperCase();
      final current = bySymbol[s];
      if (current == null ||
          (current.market != Market.b3 && a.market == Market.b3)) {
        bySymbol[s] = a;
      }
    }
    final sheetHint = <String, AssetClass>{};
    final productNames = <String, String>{};
    for (final s in input.statements) {
      for (final p in s.positions) {
        final t = B3StatementParser.ticker(p.code);
        if (t == null) continue;
        final cls = _classOfSheet(p.sheet);
        if (cls != null) sheetHint.putIfAbsent(t, () => cls);
        if (p.product.isNotEmpty) productNames.putIfAbsent(t, () => p.product);
      }
      for (final m in s.movements) {
        final t = B3StatementParser.tickerOfProduct(m.product);
        if (t != null) {
          productNames.putIfAbsent(
            t,
            () => B3StatementParser.nameOfProduct(m.product),
          );
        }
      }
    }
    final newInfo = <String, B3AssetInfo>{};
    String assetRef(String symbol) {
      final existing = bySymbol[symbol];
      if (existing != null) return existing.id;
      newInfo.putIfAbsent(
        symbol,
        () =>
            input.assetInfo[symbol] ??
            B3AssetInfo(
              symbol: symbol,
              name: productNames[symbol] ?? symbol,
              assetClass: sheetHint[symbol] ?? _classOfTicker(symbol),
              estimated: true,
            ),
      );
      return 'new:$symbol';
    }

    AssetClass classOf(String symbol) =>
        bySymbol[symbol]?.assetClass ??
        input.assetInfo[symbol]?.assetClass ??
        sheetHint[symbol] ??
        _classOfTicker(symbol);

    // -- Lançamentos repetidos entre arquivos do mesmo tipo -----------------
    // Dois extratos de períodos que se sobrepõem trazem as mesmas linhas.
    // Linhas iguais no mesmo arquivo continuam valendo (três compras iguais
    // no mesmo dia são três compras).
    final trades = _dedupe<B3Trade>(
      [
        for (final s in input.statements)
          if (s.kind == B3StatementKind.trades) ...s.trades,
      ],
      (t) => t.source.fileIndex,
      (t) =>
          '${t.date}|${institutionKey(t.institution)}|${t.code}|${t.isBuy}|'
          '${t.quantity}|${t.price}',
    );
    final movements = _dedupe<B3Movement>(
      [
        for (final s in input.statements)
          if (s.kind == B3StatementKind.movements) ...s.movements,
      ],
      (m) => m.source.fileIndex,
      (m) =>
          '${m.date}|${institutionKey(m.institution)}|${m.product}|'
          '${m.isCredit}|${B3StatementParser.headerKey(m.kind)}|${m.quantity}|'
          '${m.value}',
    );
    final repeated = trades.$2 + movements.$2;
    if (repeated > 0) {
      warnings.add(
        '$repeated lançamento(s) aparecem em mais de um arquivo do mesmo tipo '
        '(períodos que se sobrepõem) e foram considerados uma vez.',
      );
    }

    final candidates = <B3PlannedEntry>[];
    final hasTrades = input.statements.any(
      (s) => s.kind == B3StatementKind.trades,
    );

    // -- Negociação ---------------------------------------------------------
    for (final t in trades.$1) {
      final description = t.isBuy ? 'Compra' : 'Venda';
      final market = B3StatementParser.headerKey(t.market);
      void skip(String reason) => skipped.add(
        B3Skipped(
          description: '$description · ${t.market}',
          reason: reason,
          source: t.source,
          date: t.date,
          symbol: t.code,
          institution: t.institution,
        ),
      );
      if (market.isNotEmpty &&
          !market.contains('vista') &&
          !market.contains('fracionario')) {
        skip('Mercado não suportado: ${t.market}.');
        continue;
      }
      final symbol = B3StatementParser.ticker(t.code);
      if (symbol == null) {
        skip(
          'Código fora do padrão de ações, FIIs, ETFs e BDRs (opções e outros '
          'derivativos não são importados).',
        );
        continue;
      }
      if (t.quantity <= Decimal.zero || t.price <= Decimal.zero) {
        skip('Quantidade ou preço zerado.');
        continue;
      }
      final instKey = institutionKey(t.institution);
      final value = t.value;
      candidates.add(
        B3PlannedEntry(
          type: t.isBuy ? OperationType.buy : OperationType.sell,
          date: t.date,
          symbol: symbol,
          institutionKey: instKey,
          accountRef: accRef(instKey),
          assetRef: assetRef(symbol),
          description: description,
          source: t.source,
          quantity: t.quantity,
          unitPrice: t.price,
          // O valor do extrato só substitui quantidade × preço quando
          // difere (arredondamento da B3).
          grossAmount: value != null && value != t.quantity * t.price
              ? value
              : null,
        ),
      );
    }

    // -- Movimentação -------------------------------------------------------
    final transfers = <B3Movement>[];
    for (final m in movements.$1) {
      final kind = B3StatementParser.headerKey(m.kind);
      void skip(String reason) => skipped.add(
        B3Skipped(
          description: '${m.kind} (${m.isCredit ? 'crédito' : 'débito'})',
          reason: reason,
          source: m.source,
          date: m.date,
          symbol:
              B3StatementParser.tickerOfProduct(m.product) ??
              B3StatementParser.nameOfProduct(m.product),
          institution: m.institution,
        ),
      );
      if (kind.contains('liquidacao')) {
        skip(_liquidation);
        continue;
      }
      final symbol = B3StatementParser.tickerOfProduct(m.product);
      if (symbol == null) {
        skip(_noTicker);
        continue;
      }
      final instKey = institutionKey(m.institution);
      B3PlannedEntry entry(
        OperationType type, {
        Decimal? quantity,
        Decimal? unitPrice,
        Decimal? grossAmount,
        String? notes,
      }) => B3PlannedEntry(
        type: type,
        date: m.date,
        symbol: symbol,
        institutionKey: instKey,
        accountRef: accRef(instKey),
        assetRef: assetRef(symbol),
        description: m.kind,
        source: m.source,
        quantity: quantity,
        unitPrice: unitPrice,
        grossAmount: grossAmount,
        notes: notes,
      );

      final income = switch (kind) {
        'dividendo' => OperationType.dividend,
        'juros sobre capital proprio' => OperationType.jcp,
        'rendimento' =>
          classOf(symbol) == AssetClass.fii
              ? OperationType.fiiIncome
              : OperationType.dividend,
        'amortizacao' => OperationType.amortization,
        _ => null,
      };
      if (income != null) {
        final value = m.value;
        if (!m.isCredit) {
          skip(
            'Débito de provento não reconhecido (estorno?): registre pelo app.',
          );
        } else if (value == null || value <= Decimal.zero) {
          skip('Provento sem valor no extrato.');
        } else {
          candidates.add(
            entry(
              income,
              quantity: m.quantity,
              grossAmount: value,
              notes: income == OperationType.jcp
                  ? 'Valor líquido informado pela B3 (IR já descontado; o '
                        'bruto não vem no extrato).'
                  : null,
            ),
          );
        }
        continue;
      }

      final quantity = m.quantity;
      switch (kind) {
        case 'transferencia':
          if (quantity == null || quantity <= Decimal.zero) {
            skip('Transferência sem quantidade.');
          } else {
            transfers.add(m);
          }
          continue;
        case 'desdobro' || 'grupamento' || 'bonificacao em ativos':
          final type = switch (kind) {
            'desdobro' => OperationType.split,
            'grupamento' => OperationType.reverseSplit,
            _ => OperationType.bonusShares,
          };
          final expectCredit = type != OperationType.reverseSplit;
          if (quantity == null || quantity <= Decimal.zero) {
            skip('Evento sem quantidade.');
          } else if (m.isCredit != expectCredit) {
            skip(
              '${m.kind} como ${m.isCredit ? 'crédito' : 'débito'}: formato '
              'não reconhecido; registre o evento pelo app.',
            );
          } else {
            final price = m.unitPrice;
            candidates.add(
              entry(
                type,
                quantity: quantity,
                // Bonificação: custo atribuído, se o extrato trouxer.
                unitPrice:
                    type == OperationType.bonusShares &&
                        price != null &&
                        price > Decimal.zero
                    ? price
                    : null,
              ),
            );
          }
          continue;
      }
      final known = _knownSkips.entries
          .where((e) => kind.startsWith(e.key))
          .firstOrNull;
      skip(known?.value ?? 'Tipo de lançamento não reconhecido: "${m.kind}".');
    }
    if (!hasTrades && skipped.any((s) => identical(s.reason, _liquidation))) {
      warnings.add(
        'Nenhum extrato de Negociação foi escolhido: as compras e vendas '
        '(liquidações da Movimentação) não serão importadas.',
      );
    }

    // -- Transferências de custódia: débito numa instituição, crédito na
    // outra, mesmo ativo, data e quantidade.
    final groups = <String, List<B3Movement>>{};
    for (final m in transfers) {
      groups
          .putIfAbsent(
            '${m.date}|${B3StatementParser.tickerOfProduct(m.product)}|'
            '${m.quantity}',
            () => [],
          )
          .add(m);
    }
    for (final g in groups.values) {
      final debits = g.where((m) => !m.isCredit).toList();
      final credits = g.where((m) => m.isCredit).toList();
      for (final d in debits) {
        final from = institutionKey(d.institution);
        final c = credits
            .where((c) => institutionKey(c.institution) != from)
            .firstOrNull;
        if (c == null) continue;
        credits.remove(c);
        g
          ..remove(d)
          ..remove(c);
        final symbol = B3StatementParser.tickerOfProduct(d.product)!;
        final to = institutionKey(c.institution);
        candidates.add(
          B3PlannedEntry(
            type: OperationType.transferOut,
            date: d.date,
            symbol: symbol,
            institutionKey: from,
            accountRef: accRef(from),
            assetRef: assetRef(symbol),
            description: d.kind,
            source: d.source,
            toInstitutionKey: to,
            toAccountRef: accRef(to),
            quantity: d.quantity,
          ),
        );
      }
      for (final m in g) {
        skipped.add(
          B3Skipped(
            description: '${m.kind} (${m.isCredit ? 'crédito' : 'débito'})',
            reason:
                'Transferência sem a outra ponta no extrato (débito numa '
                'instituição e crédito na outra, na mesma data e quantidade).',
            source: m.source,
            date: m.date,
            symbol: B3StatementParser.tickerOfProduct(m.product),
            institution: m.institution,
          ),
        );
      }
    }

    // Transferência entre duas contas que vão para o mesmo custodiante.
    candidates.removeWhere((e) {
      if (!e.isTransfer || e.accountRef != e.toAccountRef) return false;
      skipped.add(
        B3Skipped(
          description: e.description,
          reason: 'Origem e destino são o mesmo custodiante no app.',
          source: e.source,
          date: e.date,
          symbol: e.symbol,
          institution: e.institutionKey,
        ),
      );
      return true;
    });

    candidates.sort(_chronological);

    // -- Duplicatas: iguais a operações já registradas (por contagem). ------
    final existingCounts = <String, int>{};
    for (final o in input.operations) {
      if (InitialBalance.isInitial(o)) continue;
      final key = _existingKey(o, accRefOfAccount(o.accountId));
      if (key != null) existingCounts[key] = (existingCounts[key] ?? 0) + 1;
    }
    for (final e in candidates) {
      final key = _entryKey(e);
      if (key == null) continue;
      final n = existingCounts[key] ?? 0;
      if (n > 0) {
        e.status = B3EntryStatus.duplicate;
        existingCounts[key] = n - 1;
      }
    }
    final ready = [
      for (final e in candidates)
        if (e.status == B3EntryStatus.ready) e,
    ];

    // -- Posição ------------------------------------------------------------
    final positionStatements = [
      for (final s in input.statements)
        if (s.kind == B3StatementKind.position) s,
    ];
    final hasPosition = positionStatements.isNotEmpty;
    // A Posição mais recente vale (várias datas: a última).
    final expected = <String, (String, String, Decimal)>{};
    LocalDate? positionDate;
    if (hasPosition) {
      final latest = positionStatements.reduce(
        (a, b) =>
            (b.referenceDate ?? LocalDate(1900, 1, 1)).compareTo(
                  a.referenceDate ?? LocalDate(1900, 1, 1),
                ) >
                0
            ? b
            : a,
      );
      positionDate = latest.referenceDate;
      for (final p in latest.positions) {
        final symbol = B3StatementParser.ticker(p.code);
        if (symbol == null) continue;
        final instKey = institutionKey(p.institution);
        final key = '${accRef(instKey)}|${assetRef(symbol)}';
        final prev = expected[key];
        expected[key] = (
          symbol,
          instKey,
          (prev?.$3 ?? Decimal.zero) + p.quantity,
        );
      }
    }

    // -- Saldos iniciais já registrados que o histórico explica -----------
    final firstReady = <String, LocalDate>{};
    for (final e in ready) {
      firstReady.putIfAbsent(e.positionKey, () => e.date);
      if (e.isTransfer) {
        firstReady.putIfAbsent('${e.toAccountRef}|${e.assetRef}', () => e.date);
      }
    }
    final symbolOfAsset = {
      for (final a in input.assets) a.id: a.symbol.trim().toUpperCase(),
    };
    final instKeyOfRef = <String, String>{
      for (final c in choices.values)
        if (c.chosenId != null) 'inst:${c.chosenId}': c.key,
    };
    final nameOfInstitution = {
      for (final i in input.institutions) i.id: i.name,
    };
    String instKeyOf(String ref) {
      if (ref.startsWith('new:')) return ref.substring(4);
      return instKeyOfRef[ref] ??
          institutionKey(nameOfInstitution[ref.substring(5)] ?? ref);
    }

    final existingSaldos = <Operation>[
      for (final o in input.operations)
        if (InitialBalance.isInitial(o) && o.assetId != null)
          if (firstReady['${accRefOfAccount(o.accountId)}|${o.assetId}']
              case final first?)
            if (!o.tradeDate.isBefore(first)) o,
    ];
    final currentQty = _simulate(
      existing: input.operations,
      entries: const [],
      accRefOf: accRefOfAccount,
    ).finals;
    final withAllReplaced = _simulate(
      existing: [
        for (final o in input.operations)
          if (!existingSaldos.contains(o)) o,
      ],
      entries: ready,
      accRefOf: accRefOfAccount,
    ).finals;
    final replacements = <B3Replacement>[];
    final replaced = <String>{};
    for (final o in existingSaldos) {
      final key = '${accRefOfAccount(o.accountId)}|${o.assetId}';
      final now = currentQty[key] ?? Decimal.zero;
      final matches = expected.containsKey(key)
          ? expected[key]!.$3 == now
          : (withAllReplaced[key] ?? Decimal.zero) == now;
      final selected = options.replaceInitial[o.id] ?? matches;
      if (selected) replaced.add(o.id);
      replacements.add(
        B3Replacement(
          operationId: o.id,
          symbol: symbolOfAsset[o.assetId] ?? '',
          institutionKey: instKeyOf(accRefOfAccount(o.accountId)),
          date: o.tradeDate,
          quantity: o.quantity ?? Decimal.zero,
          price: o.unitPrice,
          selected: selected,
          matches: matches,
        ),
      );
    }
    final remaining = [
      for (final o in input.operations)
        if (!replaced.contains(o.id)) o,
    ];

    // -- Eventos: precisam da posição antes deles --------------------------
    final firstPass = _simulate(
      existing: remaining,
      entries: ready,
      accRefOf: accRefOfAccount,
    );
    final dropped = <B3PlannedEntry, String>{
      for (final e in firstPass.unknownEvents) e: unknownPosition,
    };
    if (hasPosition) {
      for (final e in ready) {
        if (!e.isEvent || dropped.containsKey(e)) continue;
        final want = expected[e.positionKey]?.$3 ?? Decimal.zero;
        if ((firstPass.finals[e.positionKey] ?? Decimal.zero) != want) {
          dropped[e] = incompleteHistory;
        }
      }
    } else if (ready.any((e) => e.isEvent)) {
      warnings.add(
        'Sem o extrato de Posição, não dá para conferir se o histórico está '
        'completo: desdobramentos, grupamentos e bonificações usam a posição '
        'calculada pelos lançamentos importados.',
      );
    }
    for (final e in dropped.keys) {
      candidates.remove(e);
      ready.remove(e);
      skipped.add(
        B3Skipped(
          description: e.description,
          reason: dropped[e]!,
          source: e.source,
          date: e.date,
          symbol: e.symbol,
          institution: e.institutionKey,
        ),
      );
    }
    final finalPass = _simulate(
      existing: remaining,
      entries: ready,
      accRefOf: accRefOfAccount,
    );

    // -- Saldos iniciais propostos: o que a Posição tem a mais -------------
    final balances = <B3InitialBalance>[];
    final checks = <B3PositionCheck>[];
    if (hasPosition) {
      final earliest = ready.isEmpty ? null : ready.first.date;
      final positionInstitutions = {for (final v in expected.values) v.$2};
      final keys = <String>{
        ...expected.keys,
        // O que o app tem nas instituições da Posição e ela não mostra.
        for (final e in finalPass.finals.entries)
          if (e.value != Decimal.zero &&
              positionInstitutions.contains(
                instKeyOf(e.key.split('|').first),
              ) &&
              _isB3Asset(e.key.split('|').last, input.assets))
            e.key,
      };
      for (final key in keys) {
        final (accountRef, asset) = _split(key);
        final symbol =
            expected[key]?.$1 ??
            symbolOfAsset[asset] ??
            asset.replaceFirst('new:', '');
        final instKey = expected[key]?.$2 ?? instKeyOf(accountRef);
        final want = expected[key]?.$3 ?? Decimal.zero;
        final have = finalPass.finals[key] ?? Decimal.zero;
        final gap = want - have;
        var computed = have;
        if (gap > Decimal.zero) {
          final balanceKey = '$symbol|$instKey';
          final replacedSaldo = existingSaldos
              .where(
                (o) =>
                    replaced.contains(o.id) &&
                    '${accRefOfAccount(o.accountId)}|${o.assetId}' == key,
              )
              .firstOrNull;
          final typed = options.initialPrices[balanceKey];
          final enabled = !options.skipInitial.contains(balanceKey);
          if (enabled) computed = have + gap;
          assetRef(symbol);
          balances.add(
            B3InitialBalance(
              key: balanceKey,
              symbol: symbol,
              institutionKey: instKey,
              quantity: gap,
              date: firstReady[key] ?? earliest ?? positionDate ?? input.today,
              enabled: enabled,
              price: typed ?? replacedSaldo?.unitPrice,
              priceFromReplaced: typed == null && replacedSaldo != null,
            ),
          );
        }
        checks.add(
          B3PositionCheck(
            symbol: symbol,
            institutionKey: instKey,
            expected: want,
            computed: computed,
          ),
        );
      }
      checks.sort(
        (a, b) => '${a.symbol}|${a.institutionKey}'.compareTo(
          '${b.symbol}|${b.institutionKey}',
        ),
      );
      balances.sort((a, b) => a.key.compareTo(b.key));
      final over = checks.where((c) => c.computed > c.expected).length;
      if (over > 0) {
        warnings.add(
          '$over ativo(s) ficariam com mais cotas do que a Posição: confira '
          'vendas fora do extrato, duplicatas ou saldos iniciais que não '
          'foram substituídos.',
        );
      }
    } else {
      warnings.add(
        'Sem o extrato de Posição, compras anteriores ao período dos extratos '
        'não aparecem: a quantidade pode ficar menor que a da corretora.',
      );
    }

    // Só entram os ativos e instituições que serão usados.
    final usedAssets = <String>{
      for (final e in ready) e.symbol,
      for (final b in balances)
        if (b.enabled) b.symbol,
    };
    final usedInstitutions = names.keys.toSet();

    return B3ImportPlan(
      institutions: [for (final k in usedInstitutions) choices[k]!]
        ..sort((a, b) => a.fileName.compareTo(b.fileName)),
      newAssets: [
        for (final i in newInfo.values)
          if (usedAssets.contains(i.symbol)) i,
      ]..sort((a, b) => a.symbol.compareTo(b.symbol)),
      entries: candidates,
      skipped: skipped
        ..sort(
          (a, b) => (a.date ?? LocalDate(1900, 1, 1)).compareTo(
            b.date ?? LocalDate(1900, 1, 1),
          ),
        ),
      initialBalances: balances,
      replacements: replacements,
      checks: checks,
      warnings: warnings,
      hasPosition: hasPosition,
    );
  }

  /// Ordem dentro do mesmo dia: a mesma do motor de posições
  /// (`OperationType.sameDayRank`, FORMULAS §1.1): eventos em ações
  /// primeiro (a Movimentação traz a data do crédito ou débito, na data ex
  /// ou depois), depois entradas, proventos e vendas.
  static int _chronological(B3PlannedEntry a, B3PlannedEntry b) {
    final byDate = a.date.compareTo(b.date);
    if (byDate != 0) return byDate;
    return a.type.sameDayRank.compareTo(b.type.sameDayRank);
  }

  static String? _entryKey(B3PlannedEntry e) =>
      _key(e.type, e.accountRef, e.assetRef, e.date, e.quantity, e.amount);

  static String? _existingKey(Operation o, String accRef) {
    final asset = o.assetId;
    if (asset == null) return null;
    return _key(o.type, accRef, asset, o.tradeDate, o.quantity, o.amount);
  }

  static String? _key(
    OperationType type,
    String acc,
    String asset,
    LocalDate date,
    Decimal? quantity,
    Decimal amount,
  ) => switch (type) {
    OperationType.buy ||
    OperationType.sell => '${type.code}|$acc|$asset|$date|$quantity|$amount',
    OperationType.dividend ||
    OperationType.jcp ||
    OperationType.fiiIncome ||
    OperationType.amortization => '${type.code}|$acc|$asset|$date|$amount',
    OperationType.split ||
    OperationType.reverseSplit => '${type.code}|$acc|$asset|$date',
    OperationType.bonusShares ||
    OperationType.transferOut => '${type.code}|$acc|$asset|$date|$quantity',
    _ => null,
  };

  static (String, String) _split(String key) {
    final i = key.lastIndexOf('|');
    return (key.substring(0, i), key.substring(i + 1));
  }

  static bool _isB3Asset(String ref, List<Asset> assets) {
    if (ref.startsWith('new:')) return true;
    final a = assets.where((a) => a.id == ref).firstOrNull;
    return a != null && a.market == Market.b3;
  }

  static (List<T>, int) _dedupe<T>(
    List<T> rows,
    int Function(T) fileOf,
    String Function(T) keyOf,
  ) {
    final byKey = <String, Map<int, List<T>>>{};
    for (final r in rows) {
      byKey
          .putIfAbsent(keyOf(r), () => {})
          .putIfAbsent(fileOf(r), () => [])
          .add(r);
    }
    final kept = <T>{};
    var dropped = 0;
    for (final perFile in byKey.values) {
      final best = perFile.values.reduce((a, b) => b.length > a.length ? b : a);
      kept.addAll(best);
      for (final list in perFile.values) {
        if (!identical(list, best)) dropped += list.length;
      }
    }
    return (
      [
        for (final r in rows)
          if (kept.contains(r)) r,
      ],
      dropped,
    );
  }

  static AssetClass? _classOfSheet(String sheet) {
    final k = B3StatementParser.headerKey(sheet);
    if (k.contains('fundo') || k.contains('fii')) return AssetClass.fii;
    if (k.contains('etf')) return AssetClass.etfBr;
    if (k.contains('bdr')) return AssetClass.bdr;
    if (k.contains('acoes') || k.contains('acao')) return AssetClass.stockBr;
    return null;
  }

  /// Classe pelo final do código: 11 costuma ser FII (ou ETF, ou unit), 32
  /// a 39 é BDR; o resto, ação.
  static AssetClass _classOfTicker(String symbol) {
    final digits = RegExp(r'\d+$').firstMatch(symbol)?.group(0) ?? '';
    if (digits == '11') return AssetClass.fii;
    final n = int.tryParse(digits) ?? 0;
    if (n >= 32 && n <= 39) return AssetClass.bdr;
    return AssetClass.stockBr;
  }

  /// Quantidades por posição (`conta|ativo`) com as operações existentes e
  /// os lançamentos novos, na ordem do motor de posições
  /// (`Operation.chronological`: data e grupo do tipo; no mesmo grupo, os
  /// novos depois dos existentes, como os ids na gravação). Calcula a proporção dos eventos pela posição antes deles
  /// e devolve os que não têm posição conhecida.
  static _Simulation _simulate({
    required List<Operation> existing,
    required List<B3PlannedEntry> entries,
    required String Function(String accountId) accRefOf,
  }) {
    final steps = <(LocalDate, int, int, Object)>[
      for (final o in [...existing]..sort(Operation.chronological))
        (o.tradeDate, o.type.sameDayRank, 0, o),
      for (final e in entries) (e.date, e.type.sameDayRank, 1, e),
    ];
    // Ordenação estável: no mesmo dia e grupo, existentes antes dos novos.
    final indexed = [for (var i = 0; i < steps.length; i++) (i, steps[i])]
      ..sort((a, b) {
        final byDate = a.$2.$1.compareTo(b.$2.$1);
        if (byDate != 0) return byDate;
        final byRank = a.$2.$2.compareTo(b.$2.$2);
        if (byRank != 0) return byRank;
        final byGroup = a.$2.$3.compareTo(b.$2.$3);
        return byGroup != 0 ? byGroup : a.$1.compareTo(b.$1);
      });
    final qty = <String, Decimal>{};
    final unknown = <B3PlannedEntry>[];
    void add(String key, Decimal d) =>
        qty[key] = (qty[key] ?? Decimal.zero) + d;
    for (final (_, (_, _, _, item)) in indexed) {
      if (item is Operation) {
        final asset = item.assetId;
        if (asset == null) continue;
        final key = '${accRefOf(item.accountId)}|$asset';
        final q = item.quantity ?? Decimal.zero;
        switch (item.type) {
          case OperationType.buy ||
              OperationType.contribution ||
              OperationType.reinvestment ||
              OperationType.bonusShares ||
              OperationType.transferIn ||
              OperationType.manualAdjustment:
            add(key, q);
          case OperationType.sell ||
              OperationType.redemption ||
              OperationType.transferOut:
            add(key, -q);
          case OperationType.split || OperationType.reverseSplit:
            final from = item.ratioFrom;
            final to = item.ratioTo;
            if (from != null && to != null && from > Decimal.zero) {
              qty[key] = Splits.apply(qty[key] ?? Decimal.zero, from, to);
            }
          case OperationType.maturity:
            qty[key] = Decimal.zero;
          default:
            break;
        }
        continue;
      }
      final e = item as B3PlannedEntry;
      final key = e.positionKey;
      final q = e.quantity ?? Decimal.zero;
      switch (e.type) {
        case OperationType.buy:
          add(key, q);
        case OperationType.sell:
          add(key, -q);
        case OperationType.transferOut:
          add(key, -q);
          add('${e.toAccountRef}|${e.assetRef}', q);
        case OperationType.split ||
            OperationType.reverseSplit ||
            OperationType.bonusShares:
          final before = qty[key] ?? Decimal.zero;
          if (before <= Decimal.zero ||
              (e.type == OperationType.reverseSplit && q >= before)) {
            unknown.add(e);
            continue;
          }
          if (e.type == OperationType.bonusShares) {
            add(key, q);
          } else {
            final after = e.type == OperationType.split
                ? before + q
                : before - q;
            e
              ..ratioFrom = before
              ..ratioTo = after;
            qty[key] = after;
          }
        default:
          break;
      }
    }
    return _Simulation(qty, unknown);
  }
}

class _Simulation {
  const _Simulation(this.finals, this.unknownEvents);

  final Map<String, Decimal> finals;
  final List<B3PlannedEntry> unknownEvents;
}
