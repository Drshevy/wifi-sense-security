import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/contact_notifier.dart';
import '../state/security_controller.dart';
import '../state/settings_controller.dart';

/// Full-screen red warning, shown while [SecurityController.alertActive].
///
/// Nothing is sent automatically: the SMS / email buttons only open the
/// user's own messaging app with a prefilled message.
class AlertScreen extends StatefulWidget {
  const AlertScreen({super.key});

  @override
  State<AlertScreen> createState() => _AlertScreenState();
}

class _AlertScreenState extends State<AlertScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _open(BuildContext context, Uri uri) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    var ok = false;
    try {
      ok = await launchUrl(uri);
    } catch (_) {}
    if (!ok) {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('לא נמצאה אפליקציה שיכולה לפתוח את ההודעה'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sec = context.read<SecurityController>();
    final settings = context.watch<SettingsController>();
    final message = ContactLinks.message(contactName: settings.contactName);

    return Material(
      color: Colors.transparent,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) => Container(
          color: Color.lerp(
            const Color(0xFFB71C1C),
            const Color(0xFFE53935),
            _pulse.value,
          ),
          child: child,
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 140,
                  color: Colors.white,
                ),
                const SizedBox(height: 12),
                const Text(
                  'זוהתה תנועה!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 44,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'המערכת הייתה דרוכה וזיהתה תנועה בבית',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 22),
                ),
                const Spacer(),
                if (settings.contactPhone.isNotEmpty)
                  _AlertButton(
                    icon: Icons.sms,
                    label:
                        'שלח SMS ל${settings.contactName.isEmpty ? "איש הקשר" : settings.contactName}',
                    onPressed: () => _open(
                      context,
                      ContactLinks.sms(settings.contactPhone, message),
                    ),
                  ),
                if (settings.contactEmail.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _AlertButton(
                    icon: Icons.email,
                    label: 'שלח אימייל',
                    onPressed: () => _open(
                      context,
                      ContactLinks.email(
                        settings.contactEmail,
                        ContactLinks.subject,
                        message,
                      ),
                    ),
                  ),
                ],
                if (!settings.hasContact)
                  const Text(
                    'לא הוגדר איש קשר. אפשר להגדיר בהגדרות.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 18),
                  )
                else
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'הכפתורים פותחים הודעה מוכנה. דבר לא נשלח עד שתלחצו "שלח" באפליקציית ההודעות.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 15),
                    ),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFFB71C1C),
                    minimumSize: const Size.fromHeight(72),
                  ),
                  onPressed: () => sec.dismissAlert(disarmSystem: true),
                  child: const Text('הכול בסדר - נטרל את המערכת'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white, width: 2),
                    minimumSize: const Size.fromHeight(60),
                  ),
                  onPressed: () => sec.dismissAlert(disarmSystem: false),
                  child: const Text('השתק והמשך דריכות'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AlertButton extends StatelessWidget {
  const _AlertButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: Colors.black87,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(64),
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: 30),
      label: Text(label),
    );
  }
}
