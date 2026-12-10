/// Builds sms: / mailto: links with a prefilled Hebrew message.
///
/// These only build URIs. The app opens them with url_launcher when the user
/// taps a button - the user then still has to press "send" in their own
/// messaging app. Nothing is ever sent automatically.
class ContactLinks {
  static const subject = 'התראת אבטחה: זוהתה תנועה בבית';

  static String message({String? contactName, DateTime? at}) {
    final when = at ?? DateTime.now();
    final hh = when.hour.toString().padLeft(2, '0');
    final mm = when.minute.toString().padLeft(2, '0');
    final greeting = (contactName == null || contactName.isEmpty)
        ? 'שלום'
        : 'שלום $contactName';
    return '$greeting, מערכת האבטחה שלי זיהתה תנועה בבית בשעה $hh:$mm '
        'בזמן שהיא הייתה דרוכה. אשמח שתבדוק/י אם הכול בסדר.';
  }

  static Uri sms(String phone, String body) {
    final number = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    return Uri.parse('sms:$number?body=${Uri.encodeComponent(body)}');
  }

  static Uri email(String address, String subject, String body) {
    return Uri.parse(
      'mailto:${address.trim()}?subject=${Uri.encodeComponent(subject)}'
      '&body=${Uri.encodeComponent(body)}',
    );
  }
}
