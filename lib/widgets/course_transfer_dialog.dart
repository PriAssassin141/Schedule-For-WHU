import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:class_manager/models/periods.dart';
import 'package:class_manager/services/schedule_resolver.dart';
import 'package:class_manager/state/app_state.dart';
import 'package:class_manager/utils/weeks.dart';
import 'package:class_manager/widgets/glass.dart';
import 'package:class_manager/widgets/glass_dialog.dart';

Future<void> showCourseTransferDialog(
  BuildContext context,
  CourseOccurrence occurrence,
) => showDialog<void>(
  context: context,
  builder: (_) => _TransferDialog(occurrence: occurrence),
);

class _TransferDialog extends StatefulWidget {
  final CourseOccurrence occurrence;
  const _TransferDialog({required this.occurrence});
  @override
  State<_TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends State<_TransferDialog> {
  late DateTime _date = widget.occurrence.date;
  late int _start = widget.occurrence.startPeriod;
  late int _end = widget.occurrence.endPeriod;
  bool _saving = false;
  String? _error;
  Future<void> _submit({bool restore = false}) async {
    if (_saving) return;
    if (_end < _start && !restore) {
      setState(() => _error = '结束节次不能早于开始节次');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final state = context.read<AppState>();
      if (restore) {
        await state.restoreCourseTransfer(widget.occurrence.transfer!);
      } else {
        await state.saveCourseTransfer(widget.occurrence, _date, _start, _end);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '保存失败，请重试';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => GlassDialog(
    title: const Text('调课 · 仅本次'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.occurrence.course.name,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '原授课日期：${widget.occurrence.transfer?.originalDate ?? fmtDate(widget.occurrence.date)}\n只调整这一次课程，不修改其他周次。',
          style: const TextStyle(color: Colors.white70, height: 1.6),
        ),
        const SizedBox(height: 12),
        LiquidGlass(
          key: const ValueKey('transfer_date'),
          onTap: _saving
              ? null
              : () async {
                  final picked = await showGlassDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100, 12, 31),
                  );
                  if (picked != null && mounted) setState(() => _date = picked);
                },
          child: Row(
            children: [
              const Icon(Icons.calendar_today, color: Colors.white70, size: 18),
              const SizedBox(width: 12),
              Text(
                fmtDate(_date),
                style: const TextStyle(color: Colors.white, fontSize: 17),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: GlassSelect<int>(
                key: const ValueKey('transfer_start'),
                value: _start,
                title: '开始节次',
                options: {
                  for (final p in kPeriods) p.index: '第${p.index}节 ${p.start}',
                },
                onChanged: _saving
                    ? null
                    : (v) => setState(() {
                        _start = v;
                        if (_end < v) _end = v;
                      }),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GlassSelect<int>(
                key: const ValueKey('transfer_end'),
                value: _end,
                title: '结束节次',
                options: {
                  for (final p in kPeriods) p.index: '第${p.index}节 ${p.end}',
                },
                onChanged: _saving ? null : (v) => setState(() => _end = v),
              ),
            ),
          ],
        ),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: Colors.orangeAccent)),
        if (widget.occurrence.transfer != null)
          TextButton(
            onPressed: _saving ? null : () => _submit(restore: true),
            child: const Text('恢复原安排'),
          ),
      ],
    ),
    actions: [
      GlassDialogButton(
        label: '取消',
        onPressed: () {
          if (!_saving) Navigator.of(context).pop();
        },
      ),
      GlassDialogButton(
        key: const ValueKey('transfer_save'),
        label: _saving ? '保存中…' : '保存调课',
        primary: true,
        onPressed: _submit,
      ),
    ],
  );
}
