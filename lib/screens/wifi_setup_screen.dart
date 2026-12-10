import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/wifi_service.dart';
import '../state/settings_controller.dart';

/// Wi-Fi network selection and (simulated) pairing with a sensing hub.
class WifiSetupScreen extends StatefulWidget {
  const WifiSetupScreen({super.key});

  @override
  State<WifiSetupScreen> createState() => _WifiSetupScreenState();
}

class _WifiSetupScreenState extends State<WifiSetupScreen> {
  final _password = TextEditingController();
  List<WifiNetwork> _networks = const [];
  bool _isMock = true;
  bool _scanning = false;
  WifiNetwork? _selected;
  bool _hidePassword = true;
  bool _pairing = false;
  String? _progress;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scan());
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    setState(() => _scanning = true);
    final result = await context.read<WifiService>().scan();
    if (!mounted) return;
    setState(() {
      _networks = result.networks;
      _isMock = result.isMock;
      _scanning = false;
      if (_selected != null &&
          !_networks.any((n) => n.ssid == _selected!.ssid)) {
        _selected = null;
      }
    });
  }

  Future<void> _connect() async {
    final network = _selected;
    if (network == null) {
      setState(() => _error = 'נא לבחור רשת');
      return;
    }
    final passError = WifiService.validatePassword(network, _password.text);
    if (passError != null) {
      setState(() => _error = passError);
      return;
    }
    final wifi = context.read<WifiService>();
    final settings = context.read<SettingsController>();
    setState(() {
      _pairing = true;
      _error = null;
    });
    await for (final msg in wifi.pairWithHub(network, _password.text)) {
      if (!mounted) return;
      setState(() => _progress = msg);
    }
    await settings.setPairedNetwork(network.ssid);
    if (!mounted) return;
    _password.clear(); // the password is never stored
    setState(() => _pairing = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final settings = context.watch<SettingsController>();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'חיבור ל-Wi-Fi',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: scheme.tertiaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: scheme.onTertiaryContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'חשוב: טלפון רגיל לא יכול לקרוא נתוני CSI מהראוטר. '
                    'כדי לחוש תנועה באמת צריך מרכז חישה (Sensing Hub): '
                    'לוח ESP32 עם ESP32-CSI-Tool, או ראוטר/Raspberry Pi '
                    'תומך Nexmon. המרכז מודד CSI ושולח אותו לאפליקציה. '
                    'כאן הצימוד מדומה.',
                    style: TextStyle(
                      color: scheme.onTertiaryContainer,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (settings.pairedNetwork != null)
          ListTile(
            leading: const Icon(Icons.check_circle, color: Colors.green),
            title: Text('מצומד לרשת: ${settings.pairedNetwork}'),
            subtitle: const Text('(סימולציה)'),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text('רשתות זמינות', style: theme.textTheme.titleLarge),
            ),
            IconButton(
              tooltip: 'סרוק שוב',
              iconSize: 32,
              onPressed: _scanning || _pairing ? null : _scan,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        if (_isMock && !_scanning)
          Text(
            'מוצגת רשימת דוגמה (סריקה אמיתית זמינה רק באנדרואיד עם הרשאת מיקום).',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        if (_scanning) const LinearProgressIndicator(),
        for (final n in _networks)
          Card(
            color: _selected?.ssid == n.ssid ? scheme.primaryContainer : null,
            child: ListTile(
              minVerticalPadding: 14,
              leading: Icon(
                n.bars >= 3
                    ? Icons.wifi
                    : n.bars == 2
                    ? Icons.wifi_2_bar
                    : Icons.wifi_1_bar,
                size: 32,
              ),
              title: Text(
                n.ssid,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.start,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text('${n.rssi} dBm'),
              trailing: Icon(n.secured ? Icons.lock : Icons.lock_open),
              selected: _selected?.ssid == n.ssid,
              onTap: _pairing
                  ? null
                  : () => setState(() {
                      _selected = n;
                      _error = null;
                    }),
            ),
          ),
        const SizedBox(height: 16),
        if (_selected != null && _selected!.secured)
          TextField(
            controller: _password,
            obscureText: _hidePassword,
            enabled: !_pairing,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: 'סיסמת Wi-Fi של ${_selected!.ssid}',
              prefixIcon: const Icon(Icons.key),
              suffixIcon: IconButton(
                tooltip: _hidePassword ? 'הצג סיסמה' : 'הסתר סיסמה',
                icon: Icon(
                  _hidePassword ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: () => setState(() => _hidePassword = !_hidePassword),
              ),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              _error!,
              style: TextStyle(
                color: scheme.error,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        if (_pairing && _progress != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              children: [
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 3),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(_progress!, style: theme.textTheme.titleMedium),
                ),
              ],
            ),
          ),
        if (!_pairing && _progress != null && settings.pairedNetwork != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              _progress!,
              style: theme.textTheme.titleMedium?.copyWith(color: Colors.green),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _pairing ? null : _connect,
          icon: const Icon(Icons.link),
          label: const Text('התחבר וצמד למרכז חישה'),
        ),
      ],
    );
  }
}
