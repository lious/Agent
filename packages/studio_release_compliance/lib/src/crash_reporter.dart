/// Vendor-agnostic crash / ANR / breadcrumb port with PII redaction,
/// an opt-in consent gate (default off), and an offline ring buffer.
/// The in-memory fake never opens a live vendor or issues a network
/// request.
library;

enum CrashEventKind { crash, anr, breadcrumb, fatalError }

final class CrashEvent {
  const CrashEvent({
    required this.kind,
    required this.message,
    required this.sequence,
  });

  final CrashEventKind kind;
  final String message;
  final int sequence;
}

final class PiiRedactor {
  static const redacted = '[REDACTED]';

  static final _bearer = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final _secret = RegExp(
    r'(api[-_]?key|x-api-key|secret|authorization)(["\s:=]+)([^\s,;"]+)',
    caseSensitive: false,
  );
  static final _email = RegExp(
    r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}',
  );
  static final _phoneIntl = RegExp(
    r'\+\d{1,3}[\s.-]\(?\d{3}\)?[\s.-]\d{3}[\s.-]\d{4}',
  );
  static final _phoneUs = RegExp(r'\(\d{3}\)\s*\d{3}[\s.-]\d{4}');
  static final _unixHome = RegExp(r'(/home/|/Users/)([^/\s]+)');
  static final _winHome = RegExp(
    r'(C:\\Users\\)([^\\\s]+)',
    caseSensitive: false,
  );

  static String redact(String raw) {
    var out = raw;
    out = out.replaceAll(_bearer, 'Bearer $redacted');
    out = out.replaceAllMapped(_secret, (match) {
      return '${match[1]}${match[2]}$redacted';
    });
    out = out.replaceAll(_email, redacted);
    out = out.replaceAll(_phoneIntl, redacted);
    out = out.replaceAll(_phoneUs, redacted);
    out = out.replaceAllMapped(_unixHome, (match) {
      return '${match[1]}$redacted';
    });
    out = out.replaceAllMapped(_winHome, (match) {
      return '${match[1]}$redacted';
    });
    return out;
  }
}

abstract interface class CrashReporterPort {
  bool get crashTelemetryOptIn;
  bool get liveVendorConnected;
  int get networkRequestCount;
  int get droppedWhenOptedOut;
  List<CrashEvent> get queued;
  void setOptIn(bool value);
  void recordCrash(String message);
  void recordAnr(String message);
  void recordFatal(String message);
  void addBreadcrumb(String message);
  String previewRedaction(String raw);
  void flush();
}

final class InMemoryFakeCrashReporter implements CrashReporterPort {
  InMemoryFakeCrashReporter({this.capacity = 32, this._optIn = false});

  final int capacity;
  bool _optIn;
  final List<CrashEvent> _queued = [];
  int _sequence = 0;
  int _dropped = 0;

  @override
  bool get crashTelemetryOptIn => _optIn;

  @override
  bool get liveVendorConnected => false;

  @override
  int get networkRequestCount => 0;

  @override
  int get droppedWhenOptedOut => _dropped;

  @override
  List<CrashEvent> get queued => List.unmodifiable(_queued);

  @override
  void setOptIn(bool value) {
    _optIn = value;
    if (!value) {
      _dropped += _queued.length;
      _queued.clear();
    }
  }

  @override
  void recordCrash(String message) =>
      _enqueue(CrashEventKind.crash, message);

  @override
  void recordAnr(String message) => _enqueue(CrashEventKind.anr, message);

  @override
  void recordFatal(String message) =>
      _enqueue(CrashEventKind.fatalError, message);

  @override
  void addBreadcrumb(String message) =>
      _enqueue(CrashEventKind.breadcrumb, message);

  @override
  String previewRedaction(String raw) => PiiRedactor.redact(raw);

  @override
  void flush() {
    // Intentionally a no-op: the fake never opens a vendor connection.
  }

  void _enqueue(CrashEventKind kind, String message) {
    if (!_optIn) {
      _dropped += 1;
      return;
    }
    _sequence += 1;
    _queued.add(
      CrashEvent(
        kind: kind,
        message: PiiRedactor.redact(message),
        sequence: _sequence,
      ),
    );
    while (_queued.length > capacity) {
      _queued.removeAt(0);
    }
  }
}
