import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timely/providers/roster_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('CSV with header row and BOM imports only the students', () {
    final r = RosterProvider();
    final res = r.importText('\uFEFFRoll No,Name,Batch\n1,Asha Verma,B1\n2,Rahul Sharma\n');
    expect(res.added, 2);
    expect(res.skipped, 0);
    expect(r.byRoll('1')?.name, 'Asha Verma');
    expect(r.byRoll('Roll No'), isNull);
  });

  test('re-importing the same file updates instead of duplicating', () {
    final r = RosterProvider();
    r.importText('1,Asha\n2,Rahul');
    final res = r.importText('1,Asha Verma\n2,Rahul');
    expect(res.added, 0);
    expect(res.updated, 2);
    expect(r.students.length, 2);
  });
}
