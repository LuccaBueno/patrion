import 'dart:typed_data';

import 'package:clock/clock.dart';

import '../../core/errors/app_error.dart';
import '../../core/time/local_date.dart';
import '../../data/repositories/portfolio_repositories.dart';
import '../../domain/imports/b3_import_plan.dart';
import '../../domain/imports/b3_statements.dart';
import '../../domain/portfolio/codes.dart';
import '../../domain/portfolio/entities.dart';
import '../../domain/portfolio/operation_type.dart';
import '../../domain/portfolio/operation_validator.dart';
import '../../domain/portfolio/portfolio_calculator.dart';
import '../portfolio/registry_service.dart';

/// Lê um arquivo de planilha (`.xlsx`) e devolve as abas.
typedef SheetReader = List<SheetRows> Function(Uint8List bytes);

/// Dados cadastrais de um ticker (nulo se nenhuma fonte souber). Só o
/// código vai para as fontes externas (regra 8).
typedef TickerResolver = Future<B3AssetInfo?> Function(String symbol);

/// Arquivo escolhido pelo usuário.
class StatementFile {
  const StatementFile(this.name, this.bytes);

  final String name;
  final Uint8List bytes;
}

/// Extratos lidos, prontos para a prévia.
class B3ImportSession {
  const B3ImportSession({
    required this.statements,
    required this.assetInfo,
    required this.unrecognized,
  });

  final List<B3Statement> statements;
  final Map<String, B3AssetInfo> assetInfo;

  /// Arquivos que não são extratos da B3 conhecidos.
  final List<String> unrecognized;

  List<B3RowError> get rowErrors => [
    for (final s in statements) ...s.rowErrors,
  ];
}

/// O que a importação gravou.
class B3ImportResult {
  const B3ImportResult({
    required this.operations,
    required this.initialBalances,
    required this.replaced,
    required this.newAssetIds,
  });

  final int operations;
  final int initialBalances;
  final int replaced;
  final List<String> newAssetIds;
}

/// Importa os extratos de Negociação, Movimentação e Posição da Área do
/// Investidor da B3 (SPEC §17.1; DECISIONS D-65).
///
/// 1. [load] lê os arquivos e consulta os tickers que ainda não estão
///    cadastrados;
/// 2. [preview] monta a prévia ([B3ImportPlanner]) com o estado atual do
///    banco, refeita a cada escolha do usuário;
/// 3. [commit] faz um backup e grava tudo numa transação só; se a carteira
///    ficasse inconsistente (posição negativa), nada é gravado.
class B3ImportService {
  B3ImportService(
    this._repos,
    this._registry, {
    required this._readSheets,
    this._resolveTicker,
    this._backupBeforeImport,
    Clock wallClock = const Clock(),
  }) : _clock = wallClock;

  final PortfolioRepositories _repos;
  final RegistryService _registry;
  final SheetReader _readSheets;
  final TickerResolver? _resolveTicker;
  final Future<void> Function()? _backupBeforeImport;
  final Clock _clock;

  Future<B3ImportSession> load(List<StatementFile> files) async {
    final statements = <B3Statement>[];
    final unrecognized = <String>[];
    for (var i = 0; i < files.length; i++) {
      final f = files[i];
      final List<SheetRows> sheets;
      try {
        sheets = _readSheets(f.bytes);
      } on DataError {
        unrecognized.add(f.name);
        continue;
      }
      final s = B3StatementParser.parse(f.name, i, sheets);
      if (s == null) {
        unrecognized.add(f.name);
      } else {
        statements.add(s);
      }
    }
    final known = {
      for (final a in await _repos.assets.all()) a.symbol.trim().toUpperCase(),
    };
    final symbols = <String>{
      for (final s in statements) ...[
        for (final t in s.trades) ?B3StatementParser.ticker(t.code),
        for (final m in s.movements)
          ?B3StatementParser.tickerOfProduct(m.product),
        for (final p in s.positions) ?B3StatementParser.ticker(p.code),
      ],
    }.difference(known);
    final info = <String, B3AssetInfo>{};
    final resolve = _resolveTicker;
    if (resolve != null) {
      for (final symbol in symbols.toList()..sort()) {
        try {
          final found = await resolve(symbol);
          if (found != null) info[symbol] = found;
        } on Object {
          // Sem rede ou fonte fora do ar: a classe fica estimada.
        }
      }
    }
    return B3ImportSession(
      statements: statements,
      assetInfo: info,
      unrecognized: unrecognized,
    );
  }

