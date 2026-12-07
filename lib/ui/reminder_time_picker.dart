import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:material_ui/material_ui.dart';

import 'phone.dart';

Future<TimeOfDay?> pickReminderTime(BuildContext context, TimeOfDay initial) {
  if (!usesCupertino) {
    return showTimePicker(
      context: context,
      initialTime: initial,
      initialEntryMode: TimePickerEntryMode.input,
      helpText: '提醒时间',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
  }
  var selected = initial;
  return ios.showCupertinoModalPopup<TimeOfDay>(
    context: context,
    builder: (context) => Container(
      color: ios.CupertinoColors.systemBackground.resolveFrom(context),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 300,
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ios.CupertinoButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('取消'),
                  ),
                  const Text('提醒时间'),
                  ios.CupertinoButton(
                    onPressed: () => Navigator.pop(context, selected),
                    child: const Text('确定'),
                  ),
                ],
              ),
              Expanded(
                child: ios.CupertinoDatePicker(
                  mode: ios.CupertinoDatePickerMode.time,
                  use24hFormat: true,
                  initialDateTime: DateTime(
                    2000,
                    1,
                    1,
                    initial.hour,
                    initial.minute,
                  ),
                  onDateTimeChanged: (time) =>
                      selected = TimeOfDay.fromDateTime(time),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
