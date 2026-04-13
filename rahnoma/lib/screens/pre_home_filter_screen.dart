// lib/screens/pre_home_filter_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'home_screen.dart'; // to navigate to HomeScreen
import '../i18n/app_localizations.dart';
import '../constants/location_data.dart'; // <--- IMPORT

/// Passed to HomeScreen.
class PropertyFilter {
  final String? province;
  final String? area; // city/district/neighborhood
  final String type;  // 'rent' | 'pledge' | 'sale'
  final double minPrice;
  final double maxPrice;

  const PropertyFilter({
    this.province,
    this.area,
    required this.type,
    required this.minPrice,
    required this.maxPrice,
  });
}

class PreHomeFilterScreen extends StatefulWidget {
  const PreHomeFilterScreen({Key? key}) : super(key: key);

  @override
  State<PreHomeFilterScreen> createState() => _PreHomeFilterScreenState();
}

class _PreHomeFilterScreenState extends State<PreHomeFilterScreen> {
  final _provinceCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _minCtrl = TextEditingController();
  final _maxCtrl = TextEditingController();

  String? _selectedProvince;
  String? _selectedArea;

  String _type = 'rent';

  @override
  void dispose() {
    _provinceCtrl.dispose();
    _areaCtrl.dispose();
    _minCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  void _openResults() {
    final loc = AppLocalizations.of(context)!;
    final nf = NumberFormat.decimalPattern();

    // Clean up input (remove commas from formatted numbers if present)
    final minText = _minCtrl.text.trim().replaceAll(nf.symbols.GROUP_SEP, '');
    final maxText = _maxCtrl.text.trim().replaceAll(nf.symbols.GROUP_SEP, '');

    final min = double.tryParse(minText) ?? 0;
    final max = double.tryParse(maxText) ?? 200000;

    if (min > max) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.get('min_greater_max_error'))),
      );
      return;
    }

    final filter = PropertyFilter(
      province: _provinceCtrl.text.trim().isEmpty ? null : _provinceCtrl.text.trim(),
      area: _areaCtrl.text.trim().isEmpty ? null : _areaCtrl.text.trim(),
      type: _type,
      minPrice: min,
      maxPrice: max,
    );

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => HomeScreen(filter: filter)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final nf = NumberFormat.decimalPattern();

    // 1. Get the list of provinces from your new file
    final provinceList = kProvincesList;

    // 2. Get the areas for the currently selected province (safely)
    final List<String> areaList = _selectedProvince == null
        ? <String>[]
        : (kAfghanLocations[_selectedProvince!] ?? []);

    return Scaffold(
      appBar: AppBar(title: Text(loc.get('find_properties'))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            Text(loc.get('transaction_type')),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(loc.get('rent')),
                  selected: _type == 'rent',
                  onSelected: (_) => setState(() => _type = 'rent'),
                ),
                ChoiceChip(
                  label: Text(loc.get('pledge')),
                  selected: _type == 'pledge',
                  onSelected: (_) => setState(() => _type = 'pledge'),
                ),
                ChoiceChip(
                  label: Text(loc.get('sale')),
                  selected: _type == 'sale',
                  onSelected: (_) => setState(() => _type = 'sale'),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // --- PROVINCE DROPDOWN ---
            DropdownButtonFormField<String>(
              value: _selectedProvince,
              // Map English value to Localized Text
              items: provinceList
                  .map((p) => DropdownMenuItem<String>(
                        value: p, 
                        child: Text(loc.get(p)), // <-- Localized
                      ))
                  .toList(),
              decoration: InputDecoration(
                labelText: loc.get('province'),
                border: const OutlineInputBorder(),
              ),
              onChanged: (val) {
                setState(() {
                  _selectedProvince = val;
                  _provinceCtrl.text = val ?? '';
                  // Reset area when province changes
                  _selectedArea = null;
                  _areaCtrl.clear();
                });
              },
            ),
            const SizedBox(height: 12),

            // --- AREA DROPDOWN ---
            DropdownButtonFormField<String>(
              // Check if selected area actually exists in the new list for this province
              value: (_selectedArea != null && areaList.contains(_selectedArea))
                  ? _selectedArea
                  : null,
              // Map English value to Localized Text
              items: areaList
                  .map((a) => DropdownMenuItem<String>(
                        value: a, 
                        child: Text(loc.get(a)), // <-- Localized
                      ))
                  .toList(),
              decoration: InputDecoration(
                labelText: '${loc.get('area')} / ${loc.get('city')}',
                border: const OutlineInputBorder(),
              ),
              onChanged: (val) {
                setState(() {
                  _selectedArea = val;
                  _areaCtrl.text = val ?? '';
                });
              },
            ),
            const SizedBox(height: 16),

            Text(loc.get('price_range')),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _minCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(9),
                    ],
                    decoration: InputDecoration(
                      labelText: loc.get('min_price'),
                      hintText: 'e.g. ${nf.format(0)}',
                      border: const OutlineInputBorder(),
                      prefixText: '\$ ',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _maxCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(9),
                    ],
                    decoration: InputDecoration(
                      labelText: loc.get('max_price'),
                      hintText: 'e.g. ${nf.format(200000)}',
                      border: const OutlineInputBorder(),
                      prefixText: '\$ ',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _openResults,
              child: Text(loc.get('show_results')),
            ),
          ),
        ),
      ),
    );
  }
}