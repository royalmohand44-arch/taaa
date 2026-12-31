import 'package:hive_flutter/hive_flutter.dart';

class CacheService {
  static const String adhkarBoxName = 'adhkar_box';
  static const String timetableBoxName = 'timetable_box';

  late Box adhkarBox;
  late Box timetableBox;

  Future<void> init() async {
    await Hive.initFlutter();
    await Hive.deleteBoxFromDisk('quran_box');
    await Hive.deleteBoxFromDisk('bookmarks_box');
    adhkarBox = await Hive.openBox(adhkarBoxName);
    timetableBox = await Hive.openBox(timetableBoxName);
  }
}
