import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../application/simulators/simulator_presets.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/hypothetical/hypo_compare_screen.dart';
import '../screens/hypothetical/hypo_detail_screen.dart';
import '../screens/hypothetical/hypo_editor_screen.dart';
import '../screens/hypothetical/hypo_list_screen.dart';
import '../screens/simulators/comparator_screen.dart';
import '../screens/simulators/compound_screen.dart';
import '../screens/simulators/goal_screen.dart';
import '../screens/simulators/retirement_screen.dart';
import '../screens/imports/b3_import_screen.dart';
import '../screens/income/income_screen.dart';
import '../screens/operations/operations_screen.dart';
import '../screens/portfolio/asset_detail_screen.dart';
import '../screens/portfolio/portfolio_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/tax/tax_screen.dart';
import '../shell/app_shell.dart';

/// Endereços das telas.
abstract final class Routes {
  static const dashboard = '/';
  static const portfolio = '/carteira';

  /// Abas do Painel além da Visão geral (M-11): `/painel/rentabilidade`,
  /// `/painel/comparacao` e `/painel/risco`.
  static String dashboardTab(String tab) => '/painel/$tab';
  static const income = '/renda';

  /// Imposto de Renda: auxílio à declaração anual (IR parte A).
  static const tax = '/imposto-de-renda';

  /// Carteiras hipotéticas e backtest (F9).
  static const hypos = '/simulacoes';
  static const hypoNew = '/simulacoes/nova';
  static const hypoCompare = '/simulacoes/comparar';
  static String hypo(String id) => '/simulacoes/carteira/$id';
  static String hypoEdit(String id) => '/simulacoes/carteira/$id/editar';

  /// Simuladores (F10): a aba da tela Simulações e cada simulador.
  static const simulators = '/simulacoes/simuladores';
  static String simulator(String code) => '/simulacoes/simuladores/$code';
  static const operations = '/operacoes';
  static const b3Import = '/operacoes/importar-b3';
  static const registry = '/configuracoes/corretoras';
  static const settings = '/configuracoes';
  static const security = '/configuracoes/seguranca';
  static const dataSources = '/configuracoes/fontes';
  static const backup = '/configuracoes/backup';
  static const sync = '/configuracoes/sincronizacao';
  static const about = '/configuracoes/sobre';

  static String asset(String id) => '/carteira/ativo/$id';
}

