// lib/screens/create_property_screen.dart
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter/services.dart';

import 'map_picker_screen.dart';
import '../i18n/app_localizations.dart';
import '../constants/location_data.dart'; 

// --- CONFIGURATION ---
const int kMinPrice = 1;
const int kMaxPrice = 200000000; 

// --- POST LIMITS ---
// Both set to 40 for now as requested
const int kLimitUnverified = 40;  
const int kLimitVerified = 40;   

// --- IMAGE LIMIT ---
const int kMaxImages = 20; // Increased from 6 to 20

class CreatePropertyScreen extends StatefulWidget {
  const CreatePropertyScreen({Key? key}) : super(key: key);

  @override
  State<CreatePropertyScreen> createState() => _CreatePropertyScreenState();
}

class _CreatePropertyScreenState extends State<CreatePropertyScreen> {
  final _form = GlobalKey<FormState>();

  final TextEditingController _title = TextEditingController();
  final TextEditingController _desc = TextEditingController();
  final TextEditingController _price = TextEditingController();
  final TextEditingController _phone = TextEditingController();

  final ImagePicker _picker = ImagePicker();
  final List<XFile> _picked = [];
  final List<Uint8List> _previews = [];

  String _type = 'rent';
  String _province = 'Kabul'; 
  late String _city; 

  String _rentPeriod = 'monthly';
  String _propertyType = 'house';

  int? _numRooms = 1;
  int? _numKitchens = 1;
  int? _numToilets = 1;
  int? _floor = 1;

