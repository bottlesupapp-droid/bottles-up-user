import 'package:flutter/material.dart';

import '../../../site/rules/description_rules.dart';

/// The organizer's description of an event, shown as they meant it: paragraphs, bullets (no stray `*`) and bold words.
class EventDescription extends StatelessWidget {
  const EventDescription({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge;
    final blocks = parseDescription(text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < blocks.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : (blocks[i].bullet && blocks[i - 1].bullet ? 4 : 10)),
            child: blocks[i].bullet
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('•  ', style: style),
                      Expanded(child: _words(blocks[i], style, Key('event-description-$i'))),
                    ],
                  )
                : _words(blocks[i], style, Key('event-description-$i')),
          ),
      ],
    );
  }

  Widget _words(DescriptionBlock block, TextStyle? style, Key key) {
    return Text.rich(
      TextSpan(children: [for (final s in block.spans) TextSpan(text: s.text, style: s.bold ? const TextStyle(fontWeight: FontWeight.w700) : null)]),
      key: key,
      style: style,
    );
  }
}
