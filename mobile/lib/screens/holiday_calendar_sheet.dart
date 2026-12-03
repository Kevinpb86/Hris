import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hris_mobile/models/hris_models.dart';
import 'package:hris_mobile/screens/employee_badge_utils.dart';
import 'package:hris_mobile/theme/app_theme.dart';

const Map<int, String> _kIndoFullMonths = <int, String>{
  1: 'Januari',
  2: 'Februari',
  3: 'Maret',
  4: 'April',
  5: 'Mei',
  6: 'Juni',
  7: 'Juli',
  8: 'Agustus',
  9: 'September',
  10: 'Oktober',
  11: 'November',
  12: 'Desember',
};

const List<String> _kWeekdayLabels = <String>[
  'Sen',
  'Sel',
  'Rab',
  'Kam',
  'Jum',
  'Sab',
  'Min',
];

String _dateKey(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Compact link pill displayed on holiday cards to open the monthly calendar.
class OpenCalendarLinkButton extends StatelessWidget {
  const OpenCalendarLinkButton({
    super.key,
    required this.onTap,
    this.label = 'Buka Kalender',
  });

  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 150),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Material(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.calendar_month_rounded,
                    size: 14,
                    color: AppColors.primaryDark,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.open_in_new_rounded,
                    size: 12,
                    color: AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens an interactive monthly calendar modal highlighting National Holidays
/// and Joint Leave dates from HRIS, allowing users to browse months and
/// inspect or copy Google Calendar links for each holiday.
Future<void> showHolidayCalendarSheet(
  BuildContext context,
  List<HolidayItem> holidays, {
  DateTime? initialDate,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 300),
      reverseDuration: Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    ),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _HolidayCalendarSheet(
      holidays: holidays,
      initialDate: initialDate,
    ),
  );
}

class _HolidayCalendarSheet extends StatefulWidget {
  const _HolidayCalendarSheet({
    required this.holidays,
    this.initialDate,
  });

  final List<HolidayItem> holidays;
  final DateTime? initialDate;

  @override
  State<_HolidayCalendarSheet> createState() => _HolidayCalendarSheetState();
}

class _HolidayCalendarSheetState extends State<_HolidayCalendarSheet> {
  late final Map<String, List<HolidayItem>> _byDay;
  late final List<({DateTime date, HolidayItem item})> _parsedHolidays;
  late DateTime _visibleMonth;
  DateTime? _selectedDate;
  String? _copiedMessage;

  @override
  void initState() {
    super.initState();
    _byDay = <String, List<HolidayItem>>{};
    _parsedHolidays = [];
    for (final item in widget.holidays) {
      final dt = parseEmployeeDate(item.holidayDate);
      if (dt == null) continue;
      final normalized = DateTime(dt.year, dt.month, dt.day);
      _parsedHolidays.add((date: normalized, item: item));
      _byDay.putIfAbsent(_dateKey(normalized), () => <HolidayItem>[]).add(item);
    }
    _parsedHolidays.sort((a, b) => a.date.compareTo(b.date));

    final initial = widget.initialDate ?? _pickInitialFocusDate();
    _visibleMonth = DateTime(initial.year, initial.month, 1);
    _selectedDate = DateTime(initial.year, initial.month, initial.day);
  }

