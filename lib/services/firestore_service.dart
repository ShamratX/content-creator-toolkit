import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../models/generated_content_model.dart';
import '../models/usage_model.dart';

final _dayFormat = DateFormat('yyyy-MM-dd');

/// Read-only Firestore access for usage counters (display only, §3) and the
/// Library screen's generated_content list.
class FirestoreService {
  FirestoreService({FirebaseFirestore? firestore}) : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Stream<DailyUsage> watchTodayUsage(String uid) {
    final today = _dayFormat.format(DateTime.now().toUtc());
    return _db
        .collection('usage')
        .doc(uid)
        .collection('daily')
        .doc(today)
        .snapshots()
        .map((snap) => DailyUsage.fromFirestore(snap.data()));
  }

  Stream<List<GeneratedContentItem>> watchLibrary(String uid, {ToolKind? filter}) {
    Query<Map<String, dynamic>> query = _db
        .collection('generated_content')
        .doc(uid)
        .collection('items')
        .orderBy('createdAt', descending: true);
    if (filter != null) {
      query = query.where('tool', isEqualTo: filter.key);
    }
    return query.snapshots().map(
      (snap) => snap.docs.map((doc) => GeneratedContentItem.fromFirestore(doc.id, doc.data())).toList(),
    );
  }

  Future<void> deleteLibraryItem(String uid, String itemId) {
    return _db.collection('generated_content').doc(uid).collection('items').doc(itemId).delete();
  }

  Stream<Map<String, dynamic>> watchVideoJob(String jobId) {
    return _db.collection('video_jobs').doc(jobId).snapshots().map((snap) => snap.data() ?? {});
  }
}