  Future<B3ImportPlan> preview(
    B3ImportSession session, [
    B3ImportOptions options = const B3ImportOptions(),
  ]) async => B3ImportPlanner.plan(await _input(session), options);

  Future<B3ImportInput> _input(B3ImportSession session) async {
    final now = _clock.now();
    return B3ImportInput(
      statements: session.statements,
      institutions: await _repos.institutions.all(),
      accounts: await _repos.accounts.all(),
      assets: await _repos.assets.all(),
      operations: await _repos.operations.all(),
      assetInfo: session.assetInfo,
      today: LocalDate(now.year, now.month, now.day),
    );
  }

  Future<B3ImportResult> commit(
    B3ImportSession session,
    B3ImportOptions options,
  ) async {
    // A prévia é refeita com o banco de agora: é ela que vale.
    final check = await preview(session, options);
    if (!check.canCommit) {
      throw DataError(
        check.missingPrices
            ? 'Informe o preço médio dos saldos iniciais marcados.'
            : 'Não há nada novo para importar.',
      );
    }
    await _backupBeforeImport?.call();
    return _repos.transaction(() async {
      final input = await _input(session);
      final plan = B3ImportPlanner.plan(input, options);
      final before = PortfolioCalculator.compute(operations: input.operations)
          .issues;

      // Custodiantes: a instituição escolhida ou uma nova com o nome do
      // extrato; a conta é a "Principal" (M-06).
      final accounts = <String, String>{};
      Future<String> account(String ref) async {
        final cached = accounts[ref];
        if (cached != null) return cached;
        final String name;
        if (ref.startsWith('inst:')) {
          final id = ref.substring(5);
          name = input.institutions.firstWhere((i) => i.id == id).name;
        } else {
          name = plan.institutionName(ref.substring(4));
        }
        return accounts[ref] = await _registry.accountForBroker(name);
      }

      final assets = <String, String>{};
      final newAssetIds = <String>[];
      final infoBySymbol = {for (final i in plan.newAssets) i.symbol: i};
      Future<String> asset(String ref, String symbol) async {
        if (!ref.startsWith('new:')) return ref;
        final cached = assets[ref];
        if (cached != null) return cached;
        final info =
            infoBySymbol[symbol] ??
            B3AssetInfo(
              symbol: symbol,
              name: symbol,
              assetClass: AssetClass.stockBr,
              estimated: true,
            );
        final id = await _registry.createAsset(
          Asset(
            id: '',
            symbol: symbol,
            market: Market.b3,
            assetClass: info.assetClass,
            name: info.name,
            currency: 'BRL',
            country: 'BR',
            priceSource: PriceSource.market,
            isin: info.isin,
            sector: info.sector,
            segment: info.segment,
            notes: info.estimated
                ? 'Criado pela importação da B3; classe estimada pelo código.'
                : null,
          ),
        );
        newAssetIds.add(id);
        return assets[ref] = id;
      }

      // Ordem de gravação: saldos iniciais primeiro (no dia do primeiro
      // lançamento), depois os lançamentos na ordem da prévia. Os ids são
      // monotônicos, e no mesmo dia a carteira segue a ordem dos ids.
      final steps = <(LocalDate, int, Object)>[
        for (final b in plan.acceptedBalances) (b.date, 0, b),
        for (final e in plan.ready) (e.date, 1, e),
      ];
      final ordered = [for (var i = 0; i < steps.length; i++) (i, steps[i])]
        ..sort((a, b) {
          final byDate = a.$2.$1.compareTo(b.$2.$1);
          if (byDate != 0) return byDate;
          final byKind = a.$2.$2.compareTo(b.$2.$2);
          return byKind != 0 ? byKind : a.$1.compareTo(b.$1);
        });

      var operations = 0;
      var balances = 0;
      for (final (_, (_, _, item)) in ordered) {
        if (item is B3InitialBalance) {
          final accountRef = _refOf(plan, item.institutionKey);
          final draft = OperationDraft(
            accountId: await account(accountRef),
            assetId: await asset(_assetRef(input, item.symbol), item.symbol),
            type: OperationType.buy,
            tradeDate: item.date,
            currency: 'BRL',
            quantity: item.quantity,
            unitPrice: item.price,
            notes: InitialBalance.note,
            origin: OperationOrigin.csvImport,
          );
          await _create(draft);
          balances++;
          continue;
        }
        final e = item as B3PlannedEntry;
        final accountId = await account(e.accountRef);
        final assetId = await asset(e.assetRef, e.symbol);
        if (e.isTransfer) {
          final group = _repos.newId();
          final toAccount = await account(e.toAccountRef!);
          for (final (type, acc) in [
            (OperationType.transferOut, accountId),
            (OperationType.transferIn, toAccount),
          ]) {
            await _create(
              OperationDraft(
                accountId: acc,
                assetId: assetId,
                type: type,
                tradeDate: e.date,
                currency: 'BRL',
                quantity: e.quantity,
                transferGroupId: group,
                notes: 'Importado da B3 (${e.description})',
                origin: OperationOrigin.csvImport,
              ),
            );
          }
          operations++;
          continue;
        }
        await _create(
          OperationDraft(
            accountId: accountId,
            assetId: assetId,
            type: e.type,
            tradeDate: e.date,
            currency: 'BRL',
            quantity: e.quantity,
            unitPrice: e.unitPrice,
            grossAmount: e.grossAmount,
            ratioFrom: e.ratioFrom,
            ratioTo: e.ratioTo,
            notes: e.notes ?? 'Importado da B3 (${e.description})',
            origin: OperationOrigin.csvImport,
          ),
        );
        operations++;
      }

      var replaced = 0;
      for (final r in plan.replacements) {
        if (!r.selected) continue;
        await _repos.operations.remove(r.operationId);
        replaced++;
      }

      await _checkConsistency(before);
      return B3ImportResult(
        operations: operations,
        initialBalances: balances,
        replaced: replaced,
        newAssetIds: newAssetIds,
      );
    });
  }

