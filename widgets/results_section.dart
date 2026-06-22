import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';

import '../screens/analysis_description_page.dart';

class ResultsSection extends StatefulWidget {
  const ResultsSection({super.key});

  @override
  State<ResultsSection> createState() => _ResultsSectionState();
}

class _ResultsSectionState extends State<ResultsSection> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Track expanded panels per result item, so each card can show References independently.
  final Set<String> _expandedResultIds = <String>{};

  void _toggleExpanded(String resultId) {
    setState(() {
      if (_expandedResultIds.contains(resultId)) {
        _expandedResultIds.remove(resultId);
      } else {
        _expandedResultIds.add(resultId);
      }
    });
  }

  void _showPdfNotImplementedSnackBar() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Save as PDF is not implemented (front-end only).')),
    );
  }

  Future<void> _deleteResult(String docId) async {
    final user = _auth.currentUser;
    if (user == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to delete results.')),
      );
      return;
    }

    try {
      final docRef = _firestore.collection('analysis_results').doc(docId);

      // Ownership guard (prevents unnecessary permission-denied calls)
      final snap = await docRef.get();
      final data = snap.data();

      final ownerUid = data?['uid'] as String?;
      if (ownerUid == null || ownerUid != user.uid) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('You can only delete your own results.')),
        );
        return;
      }

      await docRef.delete();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Result deleted successfully')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete result: $error')),
      );
    }
  }

  Future<void> _confirmAndDeleteResult(String docId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Confirmation of Deletion'),
          content: const Text('Are you sure you want to delete this result?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('No'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Yes'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await _deleteResult(docId);
    }
  }

  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final dateToCheck = DateTime(dateTime.year, dateTime.month, dateTime.day);

    String dayPart;
    if (dateToCheck == today) {
      dayPart = 'Today';
    } else if (dateToCheck == yesterday) {
      dayPart = 'Yesterday';
    } else {
      final months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec'
      ];
      dayPart =
          '${months[dateTime.month - 1]} ${dateTime.day}, ${dateTime.year}';
    }

    final hour = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final period = dateTime.hour < 12 ? 'AM' : 'PM';

    return '$dayPart - $hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    if (user == null) {
      return const SizedBox.shrink();
    }

    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('analysis_results')
          .where('uid', isEqualTo: user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text(
                'Unable to load results',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          );
        }

        var results = snapshot.data?.docs ?? [];

        if (results.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text(
                'No results yet',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          );
        }

        // Sort results by uploadedAt in descending order
        results.sort((a, b) {
          final timeA =
              (a.data() as Map<String, dynamic>)['uploadedAt'] as Timestamp?;
          final timeB =
              (b.data() as Map<String, dynamic>)['uploadedAt'] as Timestamp?;

          if (timeA == null || timeB == null) return 0;
          return timeB.compareTo(timeA);
        });

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Text(
                'Recent Results',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
              ),
            ),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: results.length,
              itemBuilder: (context, index) {
                final result = results[index];
                final data = result.data() as Map<String, dynamic>;
                final diseaseName = data['diseaseName'] as String? ?? 'Unknown';
                final uploadedAt = data['uploadedAt'] as Timestamp?;
                final imageName = data['imageName'] as String? ?? '';
                final imageUrl = data['imageUrl'] as String?;

                final formattedDate = uploadedAt != null
                    ? _formatDateTime(uploadedAt.toDate())
                    : 'Unknown date';

                return Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Card(
                    elevation: 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          onTap: () async {
                            String? resolvedImageUrl = imageUrl;

                            // Prefer Firestore URL; otherwise backfill using either:
                            // 1) imageStoragePath (new field), or
                            // 2) analysis_results/{uid}/{imageName} (legacy).
                            final imageStoragePath =
                                data['imageStoragePath'] as String?;

                            if (resolvedImageUrl == null) {
                              try {
                                if (imageStoragePath != null &&
                                    imageStoragePath.isNotEmpty) {
                                  resolvedImageUrl = await FirebaseStorage
                                      .instance
                                      .ref(imageStoragePath)
                                      .getDownloadURL();
                                } else if (imageName.isNotEmpty) {
                                  // Legacy fallback path.
                                  final storageRef = FirebaseStorage.instance.ref(
                                      'analysis_results/${user.uid}/$imageName');
                                  resolvedImageUrl =
                                      await storageRef.getDownloadURL();
                                }
                              } catch (e) {
                                debugPrint('Image URL resolve failed: $e');
                              }
                            }

                            if (!mounted) return;
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => AnalysisDescriptionPage(
                                  diseaseName: diseaseName,
                                  imageUrl: resolvedImageUrl ?? imageUrl,
                                ),
                              ),
                            );
                          },
                          leading: Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: const Color(0xFF3BA745),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.eco,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          title: Text(
                            diseaseName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                              color: Colors.black,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Text(
                                formattedDate,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                ),
                              ),
                              if (imageName.isNotEmpty)
                                Text(
                                  imageName,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey[500],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: Colors.red, size: 20),
                            onPressed: () => _confirmAndDeleteResult(result.id),
                          ),
                        ),

                        // Saved diseases panel (front-end only UI)
                        if (_expandedResultIds.contains(result.id))
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 6),

                                const SizedBox(height: 10),
                                // Front-end-only UI: show references hint based on disease name.
                                Text(
                                  diseaseName == 'Mosaic'
                                      ? 'Mosaic References (front-end UI stub):\n- http://pvo.bio-mirror.cn/descr770.htm'
                                      : '',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
