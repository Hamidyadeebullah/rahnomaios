// lib/screens/edit_property_screen.dart
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'map_picker_screen.dart';
import '../models/property.dart';
import '../i18n/app_localizations.dart';
import '../constants/location_data.dart'; // <--- NEW IMPORT

class EditPropertyScreen extends StatefulWidget {
  final Property property;

  const EditPropertyScreen({Key? key, required this.property}) : super(key: key);

  @override
  State<EditPropertyScreen> createState() => _EditPropertyScreenState();
}

class _EditPropertyScreenState extends State<EditPropertyScreen> {
  final _form = GlobalKey<FormState>();
  // Controllers
  late final TextEditingController _title;
  late final TextEditingController _desc;
  late final TextEditingController _price;
  late final TextEditingController _phone;

  final _picker = ImagePicker();
  // New images to upload
  final List<XFile> _picked = [];
  final List<Uint8List> _previews = [];
  // Existing images (as URLs)
  late List<String> _existingImageUrls;

  // State variables
  late String _type;
  late String _rentPeriod; 
  late String _province;
  late String _city;
  bool _saving = false;
  String? _error;
  double? _lat;
  double? _lng;

  // New state for property type
  late String _propertyType;
  int? _numRooms;
  int? _numKitchens;
  int? _numToilets;
  int? _floor;

