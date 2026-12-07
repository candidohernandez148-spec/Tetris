import 'package:flutter_test/flutter_test.dart';
import 'package:tetris_mobile/main.dart';

void main() {
  testWidgets('shows the original level and handicap setup', (tester) async {
    await tester.pumpWidget(const TetrisApp());

    expect(find.text('TETRIS'), findsOneWidget);
    expect(find.text('Nivel inicial'), findsOneWidget);
    expect(find.text('Handicap'), findsOneWidget);
    expect(find.text('NUEVA PARTIDA'), findsOneWidget);
  });
}
