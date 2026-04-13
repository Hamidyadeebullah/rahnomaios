// lib/screens/home_filter_bar.dart
part of 'home_screen.dart';

class _FiltersBar extends StatelessWidget {
  final TextEditingController searchCtrl;
  final String? province;
  final String? area;
  final RangeValues price;
  final ValueChanged<String?> onProvinceChanged;
  final ValueChanged<String?> onAreaChanged;
  final ValueChanged<RangeValues> onPriceChanged;
  final ValueChanged<String> onSearchChanged;

  const _FiltersBar({
    Key? key,
    required this.searchCtrl,
    required this.province,
    required this.area,
    required this.price,
    required this.onProvinceChanged,
    required this.onAreaChanged,
    required this.onPriceChanged,
    required this.onSearchChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    // Use the new data from location_data.dart
    final List<String> provinces = kProvincesList;
    final List<String> areas = province == null
        ? <String>[]
        : (kAfghanLocations[province!] ?? <String>[]);

    // Keep slider max at least 200k
    final double dynamicMax = price.end > 200000 ? price.end : 200000;

    final primaryColor = Theme.of(context).primaryColor;
    final inactiveColor = Colors.grey.shade300;

    return Column(
      children: [
        // --- ROW 1: Search Field ---
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            controller: searchCtrl,
            onChanged: onSearchChanged,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: loc.get('search_hint'),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
            ),
          ),
        ),

        // --- ROW 2: Province & Area Dropdowns ---
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              // Province (Flexible width)
              Expanded(
                child: _buildModernDropdown(
                  value: provinces.contains(province) ? province : null,
                  hint: loc.get('province'),
                  items: provinces,
                  onChanged: onProvinceChanged,
                  loc: loc,
                ),
              ),
              const SizedBox(width: 8),
              // Area (Flexible width)
              Expanded(
                child: _buildModernDropdown(
                  value: areas.contains(area) ? area : null,
                  hint: loc.get('area'),
                  items: areas,
                  onChanged: onAreaChanged,
                  loc: loc,
                ),
              ),
            ],
          ),
        ),

        // --- ROW 3: Price Slider ---
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                loc.get('price_range'),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 4),
              SliderTheme(
                data: SliderThemeData(
                  trackHeight: 4.0,
                  activeTrackColor: primaryColor,
                  inactiveTrackColor: inactiveColor,
                  rangeThumbShape: const RoundRangeSliderThumbShape(
                    enabledThumbRadius: 10.0,
                    elevation: 4.0,
                    pressedElevation: 8.0,
                  ),
                  overlayColor: primaryColor.withOpacity(0.12),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 24.0,
                  ),
                  showValueIndicator: ShowValueIndicator.always,
                  valueIndicatorShape: const PaddleSliderValueIndicatorShape(),
                  valueIndicatorColor: primaryColor,
                  valueIndicatorTextStyle: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                child: RangeSlider(
                  values: price,
                  min: 0,
                  max: dynamicMax,
                  labels: RangeLabels(
                    _formatPrice(price.start),
                    _formatPrice(price.end),
                  ),
                  onChanged: onPriceChanged,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  // Helper widget to clean up the Dropdowns
  Widget _buildModernDropdown({
    required String? value,
    required String hint,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    required AppLocalizations loc,
  }) {
    return Container(
      height: 48, // Fixed height makes UI cleaner
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300), // Added border to match TextField
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: value,
          isExpanded: true,
          hint: Text(
            hint, 
            style: const TextStyle(fontSize: 14, color: Colors.grey),
            maxLines: 1, 
            overflow: TextOverflow.ellipsis,
          ),
          icon: const Icon(Icons.arrow_drop_down, color: Colors.grey),
          // isDense removed to allow better vertical centering with fixed height
          items: [
            DropdownMenuItem<String?>(
              value: null,
              child: Text(
                loc.get('all'),
                style: const TextStyle(fontSize: 14),
              ),
            ),
            ...items.map(
              (item) => DropdownMenuItem<String?>(
                value: item,
                // --- FIX: Display translated name, but use English 'item' as value ---
                child: Text(
                  loc.get(item),
                  style: const TextStyle(fontSize: 14),
                  maxLines: 1, // Truncate long names to prevent overflow
                  overflow: TextOverflow.ellipsis,
                ), 
              ),
            ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }

  String _formatPrice(double value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(0)}k';
    }
    return value.round().toString();
  }
}