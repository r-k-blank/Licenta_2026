import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/social/data/repositories/post_repository.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/post_model.dart';

class EditPostScreen extends StatefulWidget {
  final PostModel post;

  const EditPostScreen({super.key, required this.post});

  @override
  State<EditPostScreen> createState() => _EditPostScreenState();
}

class _EditPostScreenState extends State<EditPostScreen> {
  // Facem o copie locală a itemelor pentru a le modifica
  late List<PostItem> _items;
  // Controllere pentru text (ca să putem edita)
  late List<TextEditingController> _controllers;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    // 1. Copiem lista (ca să nu modificăm originalul direct)
    _items = List.from(widget.post.items);
    
    // 2. Inițializăm controllere pentru fiecare descriere
    _controllers = _items.map((item) {
      return TextEditingController(text: item.description);
    }).toList();
  }

  @override
  void dispose() {
    for (var c in _controllers) c.dispose();
    super.dispose();
  }

  Future<void> _saveChanges() async {
    setState(() => _isSaving = true);

    try {
      // 1. Reconstruim lista de items cu noile descrieri
      List<PostItem> updatedList = [];
      for (int i = 0; i < _items.length; i++) {
        final oldItem = _items[i];
        updatedList.add(PostItem(
          imageUrl: oldItem.imageUrl,
          locationName: oldItem.locationName,
          description: _controllers[i].text, // Textul nou
          latitude: oldItem.latitude,
          longitude: oldItem.longitude,
        ));
      }

      // 2. Trimitem la Repository
      await context.read<PostRepository>().updatePost(widget.post.id, updatedList);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Post updated!")));
        Navigator.pop(context); // Ieșim din ecran
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _deleteItem(int index) {
    // Nu permitem ștergerea ultimei poze (postarea nu poate fi goală)
    if (_items.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Cannot delete the last item. Delete the post instead.")));
      return;
    }

    setState(() {
      _items.removeAt(index);
      _controllers[index].dispose(); // Curățăm memoria
      _controllers.removeAt(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Edit Post"),
        actions: [
          IconButton(
            icon: _isSaving 
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) 
              : const Icon(Icons.check, color: AppColors.secondary),
            onPressed: _isSaving ? null : _saveChanges,
          )
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _items.length,
        separatorBuilder: (c, i) => const Divider(height: 30),
        itemBuilder: (context, index) {
          final item = _items[index];
          
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Item (Locație + Ștergere)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Chip(
                    avatar: const Icon(Icons.location_on, size: 14, color: Colors.white),
                    label: Text(item.locationName),
                    backgroundColor: AppColors.secondary,
                    labelStyle: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () => _deleteItem(index),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              
              // Conținut (Poză + Editare Text)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Poza (Mică)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      item.imageUrl,
                      width: 100,
                      height: 100,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 12),
                  
                  // Text Field
                  Expanded(
                    child: TextField(
                      controller: _controllers[index],
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: "Caption",
                        border: OutlineInputBorder(),
                        alignLabelWithHint: true,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}