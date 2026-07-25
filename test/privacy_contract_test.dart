import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('skill identity never reads or writes the legacy email field', () {
    final forbiddenField = <String>['user', 'Email'].join();
    final violations = <String>[];

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      if (entity.readAsStringSync().contains(forbiddenField)) {
        violations.add(entity.path);
      }
    }

    expect(violations, isEmpty);
  });

  test('profile source separates private email and review-derived ratings', () {
    final source = File('lib/user_profile_screen.dart').readAsStringSync();
    final emailAssignments =
        source
            .split('\n')
            .map((line) => line.trim())
            .where((line) => line.startsWith("'email':"))
            .toSet();

    expect(source, contains(".collection('private')"));
    expect(source, contains(".doc('account')"));
    expect(source, contains("'email': privateEmail"));
    expect(source, contains("'email': FieldValue.delete()"));
    expect(source, contains("'averageRating': FieldValue.delete()"));
    expect(source, isNot(contains("'email': user.email")));
    expect(source, isNot(contains("'averageRating': _averageRating")));
    expect(source, isNot(contains("'averageRating': 0.0")));
    expect(source, isNot(contains("'photoURL': user.photoURL")));
    expect(source, contains("collection('reviews')"));
    expect(emailAssignments, <String>{
      "'email': privateEmail,",
      "'email': FieldValue.delete(),",
    });
    expect(source, contains('final existing = snapshot.data()'));
    expect(source, contains('if (!snapshot.exists)'));
  });

  test('other public-profile writers cannot add an email field', () {
    for (final path in <String>[
      'lib/services/presence_service.dart',
      'lib/services/profile_photo_service.dart',
    ]) {
      expect(File(path).readAsStringSync(), isNot(contains("'email':")));
    }
  });

  test('offer edits synchronize their canonical request in one batch', () {
    final source = File('lib/skill_edit_screen.dart').readAsStringSync();
    final offerBranchStart = source.indexOf("if (identity.type == 'offer')");
    final successBranchStart = source.indexOf('if (mounted)', offerBranchStart);

    expect(source, contains('SkillDocumentIdentity.fromDocument'));
    expect(offerBranchStart, greaterThanOrEqualTo(0));
    expect(successBranchStart, greaterThan(offerBranchStart));

    final writeBranch = source.substring(offerBranchStart, successBranchStart);
    expect(writeBranch, contains('final batch = _firestore.batch()'));
    expect(writeBranch, contains('batch.update(skillReference, updateData)'));
    expect(writeBranch, contains('batch.update(companionReference'));
    expect(writeBranch, contains("'exchangeSkill': updateData['title']"));
    expect(
      writeBranch,
      contains("'exchangeDescription': updateData['description']"),
    );
    expect(writeBranch, contains("'exchangeCategory': updateData['category']"));
    expect(writeBranch, contains("'updatedAt': updatedAt"));
    expect(writeBranch, contains('await batch.commit()'));
    expect(writeBranch, contains('await skillReference.update(updateData)'));
  });
}