  String _refOf(B3ImportPlan plan, String institutionKey) {
    final chosen = plan.institutions
        .where((i) => i.key == institutionKey)
        .firstOrNull
        ?.chosenId;
    return chosen != null ? 'inst:$chosen' : 'new:$institutionKey';
  }

  String _assetRef(B3ImportInput input, String symbol) {
    for (final a in input.assets) {
      if (a.symbol.trim().toUpperCase() == symbol && a.market == Market.b3) {
        return a.id;
      }
    }
    for (final a in input.assets) {
      if (a.symbol.trim().toUpperCase() == symbol) return a.id;
    }
    return 'new:$symbol';
  }

  Future<void> _create(OperationDraft draft) async {
    final issues = OperationValidator.validate(draft);
    if (issues.isNotEmpty) throw ValidationFailure(issues);
    await _repos.operations.create(draft);
  }

  /// Recusa a importação se ela criar inconsistências na carteira (venda ou
  /// transferência maior que a posição).
  Future<void> _checkConsistency(List<PortfolioIssue> before) async {
    final ops = await _repos.operations.all();
    String keyOf(PortfolioIssue i) => '${i.kind.name}|${i.operationId}';
    final known = before.map(keyOf).toSet();
    final fresh = [
      for (final i in PortfolioCalculator.compute(operations: ops).issues)
        if (!known.contains(keyOf(i)) &&
            i.kind != PortfolioIssueKind.currencyMismatch)
          i,
    ];
    if (fresh.isEmpty) return;
    final symbols = {for (final a in await _repos.assets.all()) a.id: a.symbol};
    final byId = {for (final o in ops) o.id: o};
    final lines = <String>{
      for (final i in fresh)
        '${symbols[byId[i.operationId]?.assetId] ?? 'Um ativo'} ficaria com '
            'posição negativa em ${_br(i.date)}.',
    };
    throw DataError(
      'A importação foi cancelada e nada foi gravado:\n${lines.join('\n')}\n'
      'Confira se faltam compras anteriores ao extrato (inclua o extrato de '
      'Posição) ou se há saldos iniciais a substituir.',
    );
  }

  static String _br(LocalDate d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';
}