  DateTime _pickInitialFocusDate() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (final entry in _parsedHolidays) {
      if (!entry.date.isBefore(today)) {
        return entry.date;
      }
    }
    if (_parsedHolidays.isNotEmpty) {
      return _parsedHolidays.first.date;
    }
    return today;
  }

  void _changeMonth(int delta) {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + delta, 1);
      _copiedMessage = null;
    });
  }

  void _jumpToHoliday(DateTime dt) {
    setState(() {
      _visibleMonth = DateTime(dt.year, dt.month, 1);
      _selectedDate = dt;
      _copiedMessage = null;
    });
  }

  String _googleCalendarUrl(DateTime date, HolidayItem item) {
    final start =
        '${date.year.toString().padLeft(4, '0')}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}';
    final nextDay = date.add(const Duration(days: 1));
    final end =
        '${nextDay.year.toString().padLeft(4, '0')}${nextDay.month.toString().padLeft(2, '0')}${nextDay.day.toString().padLeft(2, '0')}';
    return Uri.https('calendar.google.com', '/calendar/render', <String, String>{
      'action': 'TEMPLATE',
      'text': item.name,
      'dates': '$start/$end',
      'details': item.isNational
          ? 'Hari Libur Nasional (HRIS)'
          : 'Cuti Bersama (HRIS)',
    }).toString();
  }

  Future<void> _copyGoogleCalendarLink(DateTime date, HolidayItem item) async {
    final url = _googleCalendarUrl(date, item);
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    setState(() {
      _copiedMessage = 'Link Google Calendar untuk "${item.name}" disalin.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final monthLabel =
        '${_kIndoFullMonths[_visibleMonth.month] ?? ''} ${_visibleMonth.year}';
    final daysInMonth =
        DateUtils.getDaysInMonth(_visibleMonth.year, _visibleMonth.month);
    final firstWeekdayOffset = _visibleMonth.weekday - 1;
    final totalCells = ((firstWeekdayOffset + daysInMonth + 6) ~/ 7) * 7;

    final monthHolidays = _parsedHolidays
        .where(
          (e) =>
              e.date.year == _visibleMonth.year &&
              e.date.month == _visibleMonth.month,
        )
        .toList();

    final selectedKey = _selectedDate != null ? _dateKey(_selectedDate!) : null;
    final selectedHolidays = selectedKey != null
        ? (_byDay[selectedKey] ?? const <HolidayItem>[])
        : const <HolidayItem>[];

    final now = DateTime.now();
    final todayKey = _dateKey(now);

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.roseSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.calendar_month_rounded,
                      color: AppColors.rose,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kalender Libur Nasional',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          'Ketuk tanggal untuk detail & link Google Calendar',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup Kalender',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: AppColors.inkMuted),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Month Navigator
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Bulan Sebelumnya',
                      onPressed: () => _changeMonth(-1),
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Text(
                        monthLabel,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Bulan Berikutnya',
                      onPressed: () => _changeMonth(1),
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ),

              if (_parsedHolidays.isNotEmpty) ...[
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: _parsedHolidays.map((entry) {
                      final active =
                          entry.date.year == _visibleMonth.year &&
                          entry.date.month == _visibleMonth.month &&
                          _selectedDate != null &&
                          _dateKey(_selectedDate!) == _dateKey(entry.date);
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          onPressed: () => _jumpToHoliday(entry.date),
                          backgroundColor: active
                              ? AppColors.roseSoft
                              : Colors.white,
                          side: BorderSide(
                            color: active
                                ? const Color(0xFFFDA4AF)
                                : AppColors.border,
                          ),
                          label: Text(
                            formatIndoDate(entry.item.holidayDate),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: active ? AppColors.rose : AppColors.inkMuted,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // Weekday labels
              Row(
                children: _kWeekdayLabels
                    .map(
                      (day) => Expanded(
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              day,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: (day == 'Sab' || day == 'Min')
                                    ? AppColors.rose
                                    : AppColors.inkMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 6),

              // Monthly Calendar Grid
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: totalCells,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                ),
                itemBuilder: (context, index) {
                  final dayNum = index - firstWeekdayOffset + 1;
                  if (dayNum < 1 || dayNum > daysInMonth) {
                    return const SizedBox.shrink();
                  }
                  final cellDate = DateTime(
                    _visibleMonth.year,
                    _visibleMonth.month,
                    dayNum,
                  );
                  final key = _dateKey(cellDate);
                  final items = _byDay[key] ?? const <HolidayItem>[];
                  final hasHoliday = items.isNotEmpty;
                  final hasNational = items.any((h) => h.isNational);
                  final isSelected = selectedKey == key;
                  final isToday = todayKey == key;
                  final isWeekend =
                      cellDate.weekday == DateTime.saturday ||
                      cellDate.weekday == DateTime.sunday;

                  Color bg = Colors.transparent;
                  Color fg = isWeekend ? AppColors.rose : AppColors.ink;
                  Border? border;

                  if (hasHoliday) {
                    bg = hasNational ? AppColors.roseSoft : AppColors.primarySoft;
                    fg = hasNational ? AppColors.rose : AppColors.primaryDark;
                  } else if (isToday) {
                    bg = AppColors.surfaceMuted;
                  }

                  if (isSelected) {
                    border = Border.all(color: AppColors.primary, width: 2);
                  } else if (hasHoliday) {
                    border = Border.all(
                      color: hasNational
                          ? const Color(0xFFFECDD3)
                          : const Color(0xFFC7D2FE),
                    );
                  }

                  return Material(
                    color: bg,
                    borderRadius: BorderRadius.circular(11),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(11),
                      onTap: () => setState(() {
                        _selectedDate = cellDate;
                        _copiedMessage = null;
                      }),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(11),
                          border: border,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '$dayNum',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: hasHoliday || isSelected || isToday
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: fg,
                                ),
                              ),
                            ),
                            if (hasHoliday)
                              Container(
                                width: 5,
                                height: 5,
                                margin: const EdgeInsets.only(top: 2),
                                decoration: BoxDecoration(
                                  color: hasNational
                                      ? AppColors.rose
                                      : AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),

              if (_copiedMessage != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.emeraldSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _copiedMessage!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.emerald,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 12),

              if (selectedHolidays.isNotEmpty && _selectedDate != null)
                ...selectedHolidays.map(
                  (h) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: h.isNational
                          ? const Color(0xFFFFF1F2)
                          : AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: h.isNational
                            ? const Color(0xFFFECDD3)
                            : const Color(0xFFC7D2FE),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                h.name,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            StatusPill(
                              label: h.isNational ? 'Nasional' : 'Cuti Bersama',
                              bgColor: Colors.white,
                              fgColor: h.isNational
                                  ? AppColors.rose
                                  : AppColors.primaryDark,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          formatIndoDate(h.holidayDate),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.inkMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                _copyGoogleCalendarLink(_selectedDate!, h),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(
                              Icons.event_available_rounded,
                              size: 14,
                            ),
                            label: const Text(
                              'Salin Link Google Calendar',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else if (monthHolidays.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Daftar Libur di $monthLabel',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      for (final entry in monthHolidays)
                        InkWell(
                          onTap: () => _jumpToHoliday(entry.date),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Text(
                                  formatIndoDate(entry.item.holidayDate),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.rose,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    entry.item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                )
              else
                const Text(
                  'Tidak ada hari libur terdaftar pada bulan ini.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                ),

              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFF1F5F9),
                  foregroundColor: const Color(0xFF334155),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: const Text(
                  'Tutup Kalender',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
