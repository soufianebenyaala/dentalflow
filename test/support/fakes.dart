import 'dart:async';

import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/session/workspace.dart';
import 'package:dentalflow/features/authentication/domain/account.dart';
import 'package:dentalflow/features/authentication/domain/auth_repository.dart';
import 'package:dentalflow/features/authentication/domain/local_code.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';

const doctor = Account(
  id: 'account-1',
  email: 'mouna@example.tn',
  fullName: 'Dr Mouna Ferchichi',
);

const tunis = Membership(
  practiceId: 'practice-1',
  practiceName: 'Cabinet El Menzah',
  region: 'Tunis',
  role: PracticeRole.dentist,
  isOwner: true,
  displayName: 'Dr Mouna Ferchichi',
);

const sousse = Membership(
  practiceId: 'practice-2',
  practiceName: 'Cabinet Sousse',
  region: 'Sousse',
  role: PracticeRole.dentist,
  isOwner: false,
  displayName: 'Dr Mouna Ferchichi',
);

class FakeAuth implements AuthRepository {
  FakeAuth({this.remembered});

  Account? remembered;
  Result<Account> signInAnswer = const Ok(doctor);
  Result<Account?> registerAnswer = const Ok(null);
  final signIns = <(String, String)>[];
  final registrations = <Registration>[];
  final _recovery = StreamController<void>.broadcast();

  void openRecoveryLink() => _recovery.add(null);

  @override
  Stream<void> get recoveryRequests => _recovery.stream;

  @override
  Future<Account?> rememberedAccount() async => remembered;

  @override
  Future<Result<Account>> signIn(String email, String password) async {
    signIns.add((email, password));
    if (signInAnswer case Ok(:final value)) remembered = value;
    return signInAnswer;
  }

  @override
  Future<Result<Account?>> register(Registration registration) async {
    registrations.add(registration);
    return registerAnswer;
  }

  @override
  Future<Result<void>> sendPasswordReset(String email) async => const Ok(null);

  int signedOutElsewhere = 0;

  @override
  Future<Result<void>> signOutElsewhere() async {
    signedOutElsewhere++;
    return const Ok(null);
  }

  @override
  Future<Result<Account>> saveNewPassword(String password) async =>
      const Ok(doctor);

  @override
  Future<void> signOut() async => remembered = null;
}

/// A server and the local copy of its memberships.
class FakePractices implements PracticeRepository {
  FakePractices({List<Membership> local = const [], List<Membership>? server})
    : _local = local,
      server = server ?? [...local];

  List<Membership> _local;
  List<Membership> server;
  List<Invitation> pending = [];
  Result<void> answer = const Ok(null);

  /// The practice is created, but the answer does not arrive.
  bool loseNextAnswer = false;
  final created = <String, PracticeDraft>{};
  final sent = <(String, String, PracticeRole)>[];
  final _changes = StreamController<List<Membership>>.broadcast();

  @override
  Stream<List<Membership>> watchMemberships() => Stream.multi((listener) {
    listener.add(_local);
    final changes = _changes.stream.listen(listener.add);
    // A future of the test zone: the one of `cancel` belongs to the root zone
    // and never completes in the fake time of widget tests.
    listener.onCancel = () async => unawaited(changes.cancel());
  });

  Set<Permission> permissions = Permission.values.toSet();

  @override
  Stream<Set<Permission>> watchPermissions(Membership membership) =>
      Stream.multi((listener) => listener.add(permissions));

  @override
  Future<Result<List<Membership>>> refreshMemberships() async {
    if (answer case Err(:final failure)) return Err(failure);
    _local = [...server];
    _changes.add(_local);
    return Ok(_local);
  }

  @override
  Future<Result<List<Invitation>>> invitations() async => Ok(pending);

  @override
  Future<Result<void>> accept(Invitation invitation, String displayName) async {
    server = [...server, tunis];
    return const Ok(null);
  }

  @override
  Future<Result<void>> create(PracticeDraft draft) async {
    if (answer case Err()) return answer;
    if (created[draft.id] == null) {
      server = [
        ...server,
        Membership(
          practiceId: draft.id,
          practiceName: draft.name,
          region: draft.region,
          role: PracticeRole.dentist,
          isOwner: true,
          displayName: draft.displayName,
        ),
      ];
    }
    created[draft.id] = draft;
    if (loseNextAnswer) {
      loseNextAnswer = false;
      return const Err(NetworkFailure());
    }
    return const Ok(null);
  }

  @override
  Future<Result<void>> invite(
    String practiceId,
    String email,
    PracticeRole role,
  ) async {
    sent.add((practiceId, email, role));
    return answer;
  }
}

class FakeCodes implements LocalCodeRepository {
  String? code;
  UnlockResult refusal = const WrongCode(attemptsLeft: 9);

  @override
  Future<bool> isSet(String accountId) async => code != null;

  @override
  Future<void> remove(String accountId) async {
    code = null;
    biometrics = false;
  }

  @override
  Future<void> save(String accountId, String code) async => this.code = code;

  bool biometrics = false;

  @override
  Future<bool> usesBiometrics(String accountId) async =>
      code != null && biometrics;

  @override
  Future<void> useBiometrics(String accountId, {required bool value}) async =>
      biometrics = value;

  @override
  Future<UnlockResult> unlock(String accountId, String code) async {
    if (code == this.code) return const Unlocked();
    if (refusal is CodeRevoked) this.code = null;
    return refusal;
  }
}

class FakeBiometrics implements Biometrics {
  bool available = false;
  bool recognized = true;
  int asked = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> recognize(String reason) async {
    asked++;
    return recognized;
  }
}

class FakeWorkspace implements Workspace {
  final events = <String>[];
  int waiting = 0;

  @override
  Future<void> open(String accountId) async => events.add('open $accountId');

  @override
  Future<void> close() async => events.add('close');

  @override
  Future<void> erase(String accountId) async => events.add('erase $accountId');

  @override
  Future<void> synchronize() async => events.add('synchronize');

  @override
  Future<int> waitingChanges() async => waiting;
}
