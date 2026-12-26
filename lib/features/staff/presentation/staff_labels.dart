import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/features/practice/presentation/practice_labels.dart';
import 'package:dentalflow/features/staff/domain/staff.dart';
import 'package:intl/intl.dart' show DateFormat;

extension StaffLabels on AppLocalizations {
  String memberRole(Member member) => member.isOwner
      ? staffOwner(roleName(member.role))
      : roleName(member.role);

  String teamActivity(TeamActivity activity) {
    final action = activity.action.name;
    return switch (activity.subject) {
      TeamSubject.appointment => didAppointment(action),
      TeamSubject.patient => didPatient(action),
      TeamSubject.document => didDocument(action),
      TeamSubject.consultation => didConsultation(action),
      TeamSubject.tooth => didTooth(action),
      TeamSubject.plan => didPlan(action),
      TeamSubject.prescription => didPrescription(action),
      TeamSubject.invoice => didInvoice(action),
      TeamSubject.payment => didPayment(action),
      TeamSubject.product => didProduct(action),
      TeamSubject.stock => didStock(action),
      TeamSubject.service => didService(action),
      TeamSubject.member => didMember(action),
      TeamSubject.permission => didPermission(action),
      TeamSubject.practice => didPractice(action),
    };
  }

  String staffDay(DateTime at, DateTime today) =>
      Dates.isSameDay(at, today) ? this.today : Dates.dayMonth(at, localeName);

  String staffMoment(DateTime at, DateTime today) =>
      staffAt(staffDay(at, today), DateFormat('HH:mm').format(at));
}

extension TeamSubjectLook on TeamSubject {
  DfIcons get icon => switch (this) {
    TeamSubject.appointment => DfIcons.calendar,
    TeamSubject.patient => DfIcons.patients,
    TeamSubject.document => DfIcons.image,
    TeamSubject.consultation => DfIcons.stethoscope,
    TeamSubject.tooth => DfIcons.tooth,
    TeamSubject.plan || TeamSubject.service => DfIcons.star,
    TeamSubject.prescription => DfIcons.prescription,
    TeamSubject.invoice => DfIcons.document,
    TeamSubject.payment => DfIcons.card,
    TeamSubject.product || TeamSubject.stock => DfIcons.box,
    TeamSubject.member => DfIcons.person,
    TeamSubject.permission => DfIcons.lock,
    TeamSubject.practice => DfIcons.settings,
  };
}
