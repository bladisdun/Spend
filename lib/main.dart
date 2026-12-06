import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';

import 'data/app_state.dart';
import 'data/models.dart' show TxType;
import 'data/reminders.dart';
import 'data/repo.dart';
import 'data/widget_publisher.dart';
import 'ui/budgets_screen.dart';
import 'ui/fade_indexed_stack.dart';
import 'ui/floating_nav.dart';
import 'ui/home_screen.dart';
import 'ui/recurring_screen.dart';
import 'ui/shopping_screen.dart';
import 'ui/summary_screen.dart';
import 'ui/shell_nav.dart';
import 'ui/theme.dart';
import 'ui/wallets_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_CO');
  final db = await openGastosDb(p.join(await getDatabasesPath(), 'gastos.db'));
  final state = AppState(Repo(db),
      reminders: LocalReminderScheduler(), widgets: Platform.isAndroid ? HomeWidgetPublisher() : null);
  await state.init();
  runApp(ChangeNotifierProvider.value(value: state, child: const GastosApp()));
}

final navigatorKey = GlobalKey<NavigatorState>();

/// Toques en los widgets de Android: wallet://add-expense y wallet://pending.
void _handleWidgetLink(Uri? uri) {
  final ctx = navigatorKey.currentContext;
  if (uri == null || ctx == null || uri.scheme != 'wallet') return;
  switch (uri.host) {
    case 'add-expense':
      openAdd(ctx, type: TxType.expense);
    case 'pending':
      openRecurringScreen(ctx);
  }
}

class GastosApp extends StatelessWidget {
  const GastosApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        navigatorKey: navigatorKey,
        title: 'Wallet',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        themeMode: ThemeMode.light,
        locale: const Locale('es', 'CO'),
        supportedLocales: const [Locale('es', 'CO'), Locale('es')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const Shell(),
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  static const _pages = [
    HomeScreen(),
    WalletsScreen(),
    SummaryScreen(),
    BudgetsScreen(),
    ShoppingScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (Platform.isAndroid) {
      // Toque en un widget: con la app cerrada (inicial) o ya abierta (stream).
      HomeWidget.initiallyLaunchedFromHomeWidget().then(_handleWidgetLink).catchError((_) {});
      HomeWidget.widgetClicked.listen(_handleWidgetLink, onError: (_) {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Al volver a la app (otro día, por ejemplo) se ponen al día los rendimientos.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<AppState>().refreshAccrual();
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: shellTab,
        builder: (context, tab, _) => Scaffold(
          extendBody: true,
          body: FadeIndexedStack(index: tab, children: _pages),
          bottomNavigationBar: FloatingNavBar(
            selected: tab,
            onSelected: (i) => shellTab.value = i,
            items: const [
              NavItem(Icons.home_outlined, Icons.home, 'Inicio'),
              NavItem(Icons.account_balance_wallet_outlined, Icons.account_balance_wallet, 'Carteras'),
              NavItem(Icons.pie_chart_outline, Icons.pie_chart, 'Resumen'),
              NavItem(Icons.flag_outlined, Icons.flag, 'Presupuestos'),
              NavItem(Icons.shopping_cart_outlined, Icons.shopping_cart, 'Compras'),
            ],
          ),
        ),
      );
}
