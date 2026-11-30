import 'dart:io';

import 'routed_interface.dart';

/// One network interface, reduced to what picking an address needs.
typedef LanInterface = ({String name, List<String> addresses});

/// The address a phone on the same Wi-Fi should be told to connect to, or null
/// when this device has none.
///
/// A TV or a laptop usually has several: Wi-Fi, Ethernet, a VPN tunnel, a
/// container bridge, a mobile-data interface. Only a private-range address on
/// a real LAN interface is any use to a phone in the room, and the order
/// matters because showing the VPN's address produces a QR code that scans
/// perfectly and never connects.
///
/// [routedAddresses] are the addresses of the interface the operating system
/// would actually send traffic out of. A name cannot say that an adapter is
/// unplugged, and Windows keeps an unplugged adapter's last lease on the list
/// (§17.5), so the live one goes first among the interfaces that already look
/// like Wi-Fi or Ethernet.
///
/// It is a tie-breaker and nothing more, on purpose. A full-tunnel VPN is the
/// routed interface too, and one whose adapter is called "Tailscale" or
/// "WireGuard" is not on the virtual lists below; letting the route promote it
/// would show its address, which is the QR that scans and never connects. So a
/// routed interface that is not named like a LAN one changes nothing.
String? pickLanAddress(
  Iterable<LanInterface> interfaces, {
  Set<String> routedAddresses = const {},
}) {
  ({int rank, String address})? best;
  for (final iface in interfaces) {
    final name = iface.name.toLowerCase();
    if (_virtualPrefixes.any(name.startsWith) ||
        _virtualWords.any(name.contains)) {
      continue;
    }
    for (final address in iface.addresses) {
      if (!_isPrivate(address)) continue;
      // Wired and wireless first, the routed one of those ahead of its
      // siblings; anything else private still beats nothing.
      final looksLikeLan =
          _preferredPrefixes.any(name.startsWith) ||
          _preferredWords.any(name.contains);
      final rank = !looksLikeLan
          ? 1
          : routedAddresses.contains(address)
          ? -1
          : 0;
      if (best == null || rank < best.rank) {
        best = (rank: rank, address: address);
      }
    }
  }
  return best?.address;
}

/// Names that mean a tunnel, a bridge or a cellular modem. Short ones are
/// prefixes only, and the loopback `lo` is left to `includeLoopback: false`:
/// matching it as a prefix or a substring would also throw away Windows'
/// "Local Area Connection".
const _virtualPrefixes = [
  'tun',
  'tap',
  'ppp',
  'veth',
  'virbr',
  'br-',
  'rmnet',
  'ccmni',
  'pdp',
  'p2p',
  'awdl',
  'llw',
  'utun',
];

const _virtualWords = ['vpn', 'docker', 'vmnet', 'vethernet', 'virtual'];

const _preferredPrefixes = ['wlan', 'eth', 'en'];

const _preferredWords = ['wi-fi', 'wifi', 'ethernet', 'wireless'];

bool _isPrivate(String address) {
  final parts = address.split('.');
  if (parts.length != 4) return false;
  final o = [for (final p in parts) int.tryParse(p) ?? -1];
  if (o.any((n) => n < 0 || n > 255)) return false;
  return o[0] == 10 ||
      (o[0] == 192 && o[1] == 168) ||
      (o[0] == 172 && o[1] >= 16 && o[1] <= 31);
}

/// [pickLanAddress] over this device's real interfaces.
///
/// [routedInterfaceIndex] is a seam for tests; by default it asks the operating
/// system (Windows only, null elsewhere, where a name-based pick is what ran
/// before and stale entries are not a known problem).
Future<String?> findLanAddress({
  int? Function() routedInterfaceIndex = windowsRoutedInterfaceIndex,
}) async {
  final found = await NetworkInterface.list(
    type: InternetAddressType.IPv4,
    includeLoopback: false,
  );
  final routed = routedInterfaceIndex();
  return pickLanAddress(
    [
      for (final i in found)
        (name: i.name, addresses: [for (final a in i.addresses) a.address]),
    ],
    routedAddresses: {
      if (routed != null)
        for (final i in found)
          if (i.index == routed) for (final a in i.addresses) a.address,
    },
  );
}
