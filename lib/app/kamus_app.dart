import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../state/kamus_state.dart';
import 'main_shell.dart';

class KamusBootstrapApp extends StatefulWidget {
  const KamusBootstrapApp({super.key, this.stateFactory});

  final KamusState Function()? stateFactory;

  @override
  State<KamusBootstrapApp> createState() => _KamusBootstrapAppState();
}

class _KamusBootstrapAppState extends State<KamusBootstrapApp> {
  KamusState? _state;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final nextState = (widget.stateFactory ?? KamusState.new)();
    try {
      await nextState.load();
      if (!mounted) {
        nextState.dispose();
        return;
      }
      _state?.dispose();
      setState(() {
        _state = nextState;
        _loading = false;
      });
    } catch (error) {
      nextState.dispose();
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _state?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_state != null && !_loading && _error == null) {
      return KamusKutaiApp(state: _state!);
    }
    if (_error != null) {
      return StartupErrorApp(error: _error!, onRetry: _load);
    }
    return MaterialApp(
      title: 'Kamus Bahasa Kutai',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  'Memuat Kamus Bahasa Kutai...',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Menyiapkan indeks kosakata dan kategori lokal.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key, required this.error, this.onRetry});

  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kamus Bahasa Kutai',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: Builder(
        builder: (innerContext) {
          final colors = Theme.of(innerContext).colorScheme;
          return Scaffold(
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 48,
                        color: colors.error,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Gagal memuat data kamus',
                        style: Theme.of(innerContext)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$error',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          height: 1.45,
                        ),
                      ),
                      if (onRetry != null) ...[
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          onPressed: onRetry,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Muat ulang kamus'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class KamusKutaiApp extends StatelessWidget {
  const KamusKutaiApp({super.key, required this.state});

  final KamusState state;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: state.darkModeNotifier,
      builder: (context, isDarkMode, _) {
        return MaterialApp(
          title: 'Kamus Bahasa Kutai',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
          home: MainShell(state: state),
        );
      },
    );
  }
}
