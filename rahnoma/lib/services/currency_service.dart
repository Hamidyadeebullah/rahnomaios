import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;

class CurrencyService extends ValueNotifier<String> {
  // Singleton instance
  static final CurrencyService _instance = CurrencyService._internal();
  factory CurrencyService() => _instance;

  CurrencyService._internal() : super('USD');

  double _rate = 71.0; // Default fallback if offline
  bool isLoading = true;

  // Free API endpoint (No key required for this specific standard endpoint)
  final String _apiUrl = 'https://api.exchangerate-api.com/v4/latest/USD';

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    
    // 1. Load saved currency preference (USD or AFN)
    value = prefs.getString('currency_code') ?? 'USD';
    
    // 2. Load cached rate (so we have something to show immediately)
    _rate = prefs.getDouble('usd_afn_rate') ?? 71.0;

    // 3. Fetch fresh rate from the internet
    _fetchOnlineRate(prefs);
  }

  Future<void> _fetchOnlineRate(SharedPreferences prefs) async {
    try {
      final response = await http.get(Uri.parse(_apiUrl));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final double? newRate = (data['rates']['AFN'] as num?)?.toDouble();

        if (newRate != null) {
          _rate = newRate;
          // Save to storage for next time
          await prefs.setDouble('usd_afn_rate', _rate);
          // Notify listeners to update UI
          notifyListeners();
          debugPrint('Updated Exchange Rate: 1 USD = $_rate AFN');
        }
      }
    } catch (e) {
      debugPrint('Failed to fetch exchange rate: $e');
      // We safely keep using the cached _rate
    } finally {
      isLoading = false;
    }
  }

  Future<void> setCurrency(String code) async {
    value = code;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('currency_code', code);
    notifyListeners();
  }

  /// Returns the formatted price string (e.g., "$ 100" or "7150 ؋")
  String format(num usdPrice) {
    if (value == 'USD') {
      return '\$${usdPrice.toStringAsFixed(0)}';
    } else {
      // Calculate using the fetched rate
      final afn = (usdPrice * _rate).round(); 
      return '$afn AFN';
    }
  }
  
  /// Returns the current exchange rate for display
  double get currentRate => _rate;
}