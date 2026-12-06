import 'dart:isolate';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:logging/logging.dart';

import '../../core/crypto/crypto_box.dart';
import '../../core/errors/app_error.dart';
import '../../core/ids/id_generator.dart';
import '../../core/sync/hlc.dart';
import '../../core/time/instant_format.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/sync_peers_repository.dart';
import '../../data/sync/market_save_gateway.dart';
import '../../data/sync/sync_context.dart';
import '../../data/sync/sync_tables_gateway.dart';
import '../../core/time/local_date.dart';
import '../../domain/backup/backup_metadata.dart';
import '../../domain/portfolio/operation_type.dart';
import '../../domain/portfolio/portfolio_calculator.dart';
import '../../domain/sync/invsave_codec.dart';
import '../../domain/sync/merge_planner.dart';
import '../../domain/sync/save_contents.dart';
import '../../domain/sync/save_manifest.dart';
import '../../domain/sync/sync_rows.dart';
import '../backup/backup_service.dart';
import '../portfolio/portfolio_query.dart';

final _log = Logger('save');

/// Inconsistência que a carteira real passaria a ter se a importação fosse
/// aplicada (por exemplo, uma venda maior que a posição depois de edições
/// concorrentes nos dois PCs). Só avisa: a importação continua permitida.
class ImportWarning {
  const ImportWarning({
    required this.kind,
    required this.date,
    this.operationType,
    this.assetSymbol,
    this.accountLabel,
  });

  final PortfolioIssueKind kind;
  final LocalDate date;
  final OperationType? operationType;
  final String? assetSymbol;

  /// "Instituição · Conta".
  final String? accountLabel;
}

/// Save pronto para gravar.
class SaveExport {
  const SaveExport({
    required this.bytes,
    required this.manifest,
    required this.suggestedFileName,
    this.protected = false,
  });

  final Uint8List bytes;
  final SaveManifest manifest;

  /// `Patrion_<NomeDoPC>_<AAAA-MM-DD_HHmm>.invsave` (SPEC §10.2).
  final String suggestedFileName;

  /// O arquivo está protegido por senha.
  final bool protected;

  int get totalRecords => manifest.counts.values.fold(0, (a, b) => a + b);

  /// Registros de mercado levados (pasta `market/`).
  int get marketRecords =>
      manifest.marketCounts.values.fold(0, (a, b) => a + b);
}

/// Save lido e validado, com a prévia da mesclagem (valores padrão nos
/// conflitos).
class ImportPreview {
  const ImportPreview({
    required this.fileName,
    required this.manifest,
    required this.tables,
    required this.schemas,
    required this.plan,
    required this.fromThisDevice,
    this.warnings = const [],
    this.market = const {},
  });

  final String fileName;
  final SaveManifest manifest;

  /// Registros já convertidos para o schema atual.
  final Map<String, List<SyncRow>> tables;

  /// Tabelas sincronizáveis do banco (para mostrar as diferenças).
  final Map<String, SyncTableSchema> schemas;
  final MergePlan plan;

  /// O save foi gerado por este mesmo PC.
  final bool fromThisDevice;

  /// Inconsistências novas da carteira real depois de aplicar, com as
  /// escolhas padrão dos conflitos.
  final List<ImportWarning> warnings;

  /// Dados de mercado do arquivo (pasta `market/`), já validados. Vazio se o
  /// save não os trouxe ou é de outro schema (são baixados de novo).
  final MarketRows market;

  int get marketRecords => market.values.fold(0, (a, b) => a + b.length);

  bool get upgradedFromOlderSchema =>
      manifest.schemaVersion < AppDatabase.latestSchemaVersion;
}

/// Resultado de uma importação aplicada.
class ImportResult {
  const ImportResult({required this.plan, required this.backup});

  final MergePlan plan;

  /// Backup automático feito antes de alterar o banco.
  final DevBackupRow backup;
}

/// Arquivo de save: exportar e importar mesclando (SPEC §10.2 a §10.5).
///
/// O save é sempre um snapshot completo de todas as tabelas sincronizáveis,
/// inclusive tombstones. Dados derivados, logs, configurações do dispositivo
/// (`dev_`) e chaves de API nunca vão nele.
class SaveService {
  SaveService({
    required this._tables,
    required this._peers,
    required this._sync,
    required this._backups,
    required this.appVersion,
    required this.deviceName,
    Clock wallClock = const Clock(),
    this.beforeWrite,
    this._portfolio,
    this._market,
    this.kdfPolicy = KdfPolicy.standard,
    this.useIsolate = false,
  }) : _clock = wallClock;

