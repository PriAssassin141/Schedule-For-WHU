import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:class_manager/models/card_display_settings.dart';

/// Content adapts to the actual time-slot height without changing its duration.
class CalendarCardContent extends StatelessWidget {
  const CalendarCardContent({
    super.key,
    required this.title,
    required this.time,
    required this.duration,
    required this.display,
    this.location = '',
    this.teacher = '',
    this.category = '',
    this.description = '',
    this.completed = false,
    this.compact = false,
    this.list = false,
  });

  final String title, time, location, teacher, category, description;
  final Duration duration;
  final CardDisplaySettings display;
  final bool completed, compact, list;

  static String durationLabel(Duration duration) {
    final minutes = duration.inMinutes;
    final days = minutes ~/ 1440;
    final hours = minutes % 1440 ~/ 60;
    final rest = minutes % 60;
    return [
      if (days > 0) '$days天',
      if (hours > 0) '$hours小时',
      if (rest > 0 || minutes == 0) '$rest分钟',
    ].join();
  }

  @override
  Widget build(BuildContext context) {
    final lines = <_InfoLine>[
      if (display.showTime) _InfoLine('time', Icons.schedule_outlined, time),
      if (display.showLocation && location.trim().isNotEmpty)
        _InfoLine('location', Icons.location_on_outlined, location.trim()),
      if (display.showTeacher && teacher.trim().isNotEmpty)
        _InfoLine('teacher', Icons.person_outline_rounded, teacher.trim()),
      if (display.showCategory && category.trim().isNotEmpty)
        _InfoLine('category', Icons.label_outline_rounded, category.trim()),
      if (display.showDuration)
        _InfoLine('duration', Icons.timelapse_rounded, durationLabel(duration)),
      if (display.showDescription && description.trim().isNotEmpty)
        _InfoLine('description', Icons.notes_rounded, description.trim()),
    ];
    final name = '${completed ? '✓ ' : ''}$title';
    final titleStyle = TextStyle(
      color: completed ? Colors.white60 : Colors.white,
      fontSize: compact
          ? 11
          : list
          ? 14
          : 12,
      fontWeight: FontWeight.w600,
      height: 1.3,
      decoration: completed ? TextDecoration.lineThrough : null,
    );
    if (compact) {
      return Text(
        [
          name,
          ...lines.map((line) => line.value.replaceAll('\n', ' ')),
        ].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: titleStyle,
      );
    }
    final detailStyle = TextStyle(
      color: Colors.white70,
      fontSize: list ? 11.5 : 10,
      height: 1.4,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        double textHeight(
          String value,
          TextStyle style,
          int maxLines,
          double width,
        ) {
          final painter = TextPainter(
            text: TextSpan(text: value, style: style),
            textDirection: direction,
            textScaler: scaler,
            maxLines: maxLines,
            ellipsis: '…',
          )..layout(maxWidth: math.max(1, width));
          final height = painter.height;
          painter.dispose();
          return height;
        }

        var titleLines = 2;
        var titleHeight = textHeight(
          name,
          titleStyle,
          titleLines,
          box.maxWidth,
        );
        final firstDetailHeight = lines.isEmpty
            ? 0.0
            : math.max(
                    12.0,
                    textHeight(
                      lines.first.value,
                      detailStyle,
                      1,
                      box.maxWidth - 16,
                    ),
                  ) +
                  2;
        if (titleHeight + firstDetailHeight > box.maxHeight) {
          titleLines = 1;
          titleHeight = textHeight(name, titleStyle, titleLines, box.maxWidth);
        }
        titleHeight = math.min(titleHeight, box.maxHeight);
        var remaining = box.maxHeight - titleHeight;
        final visible = <(_InfoLine, double, int)>[];
        for (final line in lines) {
          final maxLines = list && line.key == 'time' ? 2 : 1;
          final text = line.value.replaceAll(
            RegExp(r'[\r\n]+'),
            maxLines == 1 ? ' ' : '\n',
          );
          final height = math.max(
            12.0,
            textHeight(text, detailStyle, maxLines, box.maxWidth - 16),
          );
          if (remaining + 0.01 < height + 2) break;
          visible.add((_InfoLine(line.key, line.icon, text), height, maxLines));
          remaining -= height + 2;
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: titleHeight,
              child: ClipRect(
                child: Text(
                  name,
                  maxLines: titleLines,
                  overflow: TextOverflow.ellipsis,
                  style: titleStyle,
                ),
              ),
            ),
            for (final (line, height, maxLines) in visible)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: SizedBox(
                  key: ValueKey('card_info_${line.key}'),
                  height: height,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(line.icon, size: 12, color: Colors.white60),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          line.value,
                          maxLines: maxLines,
                          overflow: TextOverflow.ellipsis,
                          style: detailStyle,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _InfoLine {
  const _InfoLine(this.key, this.icon, this.value);
  final String key, value;
  final IconData icon;
}