  double? _lat;
  double? _lng;

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Default city
    _city = kAfghanLocations[_province]?.first ?? '';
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
    final loc = AppLocalizations.of(context)!;
    if (_saving) return;
    try {
      final files = await _picker.pickMultiImage(
        imageQuality: 80, 
        maxWidth: 1080,   
        maxHeight: 1080,  
      );
      if (files.isEmpty) return;

      // --- CHECK IMAGE LIMIT ---
      final remaining = kMaxImages - _picked.length;
      if (remaining <= 0) {
        setState(() {
          // You might want to add a specific translation key for this later
          _error = "${loc.get('add_images')} (Max $kMaxImages)"; 
        });
        return;
      }

      // Take only as many as allowed
      final selected = files.take(remaining).toList();
      
      final List<Uint8List> newPreviews = [];
      for (final f in selected) {
        final bytes = await f.readAsBytes();
        newPreviews.add(bytes);
      }

      setState(() {
        _picked.addAll(selected);
        _previews.addAll(newPreviews);
        _error = null;
      });
    } catch (e) {
      setState(() {
        _error = '${loc.get('error')}: $e';
      });
    }
  }

  Future<void> _pickLocation() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();

    final initial = (_lat != null && _lng != null)
        ? LatLng(_lat!, _lng!)
        : null;
    final LatLng? pos = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MapPickerScreen(initial: initial),
      ),
    );
    if (pos != null) {
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
      });
    }
  }

  List<DropdownMenuItem<int>> _buildNumberItems(int max) {
    return List.generate(max, (i) => i + 1)
        .map((num) => DropdownMenuItem<int>(value: num, child: Text(num.toString())))
        .toList();
  }

  List<String> _generateKeywords(String title) {
    List<String> keywords = [];
    String temp = "";
    for (int i = 0; i < title.length; i++) {
      temp = temp + title[i].toLowerCase();
      keywords.add(temp);
    }
    return keywords;
  }

  Future<void> _save() async {
    final loc = AppLocalizations.of(context)!;

    if (_saving) return;
    FocusScope.of(context).unfocus();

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

      // 1. CHECK USER VERIFICATION 
      bool isVerified = false;
      try {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get(const GetOptions(source: Source.serverAndCache));
        
        if (userDoc.exists) {
          isVerified = (userDoc.data()?['isVerified'] as bool?) ?? false;
        }
      } catch (e) {
        // ignore
      }

      // 2. CHECK EXISTING POST COUNT (LIMIT 40)
      final AggregateQuerySnapshot countSnapshot = await FirebaseFirestore.instance
          .collection('properties')
          .where('ownerId', isEqualTo: user.uid)
          .count()
          .get();

      final int currentPosts = countSnapshot.count ?? 0;
      // Both limits are now 40, but logic stays dynamic for future changes
      final int limit = isVerified ? kLimitVerified : kLimitUnverified;

      if (currentPosts >= limit) {
        throw 'You have reached the limit of $limit posts.';
      }

      // ---------------------------------------------------------

      final raw = int.parse(_price.text.trim());
      final int priceValue = raw.clamp(kMinPrice, kMaxPrice);

      final col = FirebaseFirestore.instance.collection('properties');
      final doc = col.doc();

      // 3. PARALLEL IMAGE UPLOAD
      final uploadTasks = _picked.asMap().entries.map((entry) async {
        final index = entry.key;
        final xfile = entry.value;
        final bytes = await xfile.readAsBytes();
        
        final ref = FirebaseStorage.instance
            .ref('propertyImages/${user.uid}/${doc.id}/img$index.jpg');
            
        final task = await ref.putData(
          bytes,
          SettableMetadata(contentType: 'image/jpeg'),
        );
        return await task.ref.getDownloadURL();
      });

      final List<String> urls = await Future.wait(uploadTasks);

      // 4. SAVE DOCUMENT
      await doc.set({
        'id': doc.id,
        'ownerId': user.uid,
        'type': _type,
        'rentPeriod': _type == 'rent' ? _rentPeriod : null,
        'title': _title.text.trim(),
        'description': _desc.text.trim(),
        'phone': _phone.text.trim(),
        'price': priceValue,
        'province': _province,
        'city': _city,
        'lat': _lat,
        'lng': _lng,
        'images': urls,
        'createdAt': FieldValue.serverTimestamp(),
        'propertyType': _propertyType,
        'numRooms': _propertyType == 'apartment' ? _numRooms : null,
        'numKitchens': _propertyType == 'apartment' ? _numKitchens : null,
        'numToilets': _propertyType == 'apartment' ? _numToilets : null,
        'floor': _propertyType == 'apartment' ? _floor : null,
        'isOwnerVerified': isVerified,
        'searchKeywords': _generateKeywords(_title.text.trim()),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.get('property_posted'))),
      );
      Navigator.pop(context);
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception:', '').trim(); 
      });
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final areas = kAfghanLocations[_province] ?? [];

    final Widget? busy = _saving
        ? const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.get('post_property')),
      ),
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
                      color: Colors.red.withOpacity(0.08),
                      border: Border.all(
                        color: Colors.red.withOpacity(0.3),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 1,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // --- TRANSACTION TYPE ---
                          DropdownButtonFormField<String>(
                            value: _type,
                            items: [
                              DropdownMenuItem(value: 'rent', child: Text(loc.get('for_rent'))),
                              DropdownMenuItem(value: 'pledge', child: Text(loc.get('for_pledge'))),
                              DropdownMenuItem(value: 'sale', child: Text(loc.get('for_sale'))),
                            ],
                            onChanged: (v) {
                              setState(() {
                                _type = v ?? 'rent';
                              });
                            },
                            decoration: InputDecoration(
                              labelText: loc.get('transaction_type'),
                            ),
                          ),
                          
                          // --- RENT PERIOD ---
                          if (_type == 'rent') ...[
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              value: _rentPeriod,
                              items: [
                                DropdownMenuItem(value: 'daily', child: Text(loc.get('daily'))),
                                DropdownMenuItem(value: 'monthly', child: Text(loc.get('monthly'))),
                                DropdownMenuItem(value: 'yearly', child: Text(loc.get('yearly'))),
                              ],
                              onChanged: (v) => setState(() => _rentPeriod = v ?? 'monthly'),
                              decoration: InputDecoration(labelText: loc.get('rent_period')),
                            ),
                          ],
                          const SizedBox(height: 8),

                          // --- PROPERTY TYPE ---
                          DropdownButtonFormField<String>(
                            value: _propertyType,
                            items: [
                              DropdownMenuItem(value: 'land', child: Text(loc.get('land'))),
                              DropdownMenuItem(value: 'house', child: Text(loc.get('house'))),
                              DropdownMenuItem(value: 'dormitory', child: Text(loc.get('dormitory'))),
                              DropdownMenuItem(value: 'apartment', child: Text(loc.get('apartment'))),
                              DropdownMenuItem(value: 'room', child: Text(loc.get('room'))),
                              DropdownMenuItem(value: 'shop', child: Text(loc.get('shop'))),
                              DropdownMenuItem(value: 'warehouse', child: Text(loc.get('warehouse'))),
                            ],
                            onChanged: (v) {
                              setState(() {
                                _propertyType = v ?? 'house';
                                if (_propertyType != 'apartment') {
                                  _numRooms = null;
                                  _numKitchens = null;
                                  _numToilets = null;
                                  _floor = null;
                                } else {
                                  _numRooms ??= 1;
                                  _numKitchens ??= 1;
                                  _numToilets ??= 1;
                                  _floor ??= 1;
                                }
                              });
                            },
                            decoration: InputDecoration(labelText: loc.get('property_type')),
                          ),

                          // --- APARTMENT DETAILS ---
                          if (_propertyType == 'apartment') ...[
                            const SizedBox(height: 8),
                            Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: DropdownButtonFormField<int>(
                                        value: _numRooms,
                                        items: _buildNumberItems(15),
                                        onChanged: (v) => setState(() => _numRooms = v),
                                        decoration: InputDecoration(labelText: loc.get('rooms')),
                                        validator: (v) => v == null ? loc.get('required') : null,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: DropdownButtonFormField<int>(
                                        value: _numKitchens,
                                        items: _buildNumberItems(5),
                                        onChanged: (v) => setState(() => _numKitchens = v),
                                        decoration: InputDecoration(labelText: loc.get('kitchens')),
                                        validator: (v) => v == null ? loc.get('required') : null,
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
                                        onChanged: (v) => setState(() => _numToilets = v),
                                        decoration: InputDecoration(labelText: loc.get('toilets')),
                                        validator: (v) => v == null ? loc.get('required') : null,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: DropdownButtonFormField<int>(
                                        value: _floor,
                                        items: _buildNumberItems(20),
                                        onChanged: (v) => setState(() => _floor = v),
                                        decoration: InputDecoration(labelText: loc.get('floor')),
                                        validator: (v) => v == null ? loc.get('required') : null,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 8),

                          // --- TEXT FIELDS ---
                          TextFormField(
                            controller: _title,
                            decoration: InputDecoration(labelText: loc.get('title')),
                            validator: (v) => (v == null || v.trim().length < 3) ? loc.get('title_too_short') : null,
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _desc,
                            maxLines: 4,
                            decoration: InputDecoration(labelText: loc.get('description')),
                            validator: (v) => (v == null || v.trim().length < 10) ? loc.get('describe_property') : null,
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _price,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(9), 
                            ],
                            decoration: InputDecoration(
                              labelText: _type == 'rent'
                                  ? '${loc.get('price')} (${loc.get('per_${_rentPeriod.replaceFirst('ly', '')}')})'
                                  : loc.get('price'),
                              prefixText: '\$ ',
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return loc.get('required');
                              final n = int.tryParse(v.trim());
                              if (n == null || n < kMinPrice) return loc.get('enter_valid_number');
                              if (n > kMaxPrice) return '${loc.get('enter_valid_number')} (max $kMaxPrice)';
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
                            validator: (v) => (v == null || v.trim().length < 9) ? loc.get('enter_valid_phone') : null,
                          ),
                          const SizedBox(height: 8),
                          
                          // --- LOCATION ROW ---
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: _province,
                                  isExpanded: true,
                                  items: kProvincesList.map((p) {
                                    return DropdownMenuItem(value: p, child: Text(loc.get(p)));
                                  }).toList(),
                                  onChanged: (v) {
                                    if (v == null) return;
                                    setState(() {
                                      _province = v;
                                      _city = kAfghanLocations[v]?.first ?? '';
                                    });
                                  },
                                  decoration: InputDecoration(labelText: loc.get('province')),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: areas.contains(_city) ? _city : null,
                                  isExpanded: true,
                                  items: areas.map((c) {
                                    return DropdownMenuItem(value: c, child: Text(loc.get(c)));
                                  }).toList(),
                                  onChanged: (v) => setState(() => _city = v ?? ''),
                                  decoration: InputDecoration(labelText: loc.get('city')),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // --- MAP PICKER ---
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

                          // --- IMAGES ---
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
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
                              OutlinedButton.icon(
                                onPressed: _saving ? null : _pickImages,
                                icon: const Icon(Icons.add_a_photo_outlined),
                                label: Text('${loc.get('add_images')} (Max $kMaxImages)'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // --- SUBMIT ---
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _saving ? null : _save,
                              icon: const Icon(Icons.check),
                              label: busy ?? Text(loc.get('post_btn')),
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