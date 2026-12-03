import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rich_readmore/rich_readmore.dart';

void main() {
  const double width = 360;
  LineModeSettings lineSettings({TextDirection? textDirection}) =>
      LineModeSettings(
        trimLines: 2,
        trimCollapsedText: 'more',
        trimExpandedText: 'less',
        textDirection: textDirection,
        moreStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
      );

  /// Where the collapsed text is cut when all of [data] is measured, as the
  /// widget did before it measured a prefix: the text shown collapsed.
  String cutByMeasuringAll(TextSpan data, LineModeSettings settings) {
    final TextSpan action = TextSpan(
      text: ' ${settings.trimCollapsedText}',
      style: settings.moreStyle,
    );
    final TextPainter painter = TextPainter(
      text: action,
      textDirection: settings.textDirection ?? TextDirection.rtl,
      maxLines: settings.trimLines,
    )..layout(maxWidth: width);
    final double actionWidth = painter.width;
    painter
      ..text = data
      ..layout(maxWidth: width);
    final TextPosition position = painter.getPositionForOffset(
      Offset(
        settings.textDirection == TextDirection.rtl
            ? actionWidth
            : painter.width - actionWidth,
        painter.height,
      ),
    );
    final int endIndex = painter.getOffsetBefore(position.offset) ?? 0;
    expect(painter.didExceedMaxLines, isTrue);
    painter.dispose();
    return data.toPlainText().substring(0, endIndex) + action.text!;
  }

  Future<String> shownCollapsed(
    WidgetTester tester,
    TextSpan data,
    LineModeSettings settings,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: width),
            child: RichReadMoreText(data, settings: settings),
          ),
        ),
      ),
    );
    final RichText text = tester.widget<RichText>(
      find.descendant(
        of: find.byType(RichReadMoreText),
        matching: find.byType(RichText),
      ),
    );
    return text.text.toPlainText();
  }

  testWidgets(
      'a long text of nested styled spans is cut where measuring all of it '
      'cuts it', (tester) async {
    final TextSpan data = TextSpan(
      style: const TextStyle(fontSize: 14),
      children: [
        const TextSpan(
          text: 'Breaking: ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        TextSpan(
          style: const TextStyle(fontSize: 12),
          children: [
            TextSpan(text: 'lorem ipsum dolor sit amet ' * 40),
            const TextSpan(
              text: '#hashtag ',
              style: TextStyle(color: Colors.amber),
            ),
            TextSpan(text: 'consectetur adipiscing elit ' * 40),
          ],
        ),
      ],
    );

    final settings = lineSettings();
    expect(
      await shownCollapsed(tester, data, settings),
      cutByMeasuringAll(data, settings),
    );
  });

  testWidgets(
      'a text whose start has only short lines is measured whole, since a '
      'longer line further on decides the measured width', (tester) async {
    final TextSpan data = TextSpan(
      style: const TextStyle(fontSize: 14),
      text: '${'ab\n' * 200}${'word ' * 200}',
    );
    // Left to right, the measured width places the cut.
    final settings = lineSettings(textDirection: TextDirection.ltr);

    expect(
      await shownCollapsed(tester, data, settings),
      cutByMeasuringAll(data, settings),
    );
  });

  testWidgets('a text shorter than the line limit is shown whole',
      (tester) async {
    const TextSpan data = TextSpan(
      style: TextStyle(fontSize: 14),
      text: 'Short caption',
    );

    expect(
      await shownCollapsed(tester, data, lineSettings()),
      'Short caption',
    );
  });
}
