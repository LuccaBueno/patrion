import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/market/market_data_service.dart';
import '../../../application/market/market_ports.dart';
import '../../../core/errors/app_error.dart';
import '../../../domain/market/tickers.dart';
import '../../../domain/portfolio/codes.dart';
import '../../../domain/portfolio/entities.dart';
import '../../format/labels.dart';
import '../../providers.dart';
import '../../widgets/common.dart';

/// Inclui um ativo no catálogo pelo código, sem nenhuma operação (o
/// catálogo é compartilhado com a carteira real, mas um ativo sem operações
/// não aparece nela). Só o código sai do app (regra 8). Devolve o id.
class AddToCatalogDialog extends ConsumerStatefulWidget {
  const AddToCatalogDialog({super.key});

  @override
  ConsumerState<AddToCatalogDialog> createState() => _AddToCatalogDialogState();
}

class _AddToCatalogDialogState extends ConsumerState<AddToCatalogDialog> {
  final _symbol = TextEditingController();
  TickerInfo? _info;
  String? _message;
  bool _busy = false;

  String get _code => _symbol.text.trim().toUpperCase();

  Future<void> _lookup() async {
    final symbol = _code;
    if (symbol.isEmpty) return;
    final snap = ref.read(portfolioSnapshotProvider).value;
    for (final a in snap?.assets.values ?? const <Asset>[]) {
      if (a.symbol.toUpperCase() == symbol &&
          a.priceSource == PriceSource.market) {
        Navigator.pop(context, a.id);
        return;
      }
    }
    setState(() {
      _busy = true;
      _message = null;
      _info = null;
    });
    final service = ref.read(marketDataServiceProvider);
    TickerLookup? result;
    try {
      if (!Tickers.looksLikeB3(symbol)) {
        result = await service.lookupTicker(symbol, market: Market.crypto.code);
      }
      if (result?.info == null) result = await service.lookupTicker(symbol);
    } on Object {
      result = null;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _info = result?.info;
      if (_info == null || _info!.assetClass == null) {
        _info = null;
        _message = result?.offline == true
            ? 'Sem conexão: não foi possível consultar o código.'
            : 'Código não encontrado nas fontes. O backtest precisa de '
                  'cotações guardadas.';
      }
    });
  }

  Future<void> _add() async {
    final info = _info;
    if (info == null) return;
    final cls = byCode(AssetClass.values, info.assetClass!);
    setState(() => _busy = true);
    try {
      final id = await ref
          .read(registryServiceProvider)
          .createAsset(
            Asset(
              id: '',
              symbol: _code,
              market: cls == AssetClass.crypto ? Market.crypto : Market.b3,
              assetClass: cls,
              name: info.name ?? _code,
              currency: 'BRL',
              country: 'BR',
              priceSource: PriceSource.market,
              isin: info.isin,
              sector: info.sector,
              segment: info.segment,
            ),
          );
      // Histórico em segundo plano, pelas mesmas fontes da carteira (M-08).
      unawaited(ref.read(historyBackfillProvider.notifier).start());
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showError(context, e is AppError ? e : const DataError('Falhou.'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final info = _info;
    return AlertDialog(
      title: const Text('Ativo fora da lista'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Inclui o ativo no catálogo, sem operação na carteira real. O '
              'histórico de cotações é baixado em segundo plano pelas fontes '
              'de sempre; o backtest usa o que estiver guardado.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('catalog-symbol'),
              controller: _symbol,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'Código (ex.: BOVA11, ITUB4, BTC)',
                suffixIcon: IconButton(
                  tooltip: 'Consultar',
                  onPressed: _busy ? null : _lookup,
                  icon: const Icon(Icons.search),
                ),
              ),
              onSubmitted: (_) => _lookup(),
            ),
            const SizedBox(height: 12),
            if (_busy) const LinearProgressIndicator(),
            if (info != null)
              Text(
                '${info.name ?? _code} · '
                '${byCode(AssetClass.values, info.assetClass!).label}',
                key: const Key('catalog-found'),
              ),
            if (_message != null)
              Text(
                _message!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('catalog-add'),
          onPressed: _busy || info == null ? null : _add,
          child: const Text('Incluir'),
        ),
      ],
    );
  }
}
