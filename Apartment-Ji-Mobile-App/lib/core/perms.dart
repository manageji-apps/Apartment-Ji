import 'app_state.dart';
import 'db.dart';

/// Role-based access control. A person can hold several roles; the admin (Super Admin, who created the organisation) holds all of them.
/// The same matrix is enforced by the spreadsheet script (google-apps-script/Code.gs): a device never receives a record its roles
/// and assignments may not read, and the sheet refuses writes the roles may not make. Hiding screens is never the only control.
const roleLabels = <String, String>{
  'org_admin': 'Organisation Admin',
  'secretary': 'Association Admin / Secretary',
  'treasurer': 'Treasurer',
  'security': 'Security',
  'resident': 'Resident (owner or tenant)',
};

const roleHelp = <String, String>{
  'org_admin': 'Everything: flats, residents, bills, users and reports.',
  'secretary': 'All data, approvals and waivers.',
  'treasurer': 'Maintenance bills, receipts and expenses.',
  'security': 'Gate: visitors and deliveries.',
  'resident': 'Own flat bills, facility bookings, visitors and complaints.',
};

/// Record types. `null` = every approved user.
const _read = <String, Set<String>?>{
  'unit': null,
  'prem': {'org_admin', 'secretary', 'treasurer', 'security', 'resident'},
  'occ': {'org_admin', 'secretary', 'treasurer', 'security', 'resident'},
  'due': {'org_admin', 'secretary', 'treasurer', 'security', 'resident'},
  'req': {'org_admin', 'secretary', 'treasurer', 'security', 'resident'},
  'expense': {'org_admin', 'secretary', 'treasurer', 'security'},
  'doc': {'org_admin', 'secretary', 'treasurer', 'security'},
  'visitor': {'org_admin', 'secretary', 'treasurer', 'security', 'resident'},
  'facility': {'org_admin', 'secretary', 'treasurer', 'security', 'resident'},
  'parking': {'org_admin', 'secretary', 'treasurer', 'security', 'resident'},
  'meeting': {'org_admin', 'secretary', 'treasurer', 'security', 'resident'},
  'settings': null, 'audit': null,
};
const _write = <String, Set<String>?>{
  'unit': {'org_admin', 'secretary'},
  'prem': {'org_admin', 'secretary'},
  'occ': {'org_admin', 'secretary'},
  'due': {'org_admin', 'secretary', 'treasurer'},
  'req': {'org_admin', 'secretary', 'resident'},
  'expense': {'org_admin', 'secretary', 'treasurer'},
  'doc': {'org_admin', 'secretary'},
  'visitor': {'org_admin', 'secretary', 'security', 'resident'},
  'facility': {'org_admin', 'secretary', 'treasurer', 'resident'},
  'parking': {'org_admin', 'secretary'},
  'meeting': {'org_admin', 'secretary'},
  'settings': <String>{}, 'audit': null,
};

/// Types whose records belong to one branch / department (`unitId`); a person only sees the units they are assigned to.
const scopedTypes = <String>{'prem', 'occ', 'due', 'req', 'expense', 'doc', 'visitor', 'facility', 'parking', 'meeting'};
/// Types a person may always read when they created the record themselves.
const ownReadTypes = <String>{'occ', 'due', 'req', 'visitor', 'facility', 'parking'};
/// For these types only the listed roles see every record; anyone else with access to the type sees only the records they created
/// or that are about them (`mobile` equals their number).
const readAllRoles = <String, Set<String>>{
  'prem': {'org_admin', 'secretary', 'treasurer', 'security'},
  'occ': {'org_admin', 'secretary', 'treasurer', 'security'},
  'due': {'org_admin', 'secretary', 'treasurer', 'security'},
  'req': {'org_admin', 'secretary', 'treasurer', 'security'},
  'visitor': {'org_admin', 'secretary', 'treasurer', 'security'},
  'facility': {'org_admin', 'secretary', 'treasurer', 'security'},
  'parking': {'org_admin', 'secretary', 'treasurer', 'security'}
};
/// Roles that see every unit's records of a type.
const allUnitsFor = <String, Set<String>>{
  'prem': {'secretary', 'treasurer', 'security'},
  'occ': {'secretary', 'treasurer', 'security'},
  'due': {'secretary', 'treasurer', 'security'},
  'req': {'secretary', 'treasurer', 'security'},
  'expense': {'secretary', 'treasurer', 'security'},
  'doc': {'secretary', 'treasurer', 'security'},
  'visitor': {'secretary', 'treasurer', 'security'},
  'facility': {'secretary', 'treasurer', 'security'},
  'parking': {'secretary', 'treasurer', 'security'},
  'meeting': {'secretary', 'treasurer', 'security'}
};

class Perms {
  static AppState get _a => AppState.instance;

  static bool _has(Set<String>? allowed) {
    if (_a.isAdmin) return true;
    if (allowed == null) return true;
    return _a.roles.any(allowed.contains);
  }

  static bool hasRole(String r) => _a.isAdmin || _a.roles.contains(r);
  static bool hasAny(Set<String> r) => _a.isAdmin || _a.roles.any(r.contains);
  static bool get seesAllUnits => _a.isAdmin || _a.roles.contains('org_admin') || _a.roles.contains('auditor');

  static bool canRead(String type) => _has(_read[type]) || ownReadTypes.contains(type);
  static bool canWrite(String type) => _has(_write[type]);

  /// Record-level rule (mirror of visible_() in Code.gs).
  static bool canSee(Rec r) {
    final t = r.type;
    if (_a.isAdmin) return true;
    if (ownReadTypes.contains(t) && r.by == _a.mobile) return true;
    if (!_has(_read[t])) return false;
    final all = readAllRoles[t];
    if (all != null && !_a.roles.any(all.contains)) {
      if (r.by != _a.mobile && r.s('mobile') != _a.mobile) return false;
    }
    if (scopedTypes.contains(t)) return _inScope(r);
    return true;
  }

  static bool _inScope(Rec r) {
    final m = r.s('unitId');
    if (m.isEmpty || seesAllUnits) return true;
    final all = allUnitsFor[r.type];
    if (all != null && _a.roles.any(all.contains)) return true;
    return _a.scope.contains(m);
  }

  static bool get manageUsers => _a.isAdmin;
  static bool get reports => _a.isAdmin || _a.roles.any(const {'org_admin', 'secretary', 'treasurer', 'security'}.contains);

  static String rolesText(List<String> r) => r.isEmpty ? roleLabels['resident'] ?? '' : r.map((x) => roleLabels[x] ?? x).join(', ');
}