  /// Gera e lê o arquivo e calcula o plano da mesclagem num isolate (I-7):
  /// com anos de dados de mercado, são dezenas de MB de JSON. Ligado no
  /// app; nos testes de tela, desligado (relógio falso).
  final bool useIsolate;

  Future<R> _run<R>(R Function() work) =>
      useIsolate ? Isolate.run(work) : Future.sync(work);

  final SyncTablesGateway _tables;

  /// Dados de mercado (pasta `market/`). Sem ele, o save não os leva nem
  /// os importa.
  final MarketSaveGateway? _market;

  /// Carteira real do mesmo banco, para conferir a consistência do resultado
  /// na prévia. Sem ela, a prévia não confere.
  final PortfolioQuery? _portfolio;

  /// Derivação da chave da senha do arquivo (testes usam uma rápida).
  final KdfPolicy kdfPolicy;
  final SyncPeersRepository _peers;
  final SyncContext _sync;
  final BackupService _backups;
  final Clock _clock;
  final String appVersion;
  final String deviceName;

  /// Só para testes: chamado antes de cada escrita da importação (para
  /// simular uma falha no meio).
  final void Function(int index)? beforeWrite;

  // -- Exportar ---------------------------------------------------------------

  /// Gera o save. Com [password], o arquivo sai protegido por senha (SPEC
  /// §10.6, DECISIONS D-32). Com [includeMarket] (padrão), leva os dados de
  /// mercado já baixados, para o outro PC funcionar sem internet (SPEC
  /// §10.1).
  Future<SaveExport> buildExport({
    String? password,
    bool includeMarket = true,
  }) async {
    final schemas = await _tables.schemas();
    final data = await _tables.readAll(schemas);
    String? maxHlc;
    for (final rows in data.values) {
      for (final r in rows) {
        if (maxHlc == null || r.hlc.compareTo(maxHlc) > 0) maxHlc = r.hlc;
      }
    }
    final now = _clock.now();
    final manifest = SaveManifest(
      appVersion: appVersion,
      schemaVersion: AppDatabase.latestSchemaVersion,
      deviceId: _sync.deviceId,
      deviceName: deviceName,
      createdAt: formatInstant(now),
      maxHlc: maxHlc,
      counts: {for (final e in data.entries) e.key: e.value.length},
      knownPeers: [
        for (final p in await _peers.peers())
          if (p.lastHlcReceived.isNotEmpty)
            KnownPeer(
              deviceId: p.peerDeviceId,
              lastHlcReceived: p.lastHlcReceived,
            ),
      ],
    );
    final market = includeMarket ? await _market?.readAll() : null;
    final (plain, written) = await _run(
      _encoder(
        manifest,
        data,
        market == null || market.isEmpty ? null : market,
      ),
    );
    final bytes = password == null
        ? plain
        : await InvsaveCodec.protect(plain, password, policy: kdfPolicy);
    return SaveExport(
      bytes: bytes,
      manifest: written,
      protected: password != null,
      suggestedFileName: suggestedFileName(deviceName, now.toLocal()),
    );
  }

  /// Registra no histórico um save gravado em [fileName].
  Future<void> recordExport(SaveExport export, String fileName) async {
    await _peers.addHistory(
      direction: 'export',
      fileName: fileName,
      at: formatInstant(_clock.now()),
      counts: export.manifest.counts,
      result: 'ok',
      maxHlc: export.manifest.maxHlc,
    );
    _log.info(
      'Save exportado (${export.totalRecords} registros'
      '${export.protected ? ', com senha' : ''})',
    );
  }

  static String suggestedFileName(String deviceName, DateTime local) {
    String two(int v) => v.toString().padLeft(2, '0');
    final name = deviceName.replaceAll(RegExp(r'[^A-Za-z0-9-]+'), '-');
    return 'Patrion_${name}_${local.year}-${two(local.month)}-'
        '${two(local.day)}_${two(local.hour)}${two(local.minute)}'
        '.${InvsaveCodec.extension}';
  }

  // -- Importar ---------------------------------------------------------------

  /// Valida o arquivo (ZIP, manifesto, checksums, formato e schema) e
  /// calcula a prévia. Não altera nada. Lança [DataError] se o arquivo for
  /// recusado. Um save protegido por senha precisa de [password]; sem ela,
  /// lança [SavePasswordRequired].
  Future<ImportPreview> preview(
    Uint8List bytes, {
    required String fileName,
    String? password,
  }) async {
    if (InvsaveCodec.isProtected(bytes)) {
      if (password == null) throw const SavePasswordRequired();
      bytes = await InvsaveCodec.unprotect(bytes, password);
    }
    final package = await _run(_decoder(bytes));
    final manifest = package.manifest;
    if (manifest.schemaVersion > AppDatabase.latestSchemaVersion) {
      throw DataError(
        'Este save foi gerado por uma versão mais nova do Patrion (schema '
        '${manifest.schemaVersion}; esta versão conhece até o '
        '${AppDatabase.latestSchemaVersion}). Atualize o aplicativo para '
        'importá-lo.',
      );
    }
    final schemas = await _tables.schemas();
    final tables = SaveContents.upgrade(
      package.tables,
      from: manifest.schemaVersion,
      to: AppDatabase.latestSchemaVersion,
    );
    SaveContents.validate(tables, schemas);
    final market =
        manifest.schemaVersion == AppDatabase.latestSchemaVersion &&
            _market != null
        ? package.market
        : const <String, List<Map<String, String?>>>{};
    _market?.validate(market);
    final plan = await _plan(manifest, tables, schemas, const {});
    return ImportPreview(
      fileName: fileName,
      manifest: manifest,
      tables: tables,
      schemas: schemas,
      plan: plan,
      fromThisDevice: manifest.deviceId == _sync.deviceId,
      warnings: await _consistencyOf(plan, schemas),
      market: market,
    );
  }

  /// Inconsistências novas que a carteira real teria depois de aplicar
  /// [preview] com as escolhas [resolutions] (a prévia recalcula quando o
  /// usuário troca a versão de um conflito). Não altera nada.
  Future<List<ImportWarning>> consistency(
    ImportPreview preview, {
    Map<RowRef, MergeSide> resolutions = const {},
  }) async {
    final schemas = await _tables.schemas();
    final plan = await _plan(
      preview.manifest,
      preview.tables,
      schemas,
      resolutions,
    );
    return _consistencyOf(plan, schemas);
  }

  /// Aplica [plan] numa transação que é sempre desfeita, recalcula a
  /// carteira dentro dela e compara as inconsistências com as de antes.
  Future<List<ImportWarning>> _consistencyOf(
    MergePlan plan,
    Map<String, SyncTableSchema> schemas,
  ) async {
    final portfolio = _portfolio;
    if (portfolio == null || plan.isEmpty) return const [];
    String keyOf(PortfolioIssue i) => '${i.kind.name}|${i.operationId}';
    final before = {
      for (final i in (await portfolio.load()).state.issues) keyOf(i),
    };
    var warnings = const <ImportWarning>[];
    try {
      await _tables.transaction(() async {
        await _tables.apply(plan, schemas, dryRun: true);
        final after = await portfolio.load();
        final operations = {for (final o in after.operations) o.id: o};
        warnings = [
          for (final issue in after.state.issues)
            if (!before.contains(keyOf(issue)))
              if (operations[issue.operationId] case final op?)
                ImportWarning(
                  kind: issue.kind,
                  date: issue.date,
                  operationType: op.type,
                  assetSymbol: after.assets[op.assetId]?.symbol,
                  accountLabel: after.accountLabel(op.accountId),
                )
              else
                ImportWarning(kind: issue.kind, date: issue.date),
        ];
        throw const _DryRunRollback();
      });
    } on _DryRunRollback {
      // Esperado: a transação da prévia nunca é confirmada.
    }
    return warnings;
  }

  /// Aplica a importação: backup automático, depois mesclagem numa única
  /// transação (recalculada com o banco de agora e as escolhas dos
  /// conflitos). Se algo falhar, nada é alterado.
  Future<ImportResult> apply(
    ImportPreview preview, {
    Map<RowRef, MergeSide> resolutions = const {},
  }) async {
    final backup = await _backups.createAutomatic(BackupReason.preImport);
    final manifest = preview.manifest;
    try {
      final plan = await _tables.transaction(() async {
        final schemas = await _tables.schemas();
        final plan = await _plan(
          manifest,
          preview.tables,
          schemas,
          resolutions,
        );
        if (plan.maxIncomingHlc != null) {
          await _sync.receive(Hlc.parse(plan.maxIncomingHlc!));
        }
        await _tables.apply(plan, schemas, beforeWrite: beforeWrite);
        if (preview.market.isNotEmpty) await _market?.merge(preview.market);
        if (!preview.fromThisDevice) {
          await _peers.recordImport(
            deviceId: manifest.deviceId,
            deviceName: manifest.deviceName,
            maxHlc: manifest.maxHlc,
            knownHlcOfThisDevice: manifest.knownHlcOf(_sync.deviceId),
            at: formatInstant(_clock.now()),
          );
        }
        return plan;
      });
      await _peers.addHistory(
        direction: 'import',
        fileName: preview.fileName,
        at: formatInstant(_clock.now()),
        counts: _countsOf(plan),
        result: 'ok',
        peerDeviceId: manifest.deviceId,
        peerName: manifest.deviceName,
        maxHlc: manifest.maxHlc,
      );
      _log.info(
        'Save importado: ${plan.totalChanges} alterações, '
        '${preview.marketRecords} registros de mercado, '
        '${plan.conflicts.length} conflitos, '
        '${plan.unifications.length} unificações',
      );
      return ImportResult(plan: plan, backup: backup);
    } catch (error, stack) {
      _log.severe('Importação do save falhou; nada foi alterado', error, stack);
      await _peers.addHistory(
        direction: 'import',
        fileName: preview.fileName,
        at: formatInstant(_clock.now()),
        counts: const {},
        result: 'failed',
        peerDeviceId: manifest.deviceId,
        peerName: manifest.deviceName,
        maxHlc: manifest.maxHlc,
        message: error is AppError ? error.message : 'erro interno',
      );
      if (error is AppError) rethrow;
      throw InternalError(
        'A importação falhou e foi desfeita. Nada foi alterado.',
        cause: error,
      );
    }
  }