  @override
  void initState() {
    super.initState();

    // Pre-fill all fields from the property
    final p = widget.property;
    _title = TextEditingController(text: p.title);
    _desc = TextEditingController(text: p.description);
    _price = TextEditingController(text: p.price.toString());
    _phone = TextEditingController(text: p.phone ?? '');

    _type = p.type;
    // Initialize Rent Period (Default to monthly if null)
    _rentPeriod = p.rentPeriod ?? 'monthly'; 
    
    _province = p.province;
    _city = p.city;
    _lat = p.lat;
    _lng = p.lng;
    
    _existingImageUrls = List.from(p.images); // Editable list of URLs

    // Pre-fill new fields
    _propertyType = p.propertyType;
    _numRooms = p.numRooms;
    _numKitchens = p.numKitchens;
    _numToilets = p.numToilets;
    _floor = p.floor;
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _price.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    // Note: Use a local variable for context if needed, but for simple strings 
    // inside async without context, we might default to English or check mounted.
    // However, since we set state with _error, we can use context check.
    if (_saving) return;
    try {
      final currentCount = _existingImageUrls.length + _previews.length;
      final remaining = 6 - currentCount;
      if (remaining <= 0) {
        setState(() => _error = 'Max 6 images allowed.'); // Fallback or add to arb
        return;
      }

      final files = await _picker.pickMultiImage(imageQuality: 85);
      if (files.isEmpty) return;

      final selected = files.take(remaining).toList();

      final previews = <Uint8List>[];
      for (final f in selected) {
        final bytes = await f.readAsBytes();
        previews.add(bytes);
      }

      setState(() {
        _picked.addAll(selected);
        _previews.addAll(previews);
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      final loc = AppLocalizations.of(context);
      setState(() => _error = '${loc?.get('error') ?? "Error"}: $e');
    }
  }

  // LOCATION logic
  Future<void> _pickLocation() async {
    if (_saving) return;
    final initial = (_lat != null && _lng != null) ? LatLng(_lat!, _lng!) : null;
    final LatLng? pos = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MapPickerScreen(initial: initial)),
    );
    if (pos != null) {
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;

    // Access Localization
    final loc = AppLocalizations.of(context)!;
    final user = FirebaseAuth.instance.currentUser;
    
    if (user == null) {
      setState(() => _error = loc.get('not_signed_in'));
      return;
    }

    if (!_form.currentState!.validate()) return;

    try {
      setState(() {
        _saving = true;
        _error = null;
      });

      final int priceValue = int.parse(_price.text.trim());

      final docRef = FirebaseFirestore.instance
          .collection('properties')
          .doc(widget.property.id);

      // --- Image Upload Logic ---
      final newUrls = <String>[];
      // Upload only the NEWLY picked images
      for (int i = 0; i < _picked.length; i++) {
        final x = _picked[i];
        final bytes = await x.readAsBytes();
        final imageName = '${DateTime.now().millisecondsSinceEpoch}_$i.jpg';
        final ref = FirebaseStorage.instance
            .ref('propertyImages/${user.uid}/${docRef.id}/$imageName');
        final task = await ref.putData(
          bytes,
          SettableMetadata(contentType: 'image/jpeg'),
        );
        final url = await task.ref.getDownloadURL();
        newUrls.add(url);
      }

      final allImageUrls = [
        ..._existingImageUrls, 
        ...newUrls              
      ];
      // --- End Image Logic ---

      await docRef.update({
        'type': _type,
        // Save Rent Period if type is rent
        'rentPeriod': _type == 'rent' ? _rentPeriod : null,
        'title': _title.text.trim(),
        'description': _desc.text.trim(),
        'phone': _phone.text.trim(),
        'price': priceValue,
        'province': _province,
        'city': _city,
        'lat': _lat,
        'lng': _lng,
        'images': allImageUrls, 
        // --- Save new fields ---
        'propertyType': _propertyType,
        'numRooms': _propertyType == 'appartment' ? _numRooms : null,
        'numKitchens': _propertyType == 'appartment' ? _numKitchens : null,
        'numToilets': _propertyType == 'appartment' ? _numToilets : null,
        'floor': _propertyType == 'appartment' ? _floor : null,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.get('property_updated'))),
      );
      Navigator.pop(context); 
    } catch (e) {
      setState(() => _error = '${loc.get('error')}: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // Helper method to build number dropdown items
  List<DropdownMenuItem<int>> _buildNumberItems(int max) {
    return List.generate(max, (i) => i + 1)
        .map((num) => DropdownMenuItem(value: num, child: Text('$num')))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    // 1. Initialize Localization
    final loc = AppLocalizations.of(context)!;
    
    // Get list of areas for the currently selected province
    final areas = kAfghanLocations[_province] ?? [];

    final Widget? busy = _saving
        ? const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : null;

    return Scaffold(
      appBar: AppBar(title: Text(loc.get('edit_property'))), // Localized Title
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                if (_error != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(.08),
                      border: Border.all(color: Colors.red.withOpacity(.3)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                Card(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  elevation: 1,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DropdownButtonFormField<String>(
                            value: _type,
                            items: [
                              DropdownMenuItem(
                                  value: 'rent', child: Text(loc.get('for_rent'))),
                              DropdownMenuItem(
                                  value: 'pledge', child: Text(loc.get('for_pledge'))),
                              DropdownMenuItem(
                                  value: 'sale', child: Text(loc.get('for_sale'))),
                            ],
                            onChanged: (v) => setState(() => _type = v ?? 'rent'),
                            decoration: InputDecoration(
                                labelText: loc.get('transaction_type')),
                          ),
                          
                          // Rent Period Dropdown
                          if (_type == 'rent')
                            Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: DropdownButtonFormField<String>(
                                value: _rentPeriod,
                                items: [
                                  DropdownMenuItem(value: 'daily', child: Text(loc.get('daily'))),
                                  DropdownMenuItem(value: 'monthly', child: Text(loc.get('monthly'))),
                                  DropdownMenuItem(value: 'yearly', child: Text(loc.get('yearly'))),
                                ],
                                onChanged: (v) => setState(() => _rentPeriod = v ?? 'monthly'),
                                decoration: InputDecoration(labelText: loc.get('rent_period')),
                              ),
                            ),

                          const SizedBox(height: 8),

                          DropdownButtonFormField<String>(
                            value: _propertyType,
                            items: [
                              DropdownMenuItem(
                                  value: 'land', child: Text(loc.get('land'))),
                              DropdownMenuItem(
                                  value: 'house', child: Text(loc.get('house'))),
                              DropdownMenuItem(
                                  value: 'dormitory',
                                  child: Text(loc.get('dormitory'))),
                              DropdownMenuItem(
                                  value: 'Room', child: Text(loc.get('room'))),
                              DropdownMenuItem(
                                  value: 'shop', child: Text(loc.get('shop'))),
                              DropdownMenuItem(
                                  value: 'appartment',
                                  child: Text(loc.get('apartment'))),
                              DropdownMenuItem(
                                  value: 'warehouse',
                                  child: Text(loc.get('warehouse'))),
                            ],
                            onChanged: (v) {
                              setState(() {
                                _propertyType = v ?? 'house';
                                if (_propertyType != 'appartment') {
                                  _numRooms = null;
                                  _numKitchens = null;
                                  _numToilets = null;
                                  _floor = null;
                                } else {
                                  _numRooms = _numRooms ?? 1;
                                  _numKitchens = _numKitchens ?? 1;
                                  _numToilets = _numToilets ?? 1;
                                  _floor = _floor ?? 1;
                                }
                              });
                            },
                            decoration:
                                InputDecoration(labelText: loc.get('property_type')),
                          ),

                          if (_propertyType == 'appartment')
                            Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: DropdownButtonFormField<int>(
                                          value: _numRooms,
                                          items: _buildNumberItems(15),
                                          onChanged: (v) =>
                                              setState(() => _numRooms = v),
                                          decoration: InputDecoration(
                                              labelText: loc.get('rooms')),
                                          validator: (v) =>
                                              v == null ? loc.get('required') : null,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: DropdownButtonFormField<int>(
                                          value: _numKitchens,
                                          items: _buildNumberItems(5),
                                          onChanged: (v) =>
                                              setState(() => _numKitchens = v),
                                          decoration: InputDecoration(
                                              labelText: loc.get('kitchens')),
                                          validator: (v) =>
                                              v == null ? loc.get('required') : null,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: DropdownButtonFormField<int>(
                                          value: _numToilets,
                                          items: _buildNumberItems(5),
                                          onChanged: (v) =>
                                              setState(() => _numToilets = v),
                                          decoration: InputDecoration(
                                              labelText: loc.get('toilets')),
                                          validator: (v) =>
                                              v == null ? loc.get('required') : null,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: DropdownButtonFormField<int>(
                                          value: _floor,
                                          items: _buildNumberItems(20),
                                          onChanged: (v) =>
                                              setState(() => _floor = v),
                                          decoration: InputDecoration(
                                              labelText: loc.get('floor')),
                                          validator: (v) =>
                                              v == null ? loc.get('required') : null,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _title,
                            decoration:
                                InputDecoration(labelText: loc.get('title')),
                            validator: (v) => (v == null || v.trim().length < 3)
                                ? loc.get('title_too_short')
                                : null,
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _desc,
                            maxLines: 4,
                            decoration:
                                InputDecoration(labelText: loc.get('description')),
                            validator: (v) => (v == null || v.trim().length < 10)
                                ? loc.get('describe_property')
                                : null,
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _price,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              // Dynamic label logic based on Rent Period
                              // Daily -> per_day, Monthly -> per_month, Yearly -> per_year
                              labelText: _type == 'rent'
                                  ? '${loc.get('price')} (${loc.get(
                                      _rentPeriod == 'daily' 
                                          ? 'per_day' 
                                          : 'per_${_rentPeriod.replaceFirst('ly', '')}'
                                    )})'
                                  : loc.get('price'),
                              prefixText: '\$ ',
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return loc.get('required');
                              }
                              final n = int.tryParse(v.trim());
                              if (n == null || n <= 0) {
                                return loc.get('enter_valid_number');
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _phone,
                            keyboardType: TextInputType.phone,
                            decoration: InputDecoration(
                              labelText: loc.get('phone_number'),
                              prefixIcon: const Icon(Icons.phone_outlined),
                            ),
                            validator: (v) {
                              if (v == null || v.trim().length < 9) {
                                return loc.get('enter_valid_phone');
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 8),
                          
                          // --- UPDATED PROVINCE / CITY ROW ---
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: _province,
                                  items: kProvincesList.map((p) {
                                    return DropdownMenuItem(value: p, child: Text(loc.get(p)));
                                  }).toList(),
                                  onChanged: (v) {
                                    if (v == null) return;
                                    setState(() {
                                      _province = v;
                                      // Reset city to the first item of the new province to avoid mismatch
                                      _city = kAfghanLocations[v]?.first ?? '';
                                    });
                                  },
                                  decoration: InputDecoration(
                                      labelText: loc.get('province')),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  // Ensure current city exists in the new list, otherwise null
                                  value: areas.contains(_city) ? _city : null,
                                  items: areas.map((c) {
                                    return DropdownMenuItem(value: c, child: Text(loc.get(c)));
                                  }).toList(),
                                  onChanged: (v) =>
                                      setState(() => _city = v ?? ''),
                                  decoration:
                                      InputDecoration(labelText: loc.get('city')),
                                ),
                              ),
                            ],
                          ),
                          // --- END UPDATED ROW ---
                          
                          const SizedBox(height: 12),

                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.location_pin),
                            title: Text(
                              (_lat != null && _lng != null)
                                  ? 'Lat: ${_lat!.toStringAsFixed(5)}, Lng: ${_lng!.toStringAsFixed(5)}'
                                  : loc.get('location_not_provided'),
                            ),
                            trailing: OutlinedButton.icon(
                              onPressed: _pickLocation,
                              icon: const Icon(Icons.map_outlined),
                              label: Text(loc.get('pick_on_map')),
                            ),
                          ),
                          const SizedBox(height: 8),

                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              // Display existing images (from URL)
                              for (final url in _existingImageUrls)
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.network(
                                        url,
                                        width: 96,
                                        height: 96,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    Positioned(
                                      top: -8,
                                      right: -8,
                                      child: Material(
                                        color: Colors.white.withOpacity(0.7),
                                        shape: const CircleBorder(),
                                        child: InkWell(
                                          customBorder: const CircleBorder(),
                                          onTap: () {
                                            setState(() {
                                              _existingImageUrls.remove(url);
                                            });
                                          },
                                          child: const Padding(
                                            padding: EdgeInsets.all(6), 
                                            child: Icon(
                                              Icons.remove_circle,
                                              color: Colors.red,
                                              size: 20,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                              // Display new images (from memory)
                              for (final bytes in _previews)
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.memory(
                                    bytes,
                                    width: 96,
                                    height: 96,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              
                              // Add button (if not at limit)
                              if ((_existingImageUrls.length + _previews.length) < 6)
                                OutlinedButton.icon(
                                  onPressed: _saving ? null : _pickImages,
                                  icon:
                                      const Icon(Icons.add_a_photo_outlined),
                                  label: Text(loc.get('add_images')),
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _saving ? null : _save,
                              icon: const Icon(Icons.check),
                              label: busy ?? Text(loc.get('update_property')),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}