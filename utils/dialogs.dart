import 'dart:io';
import 'package:flutter/material.dart';
import 'package:classfy/screens/file_viewer_screen.dart'; // <-- update with import 'dart:io';



import 'package:supabase_flutter/supabase_flutter.dart';


void showProfileDialog(BuildContext context, String fullName, String email) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircleAvatar(
            radius: 30,
            child: Icon(Icons.person, size: 40),
          ),
          const SizedBox(height: 10),
          Text(
            fullName,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 5),
          Text(
            email,
            style: const TextStyle(color: Colors.grey),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Supabase.instance.client.auth.signOut();
            Navigator.pushReplacementNamed(context, '/login');
          },
          child: const Text("Log Out"),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text("Close"),
        ),
      ],
    ),
  );
}


void previewFile(BuildContext context, String path) {
  final file = File(path);
  if (!file.existsSync()) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('File does not exist')),
    );
    return;
  }
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => FileViewerScreen(file: file),
    ),
  );
}
void showNameInputDialogWithCheck({
  required BuildContext context,
  required String defaultName,
  String? filePath,
  required String currentFolder,
  required List<Map<String, dynamic>> items, // Can stay dynamic here if needed
  required Function(Map<String, String> newItem) onAddItem, // <- changed to Map<String, String>
  bool isFolder = false,
}) {
  String name = defaultName;

  showDialog(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: Text(isFolder ? 'New Folder' : 'Add File'),
        content: TextField(
          decoration: InputDecoration(labelText: isFolder ? 'Folder Name' : 'File Name'),
          onChanged: (value) => name = value,
        ),
        actions: [
          TextButton(
            onPressed: () {
              final alreadyExists = items.any((item) =>
                  item['folder'] == currentFolder && item['name'] == name);

              if (alreadyExists) {
                Navigator.of(context).pop(); // Close dialog
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Item with this name already exists in this folder'),
                  ),
                );
                return;
              }

              Navigator.of(context).pop();
              onAddItem({
                'name': name,
                'folder': currentFolder,
                'path': filePath ?? '',
                'isFolder': isFolder.toString(),
              });
            },
            child: const Text('Add'),
          ),
        ],
      );
    },
  );
}
