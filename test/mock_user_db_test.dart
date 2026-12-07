import 'dart:io';
import 'package:flutter_english_reader/model/models/user_model.dart';
import 'package:flutter_english_reader/services/db_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test(
    'email registration and password login persist across reopening',
    () async {
      final dir = await Directory.systemTemp.createTemp('mock_user');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/users.db';
      final manager = DBManager.forTesting(
        factory: databaseFactoryFfi,
        path: path,
      );
      final user = await manager.registerUser(
        email: ' TEST@Example.com ',
        password: 'password123',
        userName: ' Frank ',
      );
      expect(user.email, 'test@example.com');
      expect(user.userName, 'Frank');
      expect(user.isVerified, isFalse);
      expect(user.lastLoginAt, isNull);
      expect(UserModel.fromJson(user.toJson()).userId, user.userId);
      final legacy = UserModel.fromJson({
        'userId': 'old',
        'userName': 'Old',
        'email': 'old@example.com',
        'varified': true,
      });
      expect(legacy.isVerified, isTrue);
      await expectLater(
        manager.registerUser(
          email: 'test@example.COM',
          password: 'different123',
          userName: 'Other',
        ),
        throwsStateError,
      );
      await expectLater(
        manager.loginUser(email: user.email, password: 'wrong'),
        throwsStateError,
      );
      var connection = await databaseFactoryFfi.openDatabase(path);
      final row = (await connection.query('users')).single;
      expect(row['password_hash'], isNot('password123'));
      expect(row['password_salt'], isNotEmpty);
      await connection.close();
      final reopened = DBManager.forTesting(
        factory: databaseFactoryFfi,
        path: path,
      );
      final loggedIn = await reopened.loginUser(
        email: 'TEST@example.com',
        password: 'password123',
      );
      expect(loggedIn.userId, user.userId);
      expect(loggedIn.lastLoginAt, isNotNull);
      expect((await reopened.getUserById(user.userId))!.email, user.email);
      expect((await reopened.getUserByEmail(user.email))!.userId, user.userId);
      expect(await reopened.getUserByEmail('missing@example.com'), isNull);
      expect(loggedIn.toJson().keys, isNot(contains('password_hash')));
      connection = await databaseFactoryFfi.openDatabase(path);
      await connection.close();
    },
  );
}
