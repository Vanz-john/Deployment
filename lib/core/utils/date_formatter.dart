// lib/core/utils/date_formatter.dart
import 'package:intl/intl.dart';

class DateFormatter {
  DateFormatter._();

  static final DateFormat _yMd = DateFormat('yyyy-MM-dd');

  static String formatDate(DateTime date) {
    return _yMd.format(date);
  }
}

