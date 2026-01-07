 import 'package:flutter/material.dart';
import 'package:classfy/widgets/custom_nav_bar.dart';
import 'package:file_picker/file_picker.dart';
import 'package:classfy/screens/calendar_page.dart';
import 'dart:io';
import 'package:video_player/video_player.dart';
import 'package:classfy/screens/comment_page.dart';
import 'package:classfy/screens/notification_page.dart';
import 'package:classfy/utils/dialogs.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:logger/logger.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _selectedIndex = 0;
  String _currentFolder = '';
  List<Map<String, dynamic>> _items = [];
  String _searchQuery = '';
  VideoPlayerController? _videoController;
  bool _isLoading = false;
  final SupabaseClient _supabase = Supabase.instance.client;
 String fullName = 'Loading...';
String userEmail = 'Loading...';
final logger = Logger();


  @override
  void initState() {
    super.initState();
    _loadInitialData();
    _loadUserProfile();
  }
 

Future<void> _loadUserProfile() async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user != null) {
    try {
      final data = await Supabase.instance.client
          .from('utilisateur')
          .select('nom, email')
          .eq('id', user.id)
          .single();

      logger.d('Fetched data: $data');

      setState(() {
        fullName = data['nom'] ?? 'user name';
        userEmail = data['email'] ?? 'No Email';
      });
    } catch (e) {
      logger.d('Error loading user profile: $e');
    }
  }
}


Future<void> _ensureUserExists() async {
  final user = _supabase.auth.currentUser;
  if (user == null) return;

  final existingUser = await _supabase
      .from('utilisateur')
      .select()
      .eq('id', user.id)
      .maybeSingle();

  if (existingUser == null) {
    await _supabase.from('utilisateur').insert({
      'id': user.id,
      'email': user.email, // or any other required fields
    });
  }
}

Future<void> _addFileToList(
  String name,
  String folder,
  String path, {
  bool isFolder = false,
  int? folderId, // Add this parameter to explicitly pass folder ID
}) async {
  final user = _supabase.auth.currentUser;
  if (user == null) {
    debugPrint('User not logged in.');
    return;
  }

  await _ensureUserExists();

  try {
    if (isFolder) {
      // Insert folder
      final response = await _supabase
          .from('dossier')
          .insert({
            'nom': name, 
            'utilisateurid': user.id,
          })
          .select()
          .single();

      setState(() {
        _items.add({
          'name': name,
          'folder': 'See All',
          'isFolder': true,
          'id': response['id'].toString(),
        });
      });
    } else {
      // If folderId wasn't passed explicitly, try to get it from folder name
      if (folderId == null && folder.isNotEmpty) {
        folderId = await _getOrCreateFolderId(folder, user.id);
      }

      final inserted = await _supabase
          .from('document')
          .insert({
            'titre': name,
            'type': _getFileType(path),
            'contenu': path,
            'dossierid': folderId,
            'utilisateurid': user.id,
          })
          .select()
          .single();

      setState(() {
        _items.add({
          'name': name,
          'folder': folder.isEmpty ? 'See All' : folder,
          'path': path,
          'type': _getFileType(path),
          'isFolder': false,
          'id': inserted['id'].toString(),
          'dossierid': folderId?.toString(),
        });
      });
    }
  } catch (e) {
    debugPrint('Error adding item: $e');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error adding item: ${e.toString()}')),
      );
    }
  }
}
// Helper function to get or create folder
Future<int?> _getOrCreateFolderId(String folderName, String userId) async {
  final existing = await _supabase
      .from('dossier')
      .select()
      .eq('nom', folderName)
      .eq('utilisateurid', userId)
      .maybeSingle();

  if (existing != null) return existing['id'];

  final newFolder = await _supabase
      .from('dossier')
      .insert({'nom': folderName, 'utilisateurid': userId})
      .select()
      .single();
  
  return newFolder['id'];
}

