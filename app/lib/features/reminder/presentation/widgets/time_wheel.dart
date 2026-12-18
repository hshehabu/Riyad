import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/ethiopian_time.dart';

/// The time on a wheel, in minutes after midnight. In Amharic it is the Ethiopian clock:
/// the part of the day next to it changes by itself as the hours go round.
class TimeWheel extends StatefulWidget {
  const TimeWheel({super.key, required this.minutes, required this.onChanged});

  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  State<TimeWheel> createState() => _TimeWheelState();
}

class _TimeWheelState extends State<TimeWheel> {
  late int _hour = widget.minutes ~/ 60, _minute = widget.minutes % 60;
  late final _hours = FixedExtentScrollController(initialItem: _hour);
  late final _minutes = FixedExtentScrollController(initialItem: _minute);

  static const _row = 38.0;

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final style = TextStyle(fontSize: 22, color: p.title);
    if (Localizations.localeOf(context).languageCode != 'am') {
      final now = DateTime.now();
      return CupertinoTheme(
        data: CupertinoThemeData(
          brightness: Theme.of(context).brightness,
          textTheme: CupertinoTextThemeData(dateTimePickerTextStyle: style),
        ),
        child: CupertinoDatePicker(
          mode: CupertinoDatePickerMode.time,
          use24hFormat: MediaQuery.alwaysUse24HourFormatOf(context),
          initialDateTime: DateTime(now.year, now.month, now.day, _hour, _minute),
          onDateTimeChanged: (d) => widget.onChanged(d.hour * 60 + d.minute),
        ),
      );
    }

    Widget wheel(FixedExtentScrollController at, int count, String Function(int) text, ValueChanged<int> onPick) =>
        SizedBox(
          width: 64,
          child: CupertinoPicker.builder(
            scrollController: at,
            itemExtent: _row,
            selectionOverlay: null,
            onSelectedItemChanged: (i) {
              onPick(i % count);
              widget.onChanged(_hour * 60 + _minute);
            },
            itemBuilder: (_, i) => Center(child: Text(text(i % count), style: style)),
          ),
        );

    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          height: _row,
          decoration: BoxDecoration(color: p.secondaryNeutral, borderRadius: BorderRadius.circular(AppPalette.radius)),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            wheel(_hours, 24, (h) => '${EthiopianTime.hour(h)}', (h) => setState(() => _hour = h)),
            Text(':', style: style),
            wheel(_minutes, 60, (m) => '$m'.padLeft(2, '0'), (m) => _minute = m),
            const SizedBox(width: 8),
            SizedBox(
              width: 84,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: Text(
                  EthiopianTime.period(_hour),
                  key: ValueKey(EthiopianTime.period(_hour)),
                  style: TextStyle(fontSize: 18, color: p.primary),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
