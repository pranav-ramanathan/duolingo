import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/licenses.dart';
import 'app/onboarding.dart';
import 'app/shell.dart';
import 'app/system_bars.dart';
import 'art/fox.dart';
import 'audio/speech.dart';
import 'core/model.dart';
import 'perf/perf.dart';
import 'ui/kit.dart';

void main() {
  final entry = Perf.entryUs;
  WidgetsFlutterBinding.ensureInitialized();
  Perf.install(entry);
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  LicenseRegistry.addLicense(() => appLicenses(rootBundle));
  runApp(const SendaApp());
}

ThemeData _theme(Brightness brightness, {bool highContrast = false}) {
  final base = sendaTheme(brightness, highContrast: highContrast);
  return base.copyWith(
    appBarTheme: base.appBarTheme.copyWith(
      systemOverlayStyle: systemBarsFor(brightness),
    ),
  );
}

class SendaApp extends StatefulWidget {
  const SendaApp({super.key, this.load});

  final Future<LearningState> Function()? load;

  @override
  State<SendaApp> createState() => _SendaAppState();
}

class _SendaAppState extends State<SendaApp> {
  final _light = _theme(Brightness.light);
  final _dark = _theme(Brightness.dark);
  final _highContrastLight = _theme(Brightness.light, highContrast: true);
  final _highContrastDark = _theme(Brightness.dark, highContrast: true);
  var _messenger = GlobalKey<ScaffoldMessengerState>();
  late final AppLifecycleListener _lifecycle;
  LearningState? _state;
  ({bool dark, bool onboarded, bool saveFailed})? _view;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => _state?.refreshDay());
    unawaited(_load());
  }

  Future<void> _load() async {
    if (_failed) setState(() => _failed = false);
    final trace = Perf.start(PerfOp.modelLoad);
    try {
      final state = await (widget.load ?? LearningState.load)();
      trace?.finish(success: !state.saveFailed);
      if (!mounted) {
        state.dispose();
        return;
      }
      _state = state..addListener(_update);
      _update();
      Perf.ready(success: !state.saveFailed);
    } catch (error, stack) {
      trace?.finish(success: false);
      Perf.ready(success: false);
      developer.log('Could not load Senda', error: error, stackTrace: stack);
      if (mounted) setState(() => _failed = true);
    }
  }

  void _update() {
    final previous = _state!;
    final state = previous.activeLearner;
    if (previous != state) {
      previous.removeListener(_update);
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
      unawaited(Speech.stop());
      _state = state..addListener(_update);
      _messenger = GlobalKey<ScaffoldMessengerState>();
      _view = null;
    }
    final next = (
      dark: state.dark,
      onboarded: state.onboarded,
      saveFailed: state.saveFailed,
    );
    // The screens listen for XP and lesson changes themselves.
    if (_view == next) return;
    final messengerKey = _messenger;
    if (_view?.onboarded != true &&
        next.onboarded &&
        state.learners.length > 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        messengerKey.currentState?.showSnackBar(
          SnackBar(content: Text('Learning as ${state.name}')),
        );
      });
    }
    if ((_view?.saveFailed ?? false) != next.saveFailed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final messenger = messengerKey.currentState;
        if (messenger == null) return;
        if (!state.saveFailed) {
          messenger.hideCurrentMaterialBanner();
          return;
        }
        messenger.showMaterialBanner(
          MaterialBanner(
            content: const Text('Progress isn’t saving on this device.'),
            actions: [
              TextButton(
                onPressed: messenger.hideCurrentMaterialBanner,
                child: const Text('Dismiss'),
              ),
            ],
          ),
        );
      });
    }
    setState(() => _view = next);
  }

  @override
  void dispose() {
    if (_state == null) Perf.ready(success: false);
    _lifecycle.dispose();
    _state?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    return MaterialApp(
      // Replace the navigator, its overlays and every visited tab on a switch.
      key: ObjectKey(_messenger),
      title: 'Senda',
      restorationScopeId: 'senda',
      scaffoldMessengerKey: _messenger,
      debugShowCheckedModeBanner: false,
      theme: _light,
      darkTheme: _dark,
      highContrastTheme: _highContrastLight,
      highContrastDarkTheme: _highContrastDark,
      themeMode: state?.dark == true ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemBarsFor(Theme.of(context).brightness),
        child: child!,
      ),
      home: state == null
          ? _OpeningScreen(retry: _failed ? _load : null)
          : RestorationScope(
              restorationId: 'learner-${state.learnerId}',
              child: state.onboarded
                  ? SendaShell(state: state)
                  : Onboarding(state: state),
            ),
    );
  }
}

class _OpeningScreen extends StatelessWidget {
  const _OpeningScreen({required this.retry});

  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: retry == null
              ? const CircularProgressIndicator(semanticsLabel: 'Opening Senda')
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SendaFox(pose: FoxPose.think),
                        const SizedBox(height: 12),
                        Text(
                          'We couldn’t open your Spanish course.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 24),
                        ActionButton(label: 'Retry', onPressed: retry),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
