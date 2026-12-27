import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/theme_provider.dart';
import '../providers/upload_queue_provider.dart';

class NetBanner extends StatefulWidget {
  const NetBanner({super.key});

  @override
  State<NetBanner> createState() => _NetBannerState();
}

class _NetBannerState extends State<NetBanner> {
  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _offline = false;
  bool _receivedEvent = false;
  bool _showBackOnline = false;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _checkInitial();
    _sub = Connectivity().onConnectivityChanged.listen(_onChanged);
  }

  Future<void> _checkInitial() async {
    try {
      final res = await Connectivity().checkConnectivity();
      if (mounted && !_receivedEvent) _onChanged(res, initial: true);
    } on Exception {
      // The stream remains subscribed even when the initial query fails.
      return;
    }
  }

  void _onChanged(List<ConnectivityResult> results, {bool initial = false}) {
    if (!mounted) return;
    final isOff =
        results.isEmpty || results.every((r) => r == ConnectivityResult.none);
    if (!initial) _receivedEvent = true;
    context.read<UploadQueueProvider>().setOnline(!isOff);
    if (isOff == _offline) return;
    _hideTimer?.cancel();

    if (isOff) {
      setState(() {
        _offline = true;
        _showBackOnline = false;
      });
    } else {
      final wasOffline = _offline;
      setState(() {
        _offline = false;
        _showBackOnline = !initial && wasOffline;
      });
      if (_showBackOnline) {
        _hideTimer = Timer(const Duration(milliseconds: 2500), () {
          if (mounted) setState(() => _showBackOnline = false);
        });
      }
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _hideTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _offline || _showBackOnline;
    if (!visible) return const SizedBox.shrink();
    final c = context.watch<ThemeProvider>().colors(context);
    return Material(
      color: _offline ? c.no : c.ok,
      child: SafeArea(
        bottom: false,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          alignment: Alignment.center,
          child: Text(
            _offline
                ? 'لا يوجد اتصال بالإنترنت — ستُرفع صورك تلقائياً عند عودته'
                : 'عاد الاتصال ✓',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
