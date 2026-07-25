import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class ProfilePhotoService {
  static final FirebaseStorage _storage = FirebaseStorage.instance;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final ImagePicker _picker = ImagePicker();

  static Future<String?> uploadProfilePhoto() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        return null;
      }

      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 300,
        maxHeight: 300,
        imageQuality: 70,
      );

      if (image == null) {
        return null;
      }

      // Byte uploads work consistently across mobile, desktop, and web and do
      // not introduce a dart:io dependency into the web build.
      final bytes = await image.readAsBytes();
      if (bytes.isEmpty) {
        return null;
      }

      final reference = _storage.ref().child('profile_photos/${user.uid}.jpg');
      final upload = reference.putData(
        bytes,
        SettableMetadata(
          contentType: image.mimeType ?? 'image/jpeg',
          cacheControl: 'max-age=3600',
        ),
      );
      final snapshot = await upload.timeout(const Duration(seconds: 30));
      final downloadUrl = await snapshot.ref.getDownloadURL();

      await _firestore.collection('users').doc(user.uid).set({
        'photoURL': downloadUrl,
        'photoUrl': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      await user.updatePhotoURL(downloadUrl);

      return downloadUrl;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> getProfilePhotoURL(String userId) async {
    try {
      final document = await _firestore.collection('users').doc(userId).get();
      final data = document.data();
      final canonicalURL = data?['photoURL'];
      if (canonicalURL is String && canonicalURL.isNotEmpty) {
        return canonicalURL;
      }

      // Keep old profiles readable while all new writes use `photoURL`.
      final legacyURL = data?['photoUrl'];
      return legacyURL is String && legacyURL.isNotEmpty ? legacyURL : null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> deleteProfilePhoto() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        return false;
      }

      final reference = _storage.ref().child('profile_photos/${user.uid}.jpg');
      await reference.delete();
      await _firestore.collection('users').doc(user.uid).update({
        'photoURL': FieldValue.delete(),
        'photoUrl': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await user.updatePhotoURL(null);

      return true;
    } catch (_) {
      return false;
    }
  }

  static String getInitials(String name) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList(growable: false);
    if (words.isEmpty) {
      return 'U';
    }
    if (words.length == 1) {
      return words.first[0].toUpperCase();
    }
    return '${words.first[0]}${words.last[0]}'.toUpperCase();
  }

  static int getAvatarColor(String name) {
    const colors = <int>[
      0xFF1DBF73,
      0xFF446EE7,
      0xFFFF7640,
      0xFF9C27B0,
      0xFFE91E63,
      0xFF00BCD4,
      0xFF4CAF50,
      0xFFFF9800,
    ];

    return colors[name.hashCode.abs() % colors.length];
  }
}
