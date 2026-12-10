import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/security_controller.dart';
import '../widgets/motion_meter.dart';

/// Arm / disarm + live motion indicator.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sec = context.watch<SecurityController>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final Color statusColor;
    final String statusText;
    final IconData statusIcon;
    if (!sec.armed) {
      statusColor = scheme.outline;
      statusText = 'המערכת מנוטרלת';
      statusIcon = Icons.lock_open;
    } else if (sec.inExitDelay) {
      statusColor = Colors.orange;
      statusText = 'מתחמש... יש לצאת מהחדר';
      statusIcon = Icons.timer;
    } else {
      statusColor = Colors.green;
      statusText = 'המערכת דרוכה';
      statusIcon = Icons.lock;
    }

    final level = sec.motionLevel;
    final ratio = (level / (sec.threshold * 2)).clamp(0.0, 1.0);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'מצב המערכת',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        // Big arm/disarm toggle.
        Semantics(
          button: true,
          label: sec.armed ? 'נטרול המערכת' : 'דריכת המערכת',
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: () => sec.armed ? sec.disarm() : sec.arm(),
            child: Ink(
              padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.15),
                border: Border.all(color: statusColor, width: 4),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                children: [
                  Icon(statusIcon, size: 84, color: statusColor),
                  const SizedBox(height: 12),
                  Text(
                    statusText,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    sec.armed ? 'לחצו כדי לנטרל' : 'לחצו כדי לדרוך',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  Switch(
                    value: sec.armed,
                    onChanged: (v) => v ? sec.arm() : sec.disarm(),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.sensors),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'רמת תנועה בזמן אמת',
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    Chip(
                      label: Text(sec.motionNow ? 'תנועה!' : 'שקט'),
                      backgroundColor: sec.motionNow
                          ? scheme.errorContainer
                          : scheme.secondaryContainer,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 18,
                    color: ratio >= 0.5 ? scheme.error : scheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'שונות: ${level.toStringAsFixed(2)}  |  סף זיהוי: ${sec.threshold.toStringAsFixed(2)}',
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 12),
                MotionMeter(history: sec.history, threshold: sec.threshold),
                const SizedBox(height: 8),
                Text(
                  'מקור נתונים: ${sec.sourceLabel}',
                  style: theme.textTheme.bodyMedium,
                ),
                if (sec.sourceError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      sec.sourceError!,
                      style: TextStyle(color: scheme.error),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (sec.isSimulation) ...[
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: sec.simulateMovement,
            icon: const Icon(Icons.directions_walk),
            label: const Text('הדמיית תנועה אנושית'),
          ),
          const SizedBox(height: 8),
          Text(
            'מצב סימולציה פעיל: הנתונים מדומים ואינם מגיעים מהראוטר שלכם. '
            'דרכו את המערכת ולחצו כדי לראות התראה.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
        if (sec.lastAlertAt != null) ...[
          const SizedBox(height: 16),
          ListTile(
            leading: Icon(Icons.history, color: scheme.error),
            title: const Text('התראה אחרונה'),
            subtitle: Text(_fmt(sec.lastAlertAt!)),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          'אב-טיפוס לימודי. אינו מערכת אזעקה מאושרת ואין להסתמך עליו להגנה על רכוש או חיים.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  static String _fmt(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.day)}/${two(t.month)}/${t.year}  ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }
}
