import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/domain/portfolio/entities.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';
import 'package:patrion/domain/portfolio/portfolio_calculator.dart';
import 'package:patrion/domain/portfolio/splits.dart';

/// Precisão única do desdobramento e do grupamento (REVISAO I-8). Dados
/// fictícios.
Decimal d(String s) => Decimal.parse(s);

void main() {
  test('desdobramento e grupamento exatos', () {
    expect(Splits.apply(d('100'), d('1'), d('2')), d('200'));
    expect(Splits.apply(d('1000'), d('10'), d('1')), d('100'));
    expect(Splits.apply(d('150'), d('100'), d('1')), d('1.5'));
  });

  test('dízima: 20 casas, meio para o par', () {
    expect(
      Splits.apply(d('100'), d('3'), d('1')).toString(),
      '33.33333333333333333333',
    );
    expect(
      Splits.apply(d('200'), d('3'), d('1')).toString(),
      '66.66666666666666666667',
    );
  });

  test('o motor de posições usa a mesma conta', () {
    Operation op(String id, OperationType type, {String? qty}) => Operation(
      id: id,
      accountId: 'conta',
      assetId: 'ativo',
      type: type,
      tradeDate: LocalDate(2026, 3, id == 'a' ? 2 : 10),
      currency: 'BRL',
      quantity: qty == null ? null : d(qty),
      unitPrice: qty == null ? null : d('10'),
      ratioFrom: qty == null ? d('3') : null,
      ratioTo: qty == null ? d('1') : null,
    );
    final state = PortfolioCalculator.compute(
      operations: [
        op('a', OperationType.buy, qty: '200'),
        op('b', OperationType.reverseSplit),
      ],
    );
    expect(
      state.positions.single.quantity,
      Splits.apply(d('200'), d('3'), d('1')),
    );
    expect(state.positions.single.totalCost, d('2000'));
  });
}
