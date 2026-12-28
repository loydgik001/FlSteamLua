part of 'multiplayer_service.dart';

/// Only a tracked executable needs a listener snapshot. Keep the last complete
/// result for the current selection while the next periodic scan is in flight.
class _PortPreview {
  Timer? _timer;
  _EngineCall? _scan;
  bool _watching = false;
  (JsonObject, Forwarding)? _selection;
  int? count;
  String? issue;
  bool get valid =>
      issue == null &&
      (count != null || _selection?.$2.portSelection == PortSelection.deferred);

  void watch(MultiplayerService service) {
    _watching = true;
    refresh(service);
  }

  void stop() {
    _watching = false;
    _clear();
  }

  void _clear() {
    _timer?.cancel();
    _timer = null;
    _scan?.cancel();
    _scan = null;
    _selection = null;
    count = null;
    issue = null;
  }

  void refresh(MultiplayerService service) {
    if (!_watching) return;
    if (!service.host ||
        !service.sharingPorts ||
        service.phase != RoomPhase.idle) {
      _clear();
      return;
    }
    final rules = service.forwarding;
    final selection = (service.plan, rules);
    if (_selection == selection) return;
    _clear();
    _selection = selection;
    final plan = PortPlan.fromJson(service.plan);
    if (plan.manual.length > rules.maxPorts) {
      issue = 'portsLimit';
    } else if (plan.manual.any(
      (port) => !rules.protocols.contains(port.protocol),
    )) {
      issue = 'ports';
    } else if (plan.tracked.isNotEmpty) {
      unawaited(_resolve(service));
    } else {
      count = plan.manual.length;
      if (count == 0 && rules.portSelection != PortSelection.deferred) {
        issue = 'portsRequired';
      }
    }
  }

  Future<void> _resolve(MultiplayerService service) async {
    final call = _scan = _EngineCall(service.engine, service._args('preview'));
    final previous = (count, issue);
    try {
      final result = await call.query({
        'role': 'host',
        'config': {
          for (final field in service.visibleFields)
            if (field.kind == FieldKind.choice ||
                field.kind == FieldKind.toggle)
              field.key: service.config[field.key],
        },
        'plan': service._enginePlan(service.plan),
      }) as JsonObject;
      if (call != _scan) return;
      count = result['count'] as int;
      issue = null;
    } catch (error) {
      if (call != _scan) return;
      issue = service._reason(error);
      count = issue == 'portsRequired' ? 0 : null;
    }
    _scan = null;
    _timer = Timer(
      Duration(seconds: service.core!.trackSeconds),
      () => _resolve(service),
    );
    if (previous != (count, issue)) service._publish();
  }
}
