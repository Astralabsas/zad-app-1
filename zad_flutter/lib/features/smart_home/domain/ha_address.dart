/// Which Home Assistant addresses the app will talk to.
///
/// https is accepted anywhere. Plain http carries the long-lived token in the
/// clear, so it is accepted only for a host that cannot be reached from the
/// internet: 10/8, 172.16/12, 192.168/16 or a `.local` name.
library;

final RegExp _ipv4 = RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$');

/// Whether [host] is a private LAN address or a `.local` name.
bool isPrivateLanHost(String host) {
  final h = host.toLowerCase();
  if (h.endsWith('.local') && h.length > '.local'.length) return true;
  final m = _ipv4.firstMatch(h);
  if (m == null) return false;
  final o = <int>[for (var i = 1; i <= 4; i++) int.parse(m.group(i)!)];
  if (o.any((n) => n > 255)) return false;
  return o[0] == 10 ||
      (o[0] == 172 && o[1] >= 16 && o[1] <= 31) ||
      (o[0] == 192 && o[1] == 168);
}

/// The base address to call, or null when [input] is not acceptable.
///
/// A bare `192.168.1.5:8123` is read as http (it is a LAN host or it is
/// refused); any other bare host as https.
Uri? parseHaAddress(String input) {
  var s = input.trim();
  if (s.isEmpty) return null;
  if (!s.contains('://')) {
    final host = s.split(RegExp('[:/]')).first;
    s = '${isPrivateLanHost(host) ? 'http' : 'https'}://$s';
  }
  final u = Uri.tryParse(s);
  if (u == null || !u.hasAuthority || u.host.isEmpty) return null;
  if (u.userInfo.isNotEmpty || u.hasQuery || u.hasFragment) return null;
  if (u.path.isNotEmpty && u.path != '/') return null;
  final https = u.scheme == 'https';
  if (!https && !(u.scheme == 'http' && isPrivateLanHost(u.host))) return null;
  return Uri(scheme: u.scheme, host: u.host, port: u.hasPort ? u.port : null);
}
