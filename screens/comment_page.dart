import 'dart:io'; // Add this import for File class
import 'package:flutter/material.dart';
import 'package:classfy/screens/home.dart';
import 'package:classfy/screens/notification_page.dart';
import 'package:classfy/screens/calendar_page.dart';
import 'package:classfy/widgets/custom_nav_bar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:open_filex/open_filex.dart'; // For opening files

class CommentPage extends StatefulWidget {
  const CommentPage({super.key});

  @override
  State<CommentPage> createState() => _CommentPageState();
}

class _CommentPageState extends State<CommentPage> {
  int _selectedIndex = 2;
  final SupabaseClient _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _sharedDocs = [];
  bool _isLoading = true;
  String _currentView = 'received';

  @override
  void initState() {
    super.initState();
    _loadSharedDocuments();
  }

  Future<void> _loadSharedDocuments() async {
    setState(() => _isLoading = true);
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      final response = await _supabase
          .from('partage')
          .select('''
            *, 
            document:documentpartage(*), 
            sender:utilisateursource(*), 
            receiver:utilisateurcible(*)
          ''')
          .or('utilisateursource.eq.${user.id},utilisateurcible.eq.${user.id}')
          .neq('deleted_by_recipient', true);

      setState(() {
        _sharedDocs = List<Map<String, dynamic>>.from(response);
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading documents: $e')),
        );
      }
    }
  }

  Future<void> _deleteDocument(String shareId, bool deleteForEveryone) async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      if (deleteForEveryone) {
        // Delete for both parties
        await _supabase.from('partage').delete().eq('id', shareId);
      } else {
        // Mark as deleted for current user only
        await _supabase.from('partage')
          .update({'deleted_by_recipient': true})
          .eq('id', shareId);
      }

      await _loadSharedDocuments();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Document deleted successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting document: $e')),
        );
      }
    }
  }

  Future<void> _viewDocument(Map<String, dynamic> document) async {
    try {
      final filePath = document['contenu'] as String?;
      if (filePath == null) {
        throw Exception('Document path not found');
      }

      // For web/network files:
      if (filePath.startsWith('http')) {
        // Open in browser or download
        // You might want to use url_launcher package here
      } 
      // For local files:
      else {
        final file = File(filePath);
        if (await file.exists()) {
          await OpenFilex.open(file.path);
        } else {
          throw Exception('File not found at path: $filePath');
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error opening document: $e')),
        );
      }
    }
  }

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
    if (index == 0) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const HomeScreen()));
    } else if (index == 1) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const CalendarPage()));
    } else if (index == 3) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const NotificationPage()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Shared Documents'),
        backgroundColor: const Color(0xFFF5F5E6),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: DropdownButton<String>(
              value: _currentView,
              items: const [
                DropdownMenuItem(value: 'received', child: Text('Received')),
                DropdownMenuItem(value: 'sent', child: Text('Sent')),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _currentView = value);
                }
              },
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadSharedDocuments,
              child: _sharedDocs.isEmpty
                  ? const Center(child: Text('No shared documents found'))
                  : ListView.builder(
                      itemCount: _sharedDocs.length,
                      itemBuilder: (context, index) {
                        final doc = _sharedDocs[index];
                        final isSent = doc['utilisateursource'] == _supabase.auth.currentUser?.id;
                        final document = doc['document'] as Map<String, dynamic>?;
                        final otherUser = isSent 
                            ? doc['receiver'] as Map<String, dynamic>?
                            : doc['sender'] as Map<String, dynamic>?;

                        // Filter based on current view
                        if ((_currentView == 'received' && isSent) || 
                            (_currentView == 'sent' && !isSent)) {
                          return const SizedBox.shrink();
                        }

                        return Card(
                          margin: const EdgeInsets.all(8),
                          child: ListTile(
                            leading: const Icon(Icons.insert_drive_file),
                            title: Text(document?['titre'] ?? 'Untitled Document'),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(isSent 
                                    ? 'Sent to: ${otherUser?['email'] ?? 'Unknown'}'
                                    : 'Received from: ${otherUser?['email'] ?? 'Unknown'}'),
                                if (doc['note'] != null) Text(doc['note']),
                              ],
                            ),
                            trailing: PopupMenuButton<String>(
                              onSelected: (value) async {
                                if (value == 'view') {
                                  if (document != null) {
                                    await _viewDocument(document);
                                  }
                                } else if (value == 'delete_me') {
                                  await _deleteDocument(doc['id'].toString(), false);
                                } else if (value == 'delete_all') {
                                  await _deleteDocument(doc['id'].toString(), true);
                                }
                              },
                              itemBuilder: (context) => [
                                const PopupMenuItem(
                                  value: 'view',
                                  child: Text('View Document'),
                                ),
                                const PopupMenuItem(
                                  value: 'delete_me',
                                  child: Text('Delete for me only'),
                                ),
                                if (isSent) const PopupMenuItem(
                                  value: 'delete_all',
                                  child: Text('Delete for everyone'),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
      bottomNavigationBar: CustomNavBar(
        selectedIndex: _selectedIndex,
        onTabChange: _onItemTapped,
      ),
    );
  }
}