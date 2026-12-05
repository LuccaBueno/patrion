import '../../data/repositories/market_repository.dart';
import '../../domain/market/market_data.dart';
import '../../domain/portfolio/codes.dart';
import '../../domain/portfolio/corporate_actions.dart';
import 'portfolio_query.dart';

/// Desdobramentos, grupamentos e bonificações da B3 já guardados que ainda
/// não foram lançados (REVISAO I-4; `docs/FORMULAS.md` §12.1).
///
/// Só lê: o lançamento passa pelo editor de operações, revisado e
/// confirmado pelo usuário.
class CorporateActionService {
  CorporateActionService(this._market);

  final MarketRepository _market;

  Future<CorporateActionMatch> load(PortfolioSnapshot snap) async {
    final events = <String, List<CorporateEvent>>{};
    for (final a in snap.assets.values) {
      if (a.market != Market.b3) continue;
      final list = [
        for (final e in await _market.events(a.symbol.toUpperCase(), 'B3'))
          if (e.kind.changesQuantity) e,
      ];
      if (list.isNotEmpty) events[a.id] = list;
    }
    if (events.isEmpty) return CorporateActionMatch.empty;
    return CorporateActionMatch.match(
      operations: snap.operations,
      assets: snap.assets,
      events: events,
      today: snap.asOf,
    );
  }
}
