import 'dart:io';

import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/services/database/database_constants.dart';
import 'package:copramis_tool/app/core/services/database/database_migrations.dart';
import 'package:copramis_tool/app/core/services/database/database_service.dart';
import 'package:copramis_tool/app/core/services/database/local_account_workspace_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDirectory;
  late DatabaseService databaseService;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp(
      'copramis_account_workspace_',
    );
    databaseService = DatabaseService.forTesting(
      databaseDirectory: tempDirectory.path,
    );
  });

  tearDown(() async {
    await databaseService.deactivateWorkspace();
    if (await tempDirectory.exists()) {
      await tempDirectory.delete(recursive: true);
    }
  });

  String workspace(
    String userId, {
    Environment environment = Environment.development,
    String realm = 'portal',
  }) {
    return LocalAccountWorkspaceService.workspaceIdFor(
      userId: userId,
      realm: realm,
      environment: environment,
    );
  }

  test('database access fails closed without an active account', () async {
    await expectLater(databaseService.database, throwsA(isA<StateError>()));
  });

  test('workspace IDs are opaque and include user, realm, and environment', () {
    final demoPortal = workspace('user-a');
    final livePortal = workspace('user-a', environment: Environment.production);
    final demoBackoffice = workspace('user-a', realm: 'backoffice');
    final otherUser = workspace('user-b');

    expect(demoPortal, matches(RegExp(r'^[a-f0-9]{64}$')));
    expect(demoPortal, isNot(contains('user-a')));
    expect({demoPortal, livePortal, demoBackoffice, otherUser}, hasLength(4));
  });

  test('grower, stock, and reference rows are isolated per account', () async {
    final userA = workspace('user-a');
    final userB = workspace('user-b');

    await databaseService.activateWorkspace(userA);
    final dbA = await databaseService.database;
    await dbA.insert(DbConstants.growerRegistrations, {
      'local_id': 'grower-a',
      'first_name': 'Agent A record',
      'sync_status': SyncStatus.pending,
    });
    await dbA.insert(DbConstants.stockEventCategories, {
      'category': 'TEST',
      'category_name': 'Test',
    });
    await dbA.insert(DbConstants.stockEventTypes, {
      'id': 'event-a',
      'event_code': 'EA',
      'event_name': 'Event A',
      'category': 'TEST',
    });
    await dbA.insert(DbConstants.stockEventSubmissions, {
      'submission_id': 'submission-a',
      'event_type_id': 'event-a',
      'event_code': 'EA',
      'event_date': '2026-08-13',
      'sync_status': SyncStatus.pending,
    });

    await databaseService.activateWorkspace(userB);
    final dbB = await databaseService.database;
    expect(
      Sqflite.firstIntValue(
        await dbB.rawQuery(
          'SELECT COUNT(*) FROM ${DbConstants.growerRegistrations}',
        ),
      ),
      0,
    );
    expect(
      Sqflite.firstIntValue(
        await dbB.rawQuery(
          'SELECT COUNT(*) FROM ${DbConstants.stockEventSubmissions}',
        ),
      ),
      0,
    );
    expect(
      Sqflite.firstIntValue(
        await dbB.rawQuery(
          'SELECT COUNT(*) FROM ${DbConstants.stockEventTypes}',
        ),
      ),
      0,
    );

    await dbB.insert(DbConstants.growerRegistrations, {
      'local_id': 'grower-b',
      'first_name': 'Agent B record',
      'sync_status': SyncStatus.pending,
    });

    await databaseService.activateWorkspace(userA);
    final reopenedA = await databaseService.database;
    final names = await reopenedA.query(
      DbConstants.growerRegistrations,
      columns: ['first_name'],
    );
    expect(names, [
      {'first_name': 'Agent A record'},
    ]);
    expect(
      Sqflite.firstIntValue(
        await reopenedA.rawQuery(
          'SELECT COUNT(*) FROM ${DbConstants.stockEventSubmissions}',
        ),
      ),
      1,
    );
  });

  test('verified upgrade imports the legacy shared database', () async {
    final legacyPath = join(tempDirectory.path, DbConstants.dbName);
    final legacyDatabase = await openDatabase(
      legacyPath,
      version: DbConstants.dbVersion,
      onCreate: DatabaseMigrations.onCreate,
      onUpgrade: DatabaseMigrations.onUpgrade,
    );
    await legacyDatabase.insert(DbConstants.growerRegistrations, {
      'local_id': 'legacy-grower',
      'first_name': 'Legacy owner',
      'sync_status': SyncStatus.pending,
    });
    await legacyDatabase.close();

    final userA = workspace('verified-legacy-owner');
    await databaseService.activateWorkspace(userA, migrateLegacyDatabase: true);

    final imported = await (await databaseService.database).query(
      DbConstants.growerRegistrations,
      where: 'local_id = ?',
      whereArgs: ['legacy-grower'],
    );
    expect(imported, hasLength(1));
    expect(
      await File(
        join(
          tempDirectory.path,
          DatabaseService.databaseNameForWorkspace(userA),
        ),
      ).exists(),
      isTrue,
    );
  });

  test(
    'interactive login does not claim an unverified legacy database',
    () async {
      final legacyPath = join(tempDirectory.path, DbConstants.dbName);
      final legacyDatabase = await openDatabase(
        legacyPath,
        version: DbConstants.dbVersion,
        onCreate: DatabaseMigrations.onCreate,
        onUpgrade: DatabaseMigrations.onUpgrade,
      );
      await legacyDatabase.insert(DbConstants.growerRegistrations, {
        'local_id': 'unverified-legacy-grower',
        'sync_status': SyncStatus.pending,
      });
      await legacyDatabase.close();

      await databaseService.activateWorkspace(workspace('next-login'));
      final count = Sqflite.firstIntValue(
        await (await databaseService.database).rawQuery(
          'SELECT COUNT(*) FROM ${DbConstants.growerRegistrations}',
        ),
      );

      expect(count, 0);
      expect(await File(legacyPath).exists(), isTrue);
    },
  );
}