  Future<MergePlan> _plan(
    SaveManifest manifest,
    Map<String, List<SyncRow>> incoming,
    Map<String, SyncTableSchema> schemas,
    Map<RowRef, MergeSide> resolutions,
  ) async {
    final local = await _tables.readAll(schemas);
    final MergeContext context;
    if (manifest.deviceId == _sync.deviceId) {
      // Save deste próprio PC: tudo nele já foi visto aqui.
      context = MergeContext(
        peerKnowsLocalUpTo: manifest.maxHlc,
        localKnowsPeerUpTo: manifest.maxHlc,
      );
    } else {
      final peer = await _peers.peer(manifest.deviceId);
      context = MergeContext(
        peerKnowsLocalUpTo: _max(
          peer?.lastHlcSent,
          manifest.knownHlcOf(_sync.deviceId),
        ),
        localKnowsPeerUpTo: peer?.lastHlcReceived,
      );
    }
    final now = formatInstant(_clock.now());
    if (!useIsolate) {
      return MergePlanner(schemas.values).plan(
        local: local,
        incoming: incoming,
        context: context,
        resolutions: resolutions,
        newId: _sync.newId,
        now: now,
      );
    }
    return Isolate.run(
      _planner(
        schemas.values.toList(),
        local,
        incoming,
        context,
        resolutions,
        now,
      ),
    );
  }

  // As funções enviadas ao isolate são montadas em métodos estáticos, só
  // com os dados: um fecho dentro de um método da instância levaria o
  // serviço (e o banco) junto.

  static (Uint8List, SaveManifest) Function() _encoder(
    SaveManifest manifest,
    Map<String, List<SyncRow>> data,
    MarketRows? market,
  ) =>
      () => InvsaveCodec.encodeWithManifest(manifest, data, market: market);

  static SavePackage Function() _decoder(Uint8List bytes) =>
      () => InvsaveCodec.decode(bytes);

  /// Plano da mesclagem fora do isolate da tela. Os ids novos (apelidos da
  /// unificação de cadastros) saem do mesmo gerador UUID v7 do app.
  static MergePlan Function() _planner(
    List<SyncTableSchema> schemas,
    Map<String, List<SyncRow>> local,
    Map<String, List<SyncRow>> incoming,
    MergeContext context,
    Map<RowRef, MergeSide> resolutions,
    String now,
  ) =>
      () => MergePlanner(schemas).plan(
        local: local,
        incoming: incoming,
        context: context,
        resolutions: resolutions,
        newId: const IdGenerator().newId,
        now: now,
      );

  static Map<String, Object?> _countsOf(MergePlan plan) => {
    for (final e in plan.changes.entries) e.key: e.value.toJson(),
    'conflicts': plan.conflicts.length,
    'unifications': plan.unifications.length,
    'duplicates': plan.duplicates.length,
  };

  static String? _max(String? a, String? b) {
    if (a == null || a.isEmpty) return b;
    if (b == null || b.isEmpty) return a;
    return a.compareTo(b) >= 0 ? a : b;
  }
}

/// Desfaz a transação da prévia (nunca sai de [SaveService]).
class _DryRunRollback implements Exception {
  const _DryRunRollback();
}

/// O save é protegido por senha e ela não foi informada: a tela pede a
/// senha e chama a prévia de novo.
class SavePasswordRequired implements Exception {
  const SavePasswordRequired();

  @override
  String toString() => 'SavePasswordRequired';
}