Future<void> _loadInitialData() async {
  if (!mounted) return;

  setState(() => _isLoading = true);

  try {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      debugPrint('No user found');
      return;
    }

    // Load folders
    final foldersResponse = await _supabase
        .from('dossier')
        .select()
        .eq('utilisateurid', user.id);

    // Load documents with folder info
    final documentsResponse = await _supabase
        .from('document')
        .select('*, dossier:dossierid(nom, utilisateurid)')
        .eq('utilisateurid', user.id);

    setState(() {
      _items = [
        ...foldersResponse.map<Map<String, dynamic>>((folder) => ({
              'name': folder['nom'] as String,
              'folder': 'See All',
              'isFolder': true,
              'id': folder['id'].toString(),
            })),
        ...documentsResponse.map<Map<String, dynamic>>((file) {
          if (file['dossier'] == null || file['dossier']['utilisateurid'] == user.id) {
            return {
              'name': file['titre'] as String,
              'folder': file['dossier']?['nom'] ?? 'See All',
              'path': file['contenu'] as String,
              'type': file['type'] as String,
              'isFolder': false,
              'id': file['id'].toString(),
            };
          }
          return {};
        }).where((item) => item.isNotEmpty),
      ];
    });
  } catch (e) {
    debugPrint('Error loading data: $e');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading data: ${e.toString()}')),
      );
    }
  } finally {
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }
}


  void onItemTapped(int index) {
    if (index == 1) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const CalendarPage()),
      );
    } else if (index == 2) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const CommentPage()),
      );
    } else if (index == 3) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const NotificationPage()),
      );
    }
  }

  List<Map<String, dynamic>> get filteredItems {
    if (_searchQuery.isEmpty) return _items;
    return _items.where((item) {
      return item['name']!.toLowerCase().contains(_searchQuery.toLowerCase()) ||
             item['folder']!.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
   
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5E6),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F5E6),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () {
            if (_currentFolder.isNotEmpty) {
              setState(() => _currentFolder = '');
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Container(
          height: 45,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
          ),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Search',
              prefixIcon: Icon(Icons.search, color: Colors.grey),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(vertical: 12),
            ),
            onChanged: (value) => setState(() => _searchQuery = value),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadInitialData,
          ),
          Consumer(
            builder: (context, userProvider, child) => Padding(
              padding: const EdgeInsets.only(right: 10),
              child: GestureDetector(
                onTap: () { 
          
            showProfileDialog(context, fullName, userEmail);

          
        },
                child: Icon(Icons.person),
              ),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildImportButton(Icons.insert_drive_file, 'import\nFile', () async {
                  FilePickerResult? result = await FilePicker.platform.pickFiles(
                    type: FileType.custom,
                    allowedExtensions: ['pdf', 'doc', 'docx', 'ppt', 'pptx'],
                  );
                  if (result != null && result.files.single.path != null) {
                    _showNameInputDialog(result.files.single.name, result.files.single.path!);
                  }
                }),
                _buildImportButton(Icons.image, 'import\nimage', () async {
                  FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.image);
                  if (result != null && result.files.single.path != null) {
                    _showNameInputDialog(result.files.single.name, result.files.single.path!);
                  }
                }),
                _buildImportButton(Icons.videocam, 'import\nvideo', () async {
                  FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.video);
                  if (result != null && result.files.single.path != null) {
                    _showNameInputDialog(result.files.single.name, result.files.single.path!);
                  }
                }),
                _buildImportButton(Icons.create_new_folder, 'New\nFolder', () {
                  _showNameInputDialog('New Folder', null, isFolder: true);
                }),
              ],
            ),
            const SizedBox(height: 20),
            Expanded(
              child: ListView(
                children: [
                  ...filteredItems.where((item) {
                    final name = item['name']?.toLowerCase() ?? '';
                    final folder = item['folder'] ?? '';
                    final matchesQuery = _searchQuery.isEmpty || name.contains(_searchQuery.toLowerCase());
                    final matchesFolder = _currentFolder.isEmpty ? folder == 'See All' : folder == _currentFolder;
                    return matchesQuery && matchesFolder;
                  }).map((item) {
                    if (item['isFolder'] == true) {
                      return ListTile(
                        leading: const Icon(Icons.folder),
                        title: Text(item['name'] ?? ''),
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) async {
                            if (value == 'delete') {
                              try {
                                await _supabase
                                    .from('dossier')
                                    .delete()
                                    .eq('id', item['id']);
                                setState(() {
                                  _items.remove(item);
                                });
                              } catch (e) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Error deleting folder: $e')),
                                );
                              }
                            } else if (value == 'modify') {
                              _showEditItemDialog(item, isFolder: true);
                            }
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'delete', child: Text('Delete')),
                            PopupMenuItem(value: 'modify', child: Text('Modify')),
                           
                          ],
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => FolderScreen(
                                folderName: item['name']!,
                                items: _items,
                                onAddItem: (newItem) => setState(() => _items.add(newItem)),
                              ),
                            ),
                          );
                        },
                      );
                    } else {
                      return ListTile(
                        leading: item['type'] == 'image'
                            ? Image.file(
                                File(item['path']!),
                                width: 40,
                                height: 40,
                                fit: BoxFit.cover,
                              )
                            : Icon(_getFileIcon(item['path'] ?? '')),
                        title: Text(item['name'] ?? ''),
                        subtitle: Text(item['folder'] ?? 'No Folder'),
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) async {
                            if (value == 'delete') {
                              try {
                               
                                await _supabase
                                    .from('document')
                                    .delete()
                                    .eq('id', item['id']);
                                setState(() {
                                  _items.remove(item);
                                });
                              } catch (e) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Error deleting file: $e')),
                                );
                              }
                            } else if (value == 'modify') {
                              _showEditItemDialog(item, isFolder: false);
                            }else if (value == 'send') {
                              Future.delayed(Duration.zero, () {
                            _showSendDocumentDialog(item);
                               });

                            }
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'delete', child: Text('Delete')),
                            PopupMenuItem(value: 'modify', child: Text('Modify')),
                            PopupMenuItem(value: 'send', child: Text('Send')),
                          ],
                        ),
                        onTap: () => previewFile(context, item['path'] ?? '' ),
                      );
                    }
                  })
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: CustomNavBar(
        selectedIndex: _selectedIndex,
        onTabChange: onItemTapped,
      ),
    );
  }
