import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/radio_station.dart';

class StationsStorage {
  static const String _kKey = 'stations_list_v1';

  /// Load stations from SharedPreferences. Returns empty list if nothing stored.
  static Future<List<RadioStation>> loadStations() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_kKey);
    if (jsonStr == null || jsonStr.isEmpty) return [];
    try {
      final data = json.decode(jsonStr);
      if (data is List) {
        return data.map((e) => RadioStation.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Save stations list to SharedPreferences (as JSON array).
  static Future<void> saveStations(List<RadioStation> stations) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = json.encode(stations.map((s) => s.toJson()).toList());
    await prefs.setString(_kKey, jsonStr);
  }

  /// Clear stored stations
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kKey);
  }
}
