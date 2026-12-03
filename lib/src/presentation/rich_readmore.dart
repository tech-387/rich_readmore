library rich_readmore;

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:rich_readmore/src/core/helpers/text_span_helper.dart';
import 'package:rich_readmore/src/data/models/settings.dart';
import 'package:rich_readmore/src/presentation/rich_readmore_controller.dart';

class RichReadMoreText extends StatefulWidget {
  /// A widget that displays text with an option to show more or show less based on the provided settings.
  ///
  /// The `RichReadMoreText` widget allows you to trim text either based on the character length or the number of lines.
  /// When the text is longer than the specified trim length or exceeds the maximum number of lines, it provides a
  /// toggle option to show more or show less of the text.
  /// If you want to pass a [String] instead of TextSpan, take a look at the `RichReadMoreText.fromString()` constructor.
  ///
  /// Example usage:
  /// ```dart
  ///  RichReadMoreText(
  ///    textSpan,
  ///    settings: LineModeSettings(
  ///      trimLines: 3,
  ///      trimCollapsedText: 'Expand',
  ///      trimExpandedText: ' Collapse ',
  ///    ),
  ///   controller: RichReadMoreController(
  ///     onPressReadMore: () {
  ///       //specific method to be called on press to show more
  ///     },
  ///     onPressReadLess: () {
  ///       // specific method to be called on press to show less
  ///     },
  ///   ),
  ///   enableInteractionWhenCollapsed: true, // Allows interaction even when the text is collapsed
  ///  ),
  /// ```

  const RichReadMoreText(
    this.data, {
    Key? key,
    required this.settings,
    this.controller,
    this.enableInteractionWhenCollapsed = false,
  }) : super(key: key);

  /// A widget that displays text with an option to show more or show less based on the provided settings.
  ///
  /// The `RichReadMoreText` widget allows you to trim text either based on the character length or the number of lines.
  /// When the text is longer than the specified trim length or exceeds the maximum number of lines, it provides a
  /// toggle option to show more or show less of the text.
  ///
  /// [text] is the text that will be displayed
  ///
  /// [textStyle] is the style for the [text]
  /// Example usage:
  /// ```dart
  ///  RichReadMoreText.fromString(
  ///    text: 'Lorem ipsum dolor sit amet, consectetur adipiscing elit.',
  ///    textStyle: TextStyle(color: Colors.purpleAccent),
  ///    settings: LengthModeSettings(
  ///      trimLength: 20,
  ///      trimCollapsedText: '...Show more',
  ///      trimExpandedText: ' Show less',
  ///      lessStyle: TextStyle(color: Colors.blue),
  ///      moreStyle: TextStyle(color: Colors.blue),
  ///    ),
  ///   enableInteractionWhenCollapsed: true, // Allows interaction even when the text is collapsed
  ///  ),
  /// ```
  RichReadMoreText.fromString({
    Key? key,
    required String text,
    this.controller,
    TextStyle? textStyle,
    required this.settings,
    this.enableInteractionWhenCollapsed = false,
  }) : data = TextSpan(text: text, style: textStyle);

  /// The settings to control the trimming behavior.
  /// Can accept two different types, [LineModeSettings] or [LengthModeSettings]
  /// * Use [LineModeSettings] for trimming with a specific line number
  /// * Use [LengthModeSettings] for trimming with a specific character length
  final ReadMoreSettings settings;

  ///  The text to be displayed
  final TextSpan data;

  /// The controller for expanding or collapsing your text programatically.
  /// You can also register [onPressReadMore] and [onPressReadLess] callbacks.
  final RichReadMoreController? controller;

  /// When set to true, this allows for user interaction with the text even when it is collapsed.
  /// This is useful for maintaining engagement with elements like links embedded in the text, which
  /// might otherwise be disabled when the text is not fully expanded. Defaults to false to maintain
  /// traditional behavior where interaction is only possible when text is expanded.
  final bool enableInteractionWhenCollapsed;

  @override
  _RichReadMoreTextState createState() => _RichReadMoreTextState();
}

class _RichReadMoreTextState extends State<RichReadMoreText> {
  /// The alignment for the text
  ///
  /// Is set to `TextAlign.start` if the [settings.textAlign] is null
  late final TextAlign textAlign;

  /// The string for say if the actions is expand or collapse
  late TextSpan actionText;

  /// The helper class that contains the methods for managing the textSpans
  late final TextSpanHelper textSpanHelper;

  late final RichReadMoreController controller;

  /// A getter for the [TextScaler] to be used for the text.
  /// If the [settings.textScaler] is null, it will use the
  /// `MediaQuery.textScalerOf(context)`.
  TextScaler get textScaler =>
      widget.settings.textScaler ?? MediaQuery.textScalerOf(context);

  @override
  void initState() {
    super.initState();
    textAlign = widget.settings.textAlign ?? TextAlign.start;
    textSpanHelper = TextSpanHelper();
    controller = widget.controller ?? RichReadMoreController();
    actionText = textSpanHelper.updateActionText(
      isExpanded: controller.isExpanded,
      onTap: controller.onTapLink,
      settings: widget.settings,
    );
  }

  void updateActionText() {
    actionText = textSpanHelper.updateActionText(
      isExpanded: controller.isExpanded,
      onTap: controller.onTapLink,
      settings: widget.settings,
    );
  }