Future<void> _showSendDocumentDialog(Map<String, dynamic> document) async {
  final user = _supabase.auth.currentUser;
  if (user == null) return;

  if (!mounted) return;
  final context = this.context;

  setState(() => _isLoading = true);
  try {
    final usersResponse = await _supabase
        .from('utilisateur')
        .select('id, email, nom')
        .neq('id', user.id);

    if (usersResponse.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No other users found to share with')),
        );
      }
      return;
    }

    final usersList = List<Map<String, dynamic>>.from(usersResponse);
    final uniqueUsers = _removeDuplicateEmails(usersList);

    String? selectedEmail;
    String note = '';

  await showGeneralDialog(
  context: context,
  barrierDismissible: false,
  barrierColor: Colors.black54,
  transitionDuration: const Duration(milliseconds: 200),
  pageBuilder: (_, __, ___) {
    return SafeArea(
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F5E6),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 20),
                const Text(
                  'Send Document',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 20),
                DropdownButtonFormField<String>(
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.grey[50],
                    labelText: 'Recipient Email',
                    labelStyle: TextStyle(color: Colors.black54),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 16,
                    ),
                  ),
                  dropdownColor: Colors.white,
                  style: TextStyle(color: Colors.black87),
                  items: uniqueUsers.map((user) {
                    final email = user['email'] as String;
                    return DropdownMenuItem<String>(
                      value: email,
                      child: Text(
                        '$email (${user['nom']})',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.black87),
                      ),
                    );
                  }).toList(),
                  onChanged: (value) => selectedEmail = value,
                ),
                const SizedBox(height: 16),
                TextField(
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.grey[50],
                    labelText: 'Note (Optional)',
                    labelStyle: TextStyle(color: Colors.black54),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                  ),
                  style: TextStyle(color: Colors.black87),
                  onChanged: (value) => note = value,
                  maxLines: 3,
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: Color(0xFF7D4A3B),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('CANCEL'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF7D4A3B),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                      ),
                      onPressed: () async {
                        if (selectedEmail == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please select a recipient')),
                          );
                          return;
                        }
                        try {
                          final recipient = uniqueUsers.firstWhere(
                            (u) => u['email'] == selectedEmail,
                          );
                          await _supabase.from('partage').insert({
                            'utilisateursource': user.id,
                            'utilisateurcible': recipient['id'],
                            'documentpartage': int.parse(document['id']),
                            'note': note,
                          });
                          Navigator.pop(context);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Document sent successfully!'),
                                duration: Duration(seconds: 2),
                              ),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Error: ${e.toString()}')),
                            );
                          }
                        }
                      },
                      child: const Text(
                        'SEND',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  },
);

  } catch (e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  } finally {
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }
}
// Helper function to remove duplicate emails
List<Map<String, dynamic>> _removeDuplicateEmails(List<Map<String, dynamic>> users) {
  final uniqueEmails = <String>{};
  return users.where((user) {
    final email = user['email'] as String?;
    if (email == null || uniqueEmails.contains(email)) {
      return false;
    }
    uniqueEmails.add(email);
    return true;
  }).toList();
}


  Widget _buildImportButton(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 30, color: Colors.black),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Colors.black),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

