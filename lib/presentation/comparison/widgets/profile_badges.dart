import 'package:flutter/material.dart';
import 'field_text.dart';

enum ProfilePart {
  gp('GP', 'General', 'gpStatus'),
  ep('EP', 'Enrollment', 'epStatus'),
  fp('FP', 'Facility', 'fpStatus');

  const ProfilePart(this.code, this.title, this.key);
  final String code, title, key;

  String get heading => switch (this) {
    ProfilePart.gp => 'General Information of Student',
    ProfilePart.ep => 'Enrolment Details of the Student',
    ProfilePart.fp => 'Facility Profile',
  };

  bool? complete(Map<String,dynamic> student) {
    final explicit = student[key];
    if (explicit != null) {
      switch (explicit.toString().trim().toUpperCase()) {
        case 'TRUE': case 'COMPLETE': case 'COMPLETED': return true;
        case 'FALSE': case 'PENDING': case 'INCOMPLETE': return false;
        default: return null;
      }
    }
    // Provisional mapping of the combined status in school-v1 exports.
    // Neither ACTIVE nor the presence of a fetched object proves completion.
    switch (student['formStatus']?.toString().trim()) {
      case '0': return false;
      case '1': return this == ProfilePart.gp;
      case '6': return true;
      default: return null;
    }
  }
}

class ProfileBadges extends StatelessWidget {
  final Map<String,dynamic> student;
  final ValueChanged<ProfilePart>? onOpen;
  const ProfileBadges({super.key, required this.student, this.onOpen});

  @override
  Widget build(BuildContext context) {
    final colors = ComparisonColors(context);
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Wrap(spacing: 4,runSpacing: 3,children: [
        for (final part in ProfilePart.values) _badge(part,colors),
      ]),
    );
  }

  Widget _badge(ProfilePart part, ComparisonColors colors) {
    final complete = part.complete(student);
    final inferred = complete != null && student[part.key] == null;
    final status = complete == null ? 'Unknown' : complete ? 'Complete' : 'Pending';
    final color = complete == null ? colors.label : complete ? colors.success : colors.error;
    final hint = inferred ? ' · estimated from formStatus ${student['formStatus']}' : '';
    return Tooltip(
      message: '${part.title} profile · $status$hint',
      triggerMode: onOpen == null ? TooltipTriggerMode.tap : TooltipTriggerMode.longPress,
      child: InkWell(
        onTap: onOpen == null ? null : () => onOpen!(part),
        borderRadius: BorderRadius.circular(5),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5,vertical: 2),
          decoration: BoxDecoration(
            color: complete == null ? colors.scheme.surfaceContainerHighest :
                complete ? colors.successFill : colors.rose,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Row(mainAxisSize:MainAxisSize.min,children:[
            Icon(complete == null ? Icons.help_outline : complete ? Icons.check : Icons.schedule,
                size: 11, color: color),
            const SizedBox(width: 2),
            Text('${part.code}${inferred ? "*" : ""}',style:TextStyle(
                color:color,fontSize:10,fontWeight:FontWeight.w800)),
          ]),
        ),
      ),
    );
  }
}
