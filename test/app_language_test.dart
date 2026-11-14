import 'package:clipboard_history/app_language.dart';
import 'package:flutter/material.dart' as material;
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    AppLanguage.code = 'am';
  });

  test('translates app labels and dynamic counts to Amharic', () {
    AppLanguage.code = 'am';

    expect(AppLanguage.translate('Settings'), 'ቅንብሮች');
    expect(AppLanguage.translate('3 items'), '3 ንጥሎች');
    expect(AppLanguage.translate('2 items pinned'), '2 ንጥሎች ተለጥፈዋል');
    expect(AppLanguage.translate('የግል ማከማቻ'), 'የግል ማከማቻ');
  });

  test('translates Amharic vault labels and dynamic counts to English', () {
    AppLanguage.code = 'en';

    expect(AppLanguage.translate('ቅንብሮች'), 'Settings');
    expect(AppLanguage.translate('ቪዲዮ ምረጥ'), 'Select videos');
    expect(AppLanguage.translate('3 ንጥሎች'), '3 items');
    expect(AppLanguage.translate('4 ተመርጠዋል'), '4 selected');
    expect(AppLanguage.translate('የግል ማከማቻ'), 'Private storage');
    expect(AppLanguage.translate('ዋናዎቹን ፋይሎች ይሰርዙ?'), 'Delete original files?');
    expect(
      AppLanguage.translate('2 ፋይል በግል ማከማቻ ተቀምጧል።'),
      '2 files saved to Private Storage.',
    );
    expect(AppLanguage.translate('English'), 'English');
  });

  testWidgets('localized text preserves user-provided content', (tester) async {
    AppLanguage.code = 'am';
    await tester.pumpWidget(
      const material.MaterialApp(
        home: material.Column(
          children: [Text('Settings'), Text('Delete', translate: false)],
        ),
      ),
    );

    expect(find.text('ቅንብሮች'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });
}
