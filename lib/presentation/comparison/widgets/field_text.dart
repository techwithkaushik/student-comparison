import 'package:flutter/material.dart';

/// Draw the same glyphs twice. Only the foreground participates in selection.
class FieldText extends StatelessWidget {
  final String field, value;
  final TextStyle style;
  final int? maxLines;
  final TextOverflow? overflow;
  const FieldText(this.field,this.value,{super.key,required this.style,this.maxLines,this.overflow});

  @override
  Widget build(BuildContext context) {
    final hue = field.toLowerCase().codeUnits.fold<int>(17,(n,c)=>(n*31+c)%359);
    final stroke = Paint()
      ..color = HSLColor.fromAHSL(.80,hue.toDouble(),.78,.56).toColor()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = .95;
    return Stack(children:[
      Positioned.fill(child: IgnorePointer(child: ExcludeSemantics(
        child: SelectionContainer.disabled(child: Text(value,maxLines:maxLines,overflow:overflow,
          style:style.copyWith(foreground:stroke))),
      ))),
      Text(value,maxLines:maxLines,overflow:overflow,
        style:style.copyWith(color:style.color == Theme.of(context).colorScheme.error ? style.color : Colors.black)),
    ]);
  }
}