void _showNameInputDialog(String defaultName, String? filePath, {bool isFolder = false}) {
  String name = defaultName;
  String folder = "";

  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(isFolder ? 'New Folder' : 'Add File'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            decoration: InputDecoration(labelText: isFolder ? 'Folder Name' : 'File Name'),
            onChanged: (value) => name = value,
          ),
          if (!isFolder)
            TextField(
              decoration: const InputDecoration(labelText: 'Folder (Optional)'),
              onChanged: (value) => folder = value,
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () async {
            Navigator.of(context).pop();
            
            // Get the current folder's ID if we're adding to a specific folder
            int? folderId;
            if (_currentFolder.isNotEmpty && !isFolder) {
              final folderItem = _items.firstWhere(
                (item) => item['name'] == _currentFolder && item['isFolder'] == true,
                orElse: () => {},
              );
              if (folderItem.isNotEmpty) {
                folderId = int.tryParse(folderItem['id'].toString());
              }
            }

            await _addFileToList(
              name,
              folder,
              filePath ?? '',
              isFolder: isFolder,
              folderId: folderId, // Pass the folder ID explicitly
            );
          },
          child: const Text('Add'),
        ),
      ],
    ),
  );
}

  void _showEditItemDialog(Map<String, dynamic> item, {required bool isFolder}) {
    final nameController = TextEditingController(text: item['name']);
    final folderController = TextEditingController(text: item['folder'] == 'See All' ? '' : item['folder']);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Modify ${isFolder ? "Folder" : "File"}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: InputDecoration(labelText: 'New ${isFolder ? "folder" : "file"} name'),
            ),
            if (!isFolder)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TextField(
                  controller: folderController,
                  decoration: const InputDecoration(
                    labelText: 'Folder name (leave blank = root)',
                  ),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final newName = nameController.text.trim();
              String newFolder = isFolder ? '' : folderController.text.trim();
              if (newName.isEmpty) return;

              try {
                if (isFolder) {
                  await _supabase
                      .from('dossier')
                      .update({'nom': newName})
                      .eq('id', item['id']);
                } else {
                  await _supabase
                      .from('document')
                      .update({'titre': newName})
                      .eq('id', item['id']);
                }

                setState(() {
                  if (isFolder) {
                    final oldName = item['name']!;
                    item['name'] = newName;
                    for (var sub in _items) {
                      if (sub['folder'] == oldName) sub['folder'] = newName;
                    }
                    if (_currentFolder == oldName) _currentFolder = newName;
                  } else {
                    if (newFolder.isEmpty) newFolder = 'See All';
                    item['name'] = newName;
                    item['folder'] = newFolder;
                  }
                });

                Navigator.pop(context);
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error updating item: $e')),
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  String _getFileType(String path) {
    final extension = path.split('.').last.toLowerCase();

    if (['jpg', 'jpeg', 'png', 'gif', 'bmp'].contains(extension)) {
      return 'image';
    } else if (['mp4', 'mov', 'avi', 'mkv'].contains(extension)) {
      return 'video';
    } else if (['pdf', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx', 'txt'].contains(extension)) {
      return 'document';
    } else {
      return 'unknown';
    }
  }

  IconData _getFileIcon(String path) {
    final ext = path.split('.').last.toLowerCase();
    switch (ext) {
      case 'pdf':
        return Icons.picture_as_pdf;
      case 'doc':
      case 'docx':
        return Icons.description;
      case 'ppt':
      case 'pptx':
        return Icons.slideshow;
      case 'mp4':
      case 'mov':
        return Icons.videocam;
      default:
        return Icons.insert_drive_file;
    }
  }
  
}

class FolderScreen extends StatefulWidget {
  final String folderName;
  final List<Map<String, dynamic>> items;
  final Function(Map<String, dynamic>) onAddItem;

  const FolderScreen({
    super.key,
    required this.folderName,
    required this.items,
    required this.onAddItem,
    
  });

  @override
  State<FolderScreen> createState() => _FolderScreenState();
}

class _FolderScreenState extends State<FolderScreen> {
  late String _currentFolder;
  String _searchQuery = '';
  final SupabaseClient _supabase = Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _currentFolder = widget.folderName;
  }

 List<Map<String, dynamic>> get filteredItems {
    return widget.items.where((item) {
      final name = item['name']?.toLowerCase() ?? '';
      final matchesQuery = _searchQuery.isEmpty || name.contains(_searchQuery.toLowerCase());
      
      if (item['isFolder'] == true) {
        // For folders, show them only in their parent folder or root
        final folder = item['folder'] ?? '';
        return matchesQuery && (folder == _currentFolder || 
              (_currentFolder == 'Home' && folder.isEmpty));
      } else {
        // For files, show them in their assigned folder
        final folder = item['folder'] ?? '';
        return matchesQuery && folder == _currentFolder;
      }
    }).toList();
  }

  IconData _getFileIcon(String path) {
    if (path.endsWith('.pdf')) return Icons.picture_as_pdf;
    if (path.endsWith('.jpg') || path.endsWith('.jpeg') || path.endsWith('.png')) return Icons.image;
    if (path.endsWith('.mp4')) return Icons.videocam;
    return Icons.insert_drive_file;
  }

  void _showEditItemDialog(Map<String, dynamic> item, {required bool isFolder}) {
    final nameController = TextEditingController(text: item['name']);
    final folderController = TextEditingController(text: item['folder'] == 'See All' ? '' : item['folder']);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Modify ${isFolder ? "Folder" : "File"}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: InputDecoration(labelText: 'New ${isFolder ? "folder" : "file"} name'),
            ),
            if (!isFolder)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TextField(
                  controller: folderController,
                  decoration: const InputDecoration(
                    labelText: 'Folder name (leave blank = root)',
                  ),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final newName = nameController.text.trim();
              String newFolder = isFolder ? '' : folderController.text.trim();
              if (newName.isEmpty) return;

              try {
                if (isFolder) {
                  await _supabase
                      .from('dossier')
                      .update({'nom': newName})
                      .eq('id', item['id']);
                } else {
                  await _supabase
                      .from('document')
                      .update({'titre': newName})
                      .eq('id', item['id']);
                }

                setState(() {
                  if (isFolder) {
                    final oldName = item['name']!;
                    item['name'] = newName;
                    for (var sub in widget.items) {
                      if (sub['folder'] == oldName) sub['folder'] = newName;
                    }
                    if (_currentFolder == oldName) _currentFolder = newName;
                  } else {
                    if (newFolder.isEmpty) newFolder = 'See All';
                    item['name'] = newName;
                    item['folder'] = newFolder;
                  }
                });

                Navigator.pop(context);
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error updating item: $e')),
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5E6),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F5E6),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _currentFolder == 'Home' ? '📁 All Files' : '📁 $_currentFolder',
              style: const TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.w600,
                fontSize: 18,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              height: 36,
              decoration: BoxDecoration(
                color: const Color.fromARGB(255, 255, 255, 255),
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Search',
                  prefixIcon: Icon(Icons.search, color: Colors.grey),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 10),
                ),
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },
              ),
            ),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildImportButton(Icons.file_present, 'import\nFile', () async {
  FilePickerResult? result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['pdf', 'doc', 'docx', 'ppt', 'pptx'],
  );
  if (!context.mounted) return;
  if (result != null && result.files.single.path != null) {
    // Get the current folder's ID
    final currentFolder = widget.items.firstWhere(
      (item) => item['name'] == widget.folderName && item['isFolder'] == true,
      orElse: () => {},
    );
    
    showNameInputDialogWithCheck(
      context: context,
      defaultName: result.files.single.name,
      filePath: result.files.single.path!,
      currentFolder: _currentFolder,
      items: widget.items,
      isFolder: true,
      onAddItem: (newItem) {
        // Ensure the document is saved with the folder ID
        if (currentFolder.isNotEmpty) {
          newItem['dossierid'] = currentFolder['id'].toString();
        }
        widget.onAddItem(newItem);
        setState(() {});
      },
    );
  }
}),     
                _buildImportButton(Icons.image, 'import\nimage', () async {
                  FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.image);
                  if (!context.mounted) return;
                  if (result != null && result.files.single.path != null) {
                    showNameInputDialogWithCheck(
                      context: context,
                      defaultName: result.files.single.name,
                      filePath: result.files.single.path!,
                      currentFolder: _currentFolder,
                      items: widget.items,
                      isFolder: false,
                      onAddItem: (newItem) {
                        widget.onAddItem(newItem);
                        setState(() {});
                      },
                    );
                  }
                }),
                _buildImportButton(Icons.videocam, 'import\nvideo', () async {
                  FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.video);
                  if (!context.mounted) return;
                  if (result != null && result.files.single.path != null) {
                    showNameInputDialogWithCheck(
                      context: context,
                      defaultName: result.files.single.name,
                      filePath: result.files.single.path!,
                      currentFolder: _currentFolder,
                      items: widget.items,
                      isFolder: false,
                      onAddItem: (newItem) {
                        widget.onAddItem(newItem);
                        setState(() {});
                      },
                    );
                  }
                }),
                _buildImportButton(Icons.create_new_folder, 'New\nFolder', () {
                  showNameInputDialogWithCheck(
                    context: context,
                    defaultName: 'New Folder',
                    filePath: null,
                    currentFolder: _currentFolder,
                    items: widget.items,
                    isFolder: true,
                    // In the FolderScreen where you create new items:
onAddItem: (newItem) {
  widget.onAddItem(newItem);
  setState(() {});
},
                  );
                }),
              ],
            ),
            const SizedBox(height: 20),
            Expanded(
              child: filteredItems.isEmpty
                  ? const Center(child: Text('No results found'))
                  : ListView(
                      children: filteredItems.map((item) {
                        if (item['isFolder'] == true) {
                          return ListTile(
                            leading: const Icon(Icons.folder),
                            title: Text(item['name'] ?? ''),
                            trailing: PopupMenuButton<String>(
                              onSelected: (value) async {
                                if (value == 'delete') {
                                  try {
                                    await _supabase
                                        .from('dossier')
                                        .delete()
                                        .eq('id', item['id']);
                                    setState(() {
                                      widget.items.remove(item);
                                    });
                                  } catch (e) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Error deleting folder: $e')),
                                    );
                                  }
                                } else if (value == 'modify') {
                                  _showEditItemDialog(item, isFolder: true);
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(value: 'delete', child: Text('Delete')),
                                PopupMenuItem(value: 'modify', child: Text('Modify')),
                              ],
                            ),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => FolderScreen(
                                    folderName: item['name']!,
                                    items: widget.items,
        onAddItem: (newItem) => setState(() => widget.items.add(newItem)),
                                  ),
                                ),
                              );
                            },
                          );
                        } else {
                          return ListTile(
                            leading: Icon(_getFileIcon(item['path'] ?? '')),
                            title: Text(item['name'] ?? ''),
                            trailing: PopupMenuButton<String>(
                              onSelected: (value) async {
                                if (value == 'delete') {
                                  try {
                                    await _supabase
                                        .from('document')
                                        .delete()
                                        .eq('id', item['id']);
                                    setState(() {
                                      widget.items.remove(item);
                                    });
                                  } catch (e) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Error deleting file: $e')),
                                    );
                                  }
                                } else if (value == 'modify') {
                                  _showEditItemDialog(item, isFolder: false);
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(value: 'delete', child: Text('Delete')),
                                PopupMenuItem(value: 'modify', child: Text('Modify')),
                              ],
                            ),
                            onTap: () => previewFile(context, item['path'] ?? ''),
                          );
                        }
                      }).toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImportButton(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 30, color: Colors.black),
          ),
          const SizedBox(height: 4),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.black)),
        ],
      ),
    );
  }
}