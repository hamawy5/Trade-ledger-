import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'data/ledger_repository.dart';
import 'data/supabase_service.dart';
import 'screens/app_shell.dart';
import 'screens/auth_screen.dart';
import 'state/ledger_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseService.initializeIfConfigured();
  runApp(TradeLedgerApp(repository: LocalLedgerRepository()));
}

class TradeLedgerApp extends StatelessWidget {
  const TradeLedgerApp({super.key, required this.repository});

  final LedgerRepository repository;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => LedgerController(repository)..init(),
      child: MaterialApp(
        title: 'TradeLedger',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const _AppBootstrap(),
      ),
    );
  }
}

class _AppBootstrap extends StatelessWidget {
  const _AppBootstrap();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    if (!controller.isLoaded) {
      return const Scaffold(
        backgroundColor: AppColors.canvas,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.navy),
        ),
      );
    }
    if (controller.needsAuthGate) {
      return const AuthScreen();
    }
    return const AppShell();
  }
}
