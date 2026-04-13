import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/property.dart';

class AdminUserPostsScreen extends StatefulWidget {
  final String userId;
  final String userName;

  const AdminUserPostsScreen({
    Key? key,
    required this.userId,
    required this.userName,
  }) : super(key: key);

  @override
  State<AdminUserPostsScreen> createState() => _AdminUserPostsScreenState();
}

class _AdminUserPostsScreenState extends State<AdminUserPostsScreen> {
  bool _isLoading = true;
  List<Property> _posts = [];

  @override
  void initState() {
    super.initState();
    _loadUserPosts();
  }

  Future<void> _loadUserPosts() async {
    setState(() => _isLoading = true);
    try {
      // Query properties where ownerId matches the user
      final snapshot = await FirebaseFirestore.instance
          .collection('properties')
          .where('ownerId', isEqualTo: widget.userId)
          .orderBy('createdAt', descending: true)
          .get();

      setState(() {
        _posts = snapshot.docs.map((doc) => Property.fromDoc(doc)).toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading posts: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _deletePost(String propertyId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Post?'),
        content: const Text('Are you sure? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await FirebaseFirestore.instance.collection('properties').doc(propertyId).delete();
      
      setState(() {
        _posts.removeWhere((p) => p.id == propertyId);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Post deleted successfully'), backgroundColor: Colors.green),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error deleting post: $e'), backgroundColor: Colors.red),
      );
    }
  }

  String _formatDate(DateTime date) {
    return "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("${widget.userName}'s Posts"),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _posts.isEmpty
              ? Center(child: Text('${widget.userName} has no posts.'))
              : ListView.separated(
                  padding: const EdgeInsets.all(10),
                  itemCount: _posts.length,
                  separatorBuilder: (ctx, i) => const Divider(),
                  itemBuilder: (context, index) {
                    final post = _posts[index];
                    return Card(
                      elevation: 2,
                      child: ListTile(
                        leading: post.images.isNotEmpty
                            ? Image.network(post.images.first, width: 50, height: 50, fit: BoxFit.cover)
                            : Container(width: 50, height: 50, color: Colors.grey[300], child: const Icon(Icons.home)),
                        title: Text(post.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('\$${post.price} - ${post.city}'),
                            Text(
                              'Posted: ${_formatDate(post.createdAt)}',
                              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                            ),
                            if (post.isOwnerVerified)
                              const Row(children: [
                                Icon(Icons.verified, size: 14, color: Colors.blue),
                                SizedBox(width: 4),
                                Text('Verified Post', style: TextStyle(fontSize: 12, color: Colors.blue)),
                              ])
                          ],
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deletePost(post.id),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}