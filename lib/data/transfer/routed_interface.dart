import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// The index of the network interface the operating system would use to reach
/// the outside world, or null when that cannot be told (not Windows, no route,
/// or the lookup itself failed).
///
/// This exists because Windows keeps listing an adapter's last DHCP lease after
/// the cable comes out: `ipconfig` hides it, but `NetworkInterface.list` still
/// returns it, with nothing to say the link is down. Someone who unplugs a dock
/// and moves to Wi-Fi then has two "private LAN" addresses to choose from, one
/// of them dead, and Dart cannot tell which (§17.5). The routing table can, so
/// the receiving screen asks it.
///
/// `GetBestInterface` is a lookup in the local routing table. It sends nothing,
/// so showing the receive screen still contacts no one. The destination is only
/// a stand-in for "somewhere off this network"; 8.8.8.8 reads the same byte for
/// byte in either byte order, which is why it needs no conversion.
int? windowsRoutedInterfaceIndex() {
  if (!Platform.isWindows) return null;
  final out = calloc<Uint32>();
  try {
    final getBestInterface = DynamicLibrary.open('iphlpapi.dll')
        .lookupFunction<
          Uint32 Function(Uint32, Pointer<Uint32>),
          int Function(int, Pointer<Uint32>)
        >('GetBestInterface');
    // NO_ERROR is 0; anything else (ERROR_NETWORK_UNREACHABLE when there is no
    // route at all) means there is no answer worth trusting.
    return getBestInterface(0x08080808, out) == 0 ? out.value : null;
  } catch (_) {
    // A missing library or symbol must never take the transfer screen down; the
    // ranking by interface name is what it did before this existed.
    return null;
  } finally {
    calloc.free(out);
  }
}
