import 'package:clock/clock.dart';

const _bnDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

/// [v] with Bangla digits.
String bn(Object v) => v.toString().replaceAllMapped(
  RegExp('[0-9]'),
  (m) => _bnDigits[int.parse(m[0]!)],
);

/// [s] with Bangla digits turned back into 0-9.
String bnToEn(String s) {
  var out = s;
  for (var i = 0; i < 10; i++) {
    out = out.replaceAll(_bnDigits[i], '$i');
  }
  return out;
}

/// `yyyy-MM-dd`, how every day is kept.
String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String todayStr() => ymd(clock.now());

/// `আজ` / `গতকাল` / `৫ দিন আগে`
String ago(String date, String today) =>
    switch (DateTime.parse('${today}T00:00:00Z')
        .difference(DateTime.parse('${date}T00:00:00Z'))
        .inDays) {
      <= 0 => 'আজ',
      1 => 'গতকাল',
      final d => '${bn(d)} দিন আগে',
    };