  /// The start of [RichReadMoreText.data] that is measured instead of all of
  /// it: about two lines more than the line limit for text at its smallest
  /// font size. Null without a line limit or when the text is not longer.
  /// Its length only decides how often the full text has to be measured
  /// after all, never where the text is cut.
  TextSpan? _measuredPrefix(double maxWidth) {
    final ReadMoreSettings settings = widget.settings;
    if (settings is! LineModeSettings) return null;
    final double fontSize = textScaler.scale(_smallestFontSize(
      widget.data,
      DefaultTextStyle.of(context).style.fontSize ?? 14,
    ));
    // Glyphs average about half the font size wide; a third allows for
    // narrow ones.
    final int length =
        ((settings.trimLines + 2) * maxWidth / (fontSize / 3)).ceil();
    final int textLength =
        widget.data.toPlainText(includeSemanticsLabels: false).length;
    if (textLength <= length) return null;
    return _cut(widget.data, length).$1;
  }

  static double _smallestFontSize(InlineSpan span, double inherited) {
    final double fontSize = span.style?.fontSize ?? inherited;
    double smallest = fontSize;
    if (span is TextSpan) {
      for (final InlineSpan child in span.children ?? const <InlineSpan>[]) {
        smallest = min(smallest, _smallestFontSize(child, fontSize));
      }
    }
    return smallest;
  }

  /// [span] up to [length] characters (a placeholder counts as one), every
  /// span keeping its style, so it lays out like those characters of [span].
  /// Returns the cut span and how many characters it has.
  static (TextSpan, int) _cut(TextSpan span, int length) {
    final String? text = span.text;
    if (text != null && text.length >= length) {
      return (
        TextSpan(
          text: text.substring(0, length),
          style: span.style,
          locale: span.locale,
        ),
        length,
      );
    }
    int used = text?.length ?? 0;
    final List<InlineSpan> children = [];
    for (final InlineSpan child in span.children ?? const <InlineSpan>[]) {
      if (used >= length) break;
      if (child is TextSpan) {
        final (TextSpan cut, int count) = _cut(child, length - used);
        children.add(cut);
        used += count;
      } else {
        children.add(child);
        used += 1;
      }
    }
    return (
      TextSpan(
        text: text,
        style: span.style,
        locale: span.locale,
        children: children,
      ),
      used,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, child) {
        updateActionText();
        return Semantics(
          textDirection: widget.settings.textDirection,
          label: widget.settings.semanticsLabel,
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                assert(constraints.hasBoundedWidth);

                final double maxWidth = constraints.maxWidth;

                // Layout and measure link
                TextPainter textPainter = TextPainter(
                  text: actionText,
                  textAlign: textAlign,
                  textDirection:
                      widget.settings.textDirection ?? TextDirection.rtl,
                  textScaler: textScaler,
                  maxLines: widget.settings is LineModeSettings
                      ? (widget.settings as LineModeSettings).trimLines
                      : null,
                  locale: widget.settings.locale,
                );
                textPainter.layout(minWidth: 0, maxWidth: maxWidth);
                final actionTextSize = textPainter.size;

                // Layout and measure text. With a line limit only the lines up
                // to it matter, so a long text is measured by a prefix
                // ([_measuredPrefix]) instead of shaping all of it. Lines wrap
                // from the start, so the prefix's lines up to the limit are
                // the full text's whenever the prefix runs past the limit;
                // when it also fills the width, the measured width is the
                // full text's too. Otherwise the full text is measured.
                final TextSpan? prefix = _measuredPrefix(maxWidth);
                textPainter.text = prefix ?? widget.data;
                textPainter.layout(
                    minWidth: constraints.minWidth, maxWidth: maxWidth);
                if (prefix != null &&
                    !(textPainter.didExceedMaxLines &&
                        textPainter.maxIntrinsicWidth >= maxWidth)) {
                  textPainter.text = widget.data;
                  textPainter.layout(
                      minWidth: constraints.minWidth, maxWidth: maxWidth);
                }
                final textSize = textPainter.size;

                int endIndex;

                bool isExpandable = false;

                if (widget.settings is LengthModeSettings) {
                  int trimLength =
                      (widget.settings as LengthModeSettings).trimLength;
                  endIndex = trimLength - 1;
                  isExpandable = widget.data.toPlainText().length > trimLength;
                } else if (actionTextSize.width < maxWidth) {
                  final readMoreSize = actionTextSize.width;
                  final pos = textPainter.getPositionForOffset(Offset(
                    widget.settings.textDirection == TextDirection.rtl
                        ? readMoreSize
                        : textSize.width - readMoreSize,
                    textSize.height,
                  ));
                  endIndex = textPainter.getOffsetBefore(pos.offset) ?? 0;
                  isExpandable = textPainter.didExceedMaxLines;
                } else {
                  var pos = textPainter.getPositionForOffset(
                    textSize.bottomLeft(Offset.zero),
                  );
                  endIndex = pos.offset;
                }

                var textSpan = textSpanHelper.getTextSpanForTrimMode(
                  data: widget.data,
                  settings: widget.settings,
                  isExpanded: controller.isExpanded,
                  actionText: actionText,
                  didExceedMaxLines: textPainter.didExceedMaxLines,
                  endIndex: endIndex,
                );

                controller.isExpandable = isExpandable;
                textPainter.dispose();

                return IgnorePointer(
                  ignoring:
                      !widget.enableInteractionWhenCollapsed && !isExpandable,
                  child: Text.rich(
                    textSpan,
                    textAlign: textAlign,
                    textDirection: widget.settings.textDirection,
                    softWrap: true,
                    overflow: TextOverflow.clip,
                    textScaler: textScaler,
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
