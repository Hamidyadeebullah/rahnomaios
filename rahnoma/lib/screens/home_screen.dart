// lib/screens/home_screen.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../constants/location_data.dart'; 
import '../models/property.dart';
import '../services/property_service.dart';
import 'pre_home_filter_screen.dart';
import '../widgets/app_drawer.dart';
import '../widgets/property_card.dart'; 
import '../widgets/empty_state.dart';
import '../i18n/app_localizations.dart'; 

part 'home_filter_bar.dart';
part 'nav_button.dart';

class HomeScreen extends StatefulWidget {
  final PropertyFilter? filter;
  const HomeScreen({Key? key, this.filter}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final _svc = PropertyService();
  final _searchCtrl = TextEditingController();

  String? _province; 
  String? _area;     
  RangeValues _price = const RangeValues(0, 100000);
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);

    final f = widget.filter;
    if (f != null) {
      _province = f.province;
      _area = f.area;
      _price = RangeValues(f.minPrice, f.maxPrice);

      final idx = {'rent': 0, 'pledge': 1, 'sale': 2}[f.type.toLowerCase()] ?? 0;
      _tab.index = idx;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _tab.dispose();
    super.dispose();
  }

  String get _currentType {
    switch (_tab.index) {
      case 0:
        return 'rent';
      case 1:
        return 'pledge';
      default:
        return 'sale';
    }
  }

  // ===========================================================================
  // THE "SOFT WALL" GUEST CHECKER
  // Use this to wrap any action that requires a real account!
  // ===========================================================================
  void _requireAuth(BuildContext context, VoidCallback onAuthenticated) {
    final user = FirebaseAuth.instance.currentUser;
    final loc = AppLocalizations.of(context)!;

    // Check if they are a ghost user
    if (user != null && user.isAnonymous) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(loc.get('account_required') ?? 'Account Required'),
          content: Text(
            loc.get('guest_restriction_msg') ?? 
            'Please create a free account to post a property, save favorites, or contact sellers.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                loc.get('cancel') ?? 'Cancel',
                style: const TextStyle(color: Colors.grey),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx); // 1. Close the dialog
                
                await FirebaseAuth.instance.signOut(); // 2. Clear the guest account
                
                if (!context.mounted) return;
                // 3. EXPLICITLY send them back to the Login Screen and clear the history!
                Navigator.pushNamedAndRemoveUntil(context, '/auth', (route) => false);
              },
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(loc.get('sign_up') ?? 'Sign Up'),
            ),
          ],
        ),
      );
    } else {
      // They are a real user, let them do the action!
      onAuthenticated();
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(
        title: Text(loc.get('app_title')), 
        bottom: TabBar(
          controller: _tab,
          isScrollable: true,
          tabs: [
            Tab(text: loc.get('rent')),  
            Tab(text: loc.get('pledge')), 
            Tab(text: loc.get('sale')),  
          ],
          onTap: (_) {
            setState(() {}); 
          },
        ),
      ),
      body: Column(
        children: [
          _FiltersBar(
            searchCtrl: _searchCtrl,
            province: _province,
            area: _area,
            price: _price,
            onProvinceChanged: (v) => setState(() {
              _province = v;
              _area = null; 
            }),
            onAreaChanged: (v) => setState(() => _area = v),
            onPriceChanged: (v) => setState(() => _price = v),
            onSearchChanged: (_) => setState(() {}),
          ),
          Expanded(
            child: StreamBuilder<List<Property>>(
              stream: _svc.streamRecent(limit: 200),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(child: Text('${loc.get('error')}: ${snap.error}'));
                }

                var items = (snap.data ?? const <Property>[])
                    .where((p) => p.type == _currentType)
                    .toList();

                if (_province != null && _province!.isNotEmpty) {
                  items = items
                      .where((p) =>
                          p.province.toLowerCase() == _province!.toLowerCase())
                      .toList();
                }

                if (_area != null && _area!.isNotEmpty) {
                  items = items
                      .where(
                          (p) => p.city.toLowerCase() == _area!.toLowerCase())
                      .toList();
                }

                items = items
                    .where((p) =>
                        p.price >= _price.start.round() &&
                        p.price <= _price.end.round())
                    .toList();

                final q = _searchCtrl.text.trim().toLowerCase();
                if (q.isNotEmpty) {
                  items = items
                      .where((p) =>
                          p.title.toLowerCase().contains(q) ||
                          p.city.toLowerCase().contains(q) ||
                          p.description.toLowerCase().contains(q))
                      .toList();
                }

                if (items.isEmpty) {
                  return Center(child: Text(loc.get('no_results') ?? 'No results found.'));
                }

                items.sort((a, b) => b.createdAt.compareTo(a.createdAt));

                final isWide = MediaQuery.of(context).size.width > 840;
                if (isWide) {
                  final cross = MediaQuery.of(context).size.width ~/ 360;
                  return Padding(
                    padding: const EdgeInsets.all(12),
                    child: GridView.builder(
                      itemCount: items.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cross.clamp(2, 6),
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 1.2,
                      ),
                      itemBuilder: (_, i) => PropertyCard(
                        property: items[i],
                        isOwnerView: false, 
                      ),
                    ),
                  );
                } else {
                  return ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => PropertyCard(
                      property: items[i],
                      isOwnerView: false, 
                    ),
                  );
                }
              },
            ),
          ),
        ],
      ),
      
      // --- UPDATED FLOATING ACTION BUTTON ---
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          // Wrap the navigation inside the checker!
          _requireAuth(context, () {
            Navigator.pushNamed(context, '/create');
          });
        },
        icon: const Icon(Icons.add),
        label: Text(loc.get('post_btn')), 
      ),
    );
  }
}