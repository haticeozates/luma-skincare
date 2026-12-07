import 'package:flutter/material.dart';

Future<TimeOfDay?> pickReminderTime(
  BuildContext context,
  int hour,
  int minute,
) {
  return showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: hour, minute: minute),
  );
}

String formatTime(int hour, int minute) {
  return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}
