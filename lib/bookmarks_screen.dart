import 'package:flutter/material.dart';

class BookmarksScreen extends StatelessWidget {
  final List<Map<String, String>> bookmarks;

  const BookmarksScreen({super.key, required this.bookmarks});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF16213E),
        title: const Text('Bookmarks', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: bookmarks.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.bookmark_border_rounded,
                      size: 48, color: Colors.white24),
                  SizedBox(height: 12),
                  Text('No bookmarks yet',
                      style: TextStyle(color: Colors.white38, fontSize: 16)),
                ],
              ),
            )
          : ListView.builder(
              itemCount: bookmarks.length,
              itemBuilder: (ctx, i) {
                final bm = bookmarks[i];
                return ListTile(
                  leading: const Icon(Icons.bookmark_rounded,
                      size: 18, color: Color(0xFF4F8EF7)),
                  title: Text(
                    bm['title'] ?? '',
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    bm['url'] ?? '',
                    style: const TextStyle(
                        color: Colors.white38, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => Navigator.pop(context, bm['url']),
                  splashColor: Colors.white10,
                );
              },
            ),
    );
  }
}
