import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/user_service.dart';
import 'admin_user_posts_screen.dart'; // Import the new screen

class AdminUsersScreen extends StatefulWidget {
  static const routeName = '/admin-users';

  const AdminUsersScreen({Key? key}) : super(key: key);

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final UserService _userService = UserService();
  
  // State variables for search and list management
  List<UserModel> _allUsers = [];
  List<UserModel> _filteredUsers = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadUsers();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // 1. FETCH USERS
  Future<void> _loadUsers() async {
    setState(() => _isLoading = true);
    final users = await _userService.getUsers();
    setState(() {
      _allUsers = users;
      _filteredUsers = users;
      _isLoading = false;
    });
  }

  // 2. SEARCH LOGIC
  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredUsers = _allUsers.where((user) {
        final name = user.displayName.toLowerCase();
        final email = user.email.toLowerCase();
        final phone = user.phoneNumber.toLowerCase();
        return name.contains(query) || email.contains(query) || phone.contains(query);
      }).toList();
    });
  }

  // 3. TOGGLE VERIFICATION
  Future<void> _toggleVerification(UserModel user, bool newValue) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Syncing verification status...'), duration: Duration(seconds: 1)),
      );

      UserModel updatedUser = user.copyWith(isVerified: newValue);
      await _userService.updateUserProfile(updatedUser);
      
      // Update local state without full reload for speed
      final index = _allUsers.indexWhere((u) => u.uid == user.uid);
      if (index != -1) {
        setState(() {
          _allUsers[index] = updatedUser;
          _onSearchChanged(); // Re-filter
        });
      }
    } catch (e) {
      _showError('Error updating verification: $e');
    }
  }

  // 4. DELETE ALL POSTS FOR USER
  Future<void> _deleteAllPostsForUser(String userId, String userName) async {
    final confirm = await _showConfirmationDialog(
      title: 'Delete Posts?',
      content: 'Are you sure you want to delete ALL properties posted by $userName? This cannot be undone.',
      confirmText: 'Delete All',
      isDestructive: true,
    );

    if (confirm != true) return;

    try {
      // Query all properties by this owner
      // Note: We use 'ownerId' as established in previous fixes
      final qs = await FirebaseFirestore.instance
          .collection('properties')
          .where('ownerId', isEqualTo: userId)
          .get();

      if (qs.docs.isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User has no posts.')));
        return;
      }

      // Batch delete
      WriteBatch batch = FirebaseFirestore.instance.batch();
      for (var doc in qs.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Successfully deleted ${qs.docs.length} posts.'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      _showError('Error deleting posts: $e');
    }
  }

  // 5. EDIT USER DETAILS DIALOG
  Future<void> _editUserDetails(UserModel user) async {
    final nameCtrl = TextEditingController(text: user.displayName);
    final phoneCtrl = TextEditingController(text: user.phoneNumber);
    final emailCtrl = TextEditingController(text: user.email); // Note: This changes DB, not Auth

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit ${user.displayName}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Display Name'),
              ),
              TextField(
                controller: phoneCtrl,
                decoration: const InputDecoration(labelText: 'Phone Number'),
                keyboardType: TextInputType.phone,
              ),
              TextField(
                controller: emailCtrl,
                decoration: const InputDecoration(labelText: 'Email (Database Only)'),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 10),
              const Text(
                'Note: Changing email here updates the profile but does NOT change their login credentials.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              _saveUserEdits(user, nameCtrl.text, phoneCtrl.text, emailCtrl.text);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveUserEdits(UserModel originalUser, String name, String phone, String email) async {
    try {
      // Re-parse name for firstName/surname logic
      String firstName = '';
      String surname = '';
      if (name.isNotEmpty) {
        final parts = name.trim().split(' ');
        if (parts.length >= 2) {
          firstName = parts.sublist(0, parts.length - 1).join(' ');
          surname = parts.last;
        } else {
          firstName = name;
        }
      }
      
      final updatedUser = UserModel(
        uid: originalUser.uid,
        email: email,
        displayName: name,
        firstName: firstName,
        surname: surname,
        phoneNumber: phone,
        photoURL: originalUser.photoURL,
        provider: originalUser.provider,
        isVerified: originalUser.isVerified,
        createdAt: originalUser.createdAt,
      );

      await _userService.updateUserProfile(updatedUser);
      _loadUsers(); // Reload list
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User details updated successfully!'), backgroundColor: Colors.green),
      );
    } catch (e) {
      _showError('Failed to update user: $e');
    }
  }

  Future<bool?> _showConfirmationDialog({required String title, required String content, required String confirmText, bool isDestructive = false}) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmText, style: TextStyle(color: isDestructive ? Colors.red : Colors.blue)),
          ),
        ],
      ),
    );
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: Colors.red));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by name, email, or phone...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _filteredUsers.isEmpty
              ? const Center(child: Text('No users found.'))
              : ListView.separated(
                  itemCount: _filteredUsers.length,
                  separatorBuilder: (ctx, i) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final user = _filteredUsers[index];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      leading: CircleAvatar(
                        backgroundImage: user.photoURL.isNotEmpty ? NetworkImage(user.photoURL) : null,
                        backgroundColor: Colors.grey.shade200,
                        child: user.photoURL.isEmpty
                            ? Text(user.displayName.isNotEmpty ? user.displayName[0].toUpperCase() : 'U')
                            : null,
                      ),
                      title: Row(
                        children: [
                          Expanded(child: Text(user.displayName.isEmpty ? 'No Name' : user.displayName, style: const TextStyle(fontWeight: FontWeight.bold))),
                          if (user.isVerified)
                            const Icon(Icons.verified, color: Colors.blue, size: 16),
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(user.email),
                          if (user.phoneNumber.isNotEmpty) Text(user.phoneNumber, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Verification Switch
                          Switch(
                            value: user.isVerified,
                            activeColor: Colors.green,
                            onChanged: (val) => _toggleVerification(user, val),
                          ),
                          // More Actions Menu
                          PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'edit') _editUserDetails(user);
                              if (value == 'delete_posts') _deleteAllPostsForUser(user.uid, user.displayName);
                              if (value == 'view_posts') {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) => AdminUserPostsScreen(
                                      userId: user.uid, 
                                      userName: user.displayName
                                    ),
                                  ),
                                );
                              }
                            },
                            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                              const PopupMenuItem<String>(
                                value: 'edit',
                                child: Row(children: [Icon(Icons.edit, color: Colors.blue), SizedBox(width: 8), Text('Edit Details')]),
                              ),
                              const PopupMenuItem<String>(
                                value: 'view_posts',
                                child: Row(children: [Icon(Icons.visibility, color: Colors.orange), SizedBox(width: 8), Text('Inspect Posts')]),
                              ),
                              const PopupMenuItem<String>(
                                value: 'delete_posts',
                                child: Row(children: [Icon(Icons.delete_forever, color: Colors.red), SizedBox(width: 8), Text('Delete All Posts')]),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}