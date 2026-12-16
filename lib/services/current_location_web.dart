import 'dart:convert';
// ignore: deprecated_member_use
import 'dart:html' as html;

Future<String?> currentAddress() async {
  try {
    final pos = await html.window.navigator.geolocation.getCurrentPosition();
    final lat = pos.coords?.latitude;
    final lng = pos.coords?.longitude;
    if (lat == null || lng == null) return null;
    try {
      final text = await html.HttpRequest.getString(
          'https://nominatim.openstreetmap.org/reverse?format=json&lat=$lat&lon=$lng');
      final data = jsonDecode(text) as Map<String, dynamic>;
      final display = data['display_name']?.toString();
      if (display != null && display.isNotEmpty) return display;
    } catch (_) {}
    return 'Lat ${lat.toStringAsFixed(5)}, Lng ${lng.toStringAsFixed(5)}';
  } catch (_) {
    return null;
  }
}
