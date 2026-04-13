// lib/screens/map_picker_screen.dart
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class MapPickerScreen extends StatefulWidget {
  const MapPickerScreen({
    Key? key,
    this.initial, // optional initial position
    this.title = 'Pick location',
  }) : super(key: key);

  final LatLng? initial;
  final String title;

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  // Kabul as a safe default
  static const _kabul = LatLng(34.5553, 69.2075);

  late LatLng _pos;
  GoogleMapController? _map;

  @override
  void initState() {
    super.initState();
    _pos = widget.initial ?? _kabul;
  }

  @override
  Widget build(BuildContext context) {
    final markers = {
      Marker(
        markerId: const MarkerId('picked'),
        position: _pos,
        draggable: true,
        onDragEnd: (p) => setState(() => _pos = p),
      ),
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Use this location',
            icon: const Icon(Icons.check),
            onPressed: () => Navigator.pop(context, _pos),
          ),
        ],
      ),
      body: GoogleMap(
        initialCameraPosition: CameraPosition(target: _pos, zoom: 13),
        onMapCreated: (c) => _map = c,
        markers: markers,
        myLocationEnabled: false, // no permission needed for simple picker
        myLocationButtonEnabled: false,
        onTap: (p) => setState(() => _pos = p),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.pop(context, _pos),
              icon: const Icon(Icons.check),
              label: const Text('Use this location'),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Center on pin',
        child: const Icon(Icons.center_focus_strong),
        onPressed: () => _map?.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(target: _pos, zoom: 15),
          ),
        ),
      ),
    );
  }
}