/// Item da navegação lateral.
class NavDestination {
  const NavDestination({
    required this.path,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Telas de uso diário, na parte de cima do menu (M-02). As das próximas
/// fases (simuladores) entram aqui, antes de Operações.
const navDestinations = [
  NavDestination(
    path: Routes.dashboard,
    label: 'Painel',
    icon: Icons.space_dashboard_outlined,
    selectedIcon: Icons.space_dashboard,
  ),
  NavDestination(
    path: Routes.portfolio,
    label: 'Carteira',
    icon: Icons.pie_chart_outline,
    selectedIcon: Icons.pie_chart,
  ),
  NavDestination(
    path: Routes.income,
    label: 'Renda passiva',
    icon: Icons.payments_outlined,
    selectedIcon: Icons.payments,
  ),
  NavDestination(
    path: Routes.tax,
    label: 'Imposto (IR)',
    icon: Icons.account_balance_outlined,
    selectedIcon: Icons.account_balance,
  ),
  NavDestination(
    path: Routes.hypos,
    label: 'Simulações',
    icon: Icons.science_outlined,
    selectedIcon: Icons.science,
  ),
  NavDestination(
    path: Routes.operations,
    label: 'Operações',
    icon: Icons.receipt_long_outlined,
    selectedIcon: Icons.receipt_long,
  ),
];

/// Rodapé do menu, depois de um divisor: Sincronizar e, sempre por último,
/// Configurações.
const footerDestinations = [
  NavDestination(
    path: Routes.sync,
    label: 'Sincronizar',
    icon: Icons.sync_alt,
    selectedIcon: Icons.sync_alt,
  ),
  NavDestination(
    path: Routes.settings,
    label: 'Configurações',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
  ),
];

Page<void> _page(Widget child) => NoTransitionPage(child: child);

GoRouter createRouter({String initialLocation = Routes.dashboard}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      // Endereços da 1.0.0, mantidos para avisos e atalhos antigos.
      GoRoute(path: '/fontes', redirect: (_, _) => Routes.dataSources),
      GoRoute(path: '/backup', redirect: (_, _) => Routes.backup),
      GoRoute(path: '/sincronizacao', redirect: (_, _) => Routes.sync),
      // Cadastros saiu do menu (M-06): agora em Configurações.
      GoRoute(path: '/cadastros', redirect: (_, _) => Routes.registry),
      // Desempenho saiu do menu (M-11): agora são abas do Painel.
      GoRoute(
        path: '/desempenho',
        redirect: (_, _) => Routes.dashboardTab('rentabilidade'),
      ),
      GoRoute(path: '/painel', redirect: (_, _) => Routes.dashboard),
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: Routes.dashboard,
            pageBuilder: (context, state) => _page(const DashboardScreen()),
          ),
          GoRoute(
            path: '/painel/:tab',
            pageBuilder: (context, state) => _page(
              DashboardScreen(
                tab: DashboardTab.ofPath(state.pathParameters['tab']!),
              ),
            ),
          ),
          GoRoute(
            path: Routes.portfolio,
            pageBuilder: (context, state) => _page(const PortfolioScreen()),
            routes: [
              GoRoute(
                path: 'ativo/:id',
                pageBuilder: (context, state) => _page(
                  AssetDetailScreen(assetId: state.pathParameters['id']!),
                ),
              ),
            ],
          ),
          GoRoute(
            path: Routes.income,
            pageBuilder: (context, state) => _page(const IncomeScreen()),
          ),
          GoRoute(
            path: Routes.tax,
            pageBuilder: (context, state) => _page(const TaxScreen()),
          ),
          GoRoute(
            path: Routes.hypos,
            pageBuilder: (context, state) => _page(const HypoListScreen()),
            routes: [
              GoRoute(
                path: 'nova',
                pageBuilder: (context, state) =>
                    _page(const HypoEditorScreen()),
              ),
              GoRoute(
                path: 'comparar',
                pageBuilder: (context, state) =>
                    _page(const HypoCompareScreen()),
              ),
              GoRoute(
                path: 'simuladores',
                pageBuilder: (context, state) =>
                    _page(const HypoListScreen(simulators: true)),
                routes: [
                  for (final kind in SimulatorKind.values)
                    GoRoute(
                      path: kind.code,
                      pageBuilder: (context, state) => _page(switch (kind) {
                        SimulatorKind.compound => const CompoundScreen(),
                        SimulatorKind.retirement => const RetirementScreen(),
                        SimulatorKind.goal => const GoalScreen(),
                        SimulatorKind.comparator => const ComparatorScreen(),
                      }),
                    ),
                ],
              ),
              GoRoute(
                path: 'carteira/:id',
                pageBuilder: (context, state) => _page(
                  // Uma tela por carteira: o resultado de uma não aparece na
                  // outra.
                  HypoDetailScreen(
                    key: ValueKey(state.pathParameters['id']),
                    portfolioId: state.pathParameters['id']!,
                  ),
                ),
                routes: [
                  GoRoute(
                    path: 'editar',
                    pageBuilder: (context, state) => _page(
                      HypoEditorScreen(
                        key: ValueKey('editar-${state.pathParameters['id']}'),
                        portfolioId: state.pathParameters['id'],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: Routes.operations,
            pageBuilder: (context, state) => _page(const OperationsScreen()),
            routes: [
              GoRoute(
                path: 'importar-b3',
                pageBuilder: (context, state) => _page(const B3ImportScreen()),
              ),
            ],
          ),
          GoRoute(
            path: Routes.settings,
            pageBuilder: (context, state) =>
                _page(const SettingsScreen(section: SettingsSection.general)),
            routes: [
              GoRoute(
                path: ':section',
                pageBuilder: (context, state) => _page(
                  SettingsScreen(
                    section: SettingsSection.ofPath(
                      state.pathParameters['section']!,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
