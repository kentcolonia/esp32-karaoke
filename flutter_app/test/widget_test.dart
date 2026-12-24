import 'package:flutter_test/flutter_test.dart';
import 'package:karaoke_host/main.dart';

void main() {
  testWidgets('Karaoke host screen renders start button and queue', (tester) async {
    await tester.pumpWidget(const KaraokeHostApp());

    expect(find.text('Karaoke Host'), findsOneWidget);
    expect(find.text('Start Karaoke Server'), findsOneWidget);
    expect(find.text('Queue (0/30)'), findsOneWidget);
  });
}
