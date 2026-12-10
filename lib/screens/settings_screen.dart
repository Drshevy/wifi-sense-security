import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../sensing/motion_detector.dart';
import '../state/auth_controller.dart';
import '../state/security_controller.dart';
import '../state/settings_controller.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    final s = context.read<SettingsController>();
    _name = TextEditingController(text: s.contactName);
    _phone = TextEditingController(text: s.contactPhone);
    _email = TextEditingController(text: s.contactEmail);
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _saveContact() async {
    if (!_formKey.currentState!.validate()) return;
    await context.read<SettingsController>().setContact(
      name: _name.text,
      phone: _phone.text,
      email: _email.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('איש הקשר נשמר')));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final theme = Theme.of(context);
    final email = context.watch<AuthController>().email;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'הגדרות',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        if (email != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'מחובר כ: $email',
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.start,
            ),
          ),
        const SizedBox(height: 20),
        Text('איש קשר מהימן', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          'ההודעה לא נשלחת אוטומטית. בעת התראה תוכלו ללחוץ ולשלוח בעצמכם.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(
                  labelText: 'שם',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(
                  labelText: 'טלפון (ל-SMS)',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return null;
                  return RegExp(r'^\+?[0-9\-\s]{7,15}$').hasMatch(t)
                      ? null
                      : 'מספר טלפון לא תקין';
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(
                  labelText: 'אימייל',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return null;
                  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(t)
                      ? null
                      : 'כתובת אימייל לא תקינה';
                },
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _saveContact,
                child: const Text('שמור איש קשר'),
              ),
            ],
          ),
        ),
        const Divider(height: 40),
        Text('רגישות זיהוי', style: theme.textTheme.titleLarge),
        Slider(
          value: settings.sensitivity,
          divisions: 10,
          label: '${(settings.sensitivity * 100).round()}%',
          onChanged: settings.setSensitivity,
        ),
        Text(
          'סף נוכחי: ${MotionDetector.thresholdForSensitivity(settings.sensitivity).toStringAsFixed(2)} '
          '(רגישות גבוהה = סף נמוך = יותר התראות שווא)',
          style: theme.textTheme.bodyMedium,
        ),
        const Divider(height: 40),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('מצב סימולציה', style: TextStyle(fontSize: 20)),
          subtitle: Text(
            settings.simulationEnabled
                ? 'נתוני CSI מדומים (MockCsiSource)'
                : 'מקבל נתונים ממרכז חישה אמיתי ב-UDP פורט ${settings.hubPort}',
          ),
          value: settings.simulationEnabled,
          onChanged: settings.setSimulationEnabled,
        ),
        const SizedBox(height: 8),
        Text('מראה', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(
              value: ThemeMode.system,
              icon: Icon(Icons.brightness_auto),
              label: Text('מערכת'),
            ),
            ButtonSegment(
              value: ThemeMode.light,
              icon: Icon(Icons.light_mode),
              label: Text('בהיר'),
            ),
            ButtonSegment(
              value: ThemeMode.dark,
              icon: Icon(Icons.dark_mode),
              label: Text('כהה'),
            ),
          ],
          selected: {settings.themeMode},
          onSelectionChanged: (s) => settings.setThemeMode(s.first),
        ),
        const Divider(height: 40),
        OutlinedButton.icon(
          onPressed: () async {
            await context.read<SecurityController>().disarm();
            if (!context.mounted) return;
            await context.read<AuthController>().logout();
          },
          icon: const Icon(Icons.logout),
          label: const Text('התנתקות'),
        ),
        const SizedBox(height: 16),
        Text(
          'אב-טיפוס בלבד. אינו מערכת אזעקה מאושרת.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
