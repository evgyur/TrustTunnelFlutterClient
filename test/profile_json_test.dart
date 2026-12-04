import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trusttunnel/data/database/app_database.dart' show AppDatabase;
import 'package:trusttunnel/data/datasources/local_sources/auto_connect_on_launch_settings_datasource_impl.dart';
import 'package:trusttunnel/data/datasources/local_sources/routing_datasource_impl.dart';
import 'package:trusttunnel/data/datasources/local_sources/server_datasource_impl.dart';
import 'package:trusttunnel/data/model/routing_mode.dart';
import 'package:trusttunnel/data/model/server_data.dart';
import 'package:trusttunnel/di/model/dependency_factory.dart';
import 'package:trusttunnel/feature/server/servers/profile_json.dart';
import 'package:vpn_plugin/deep_link_manager.dart';

class _UnusedDecoder extends Fake implements DeepLinkManager {}

class _Servers extends ServerDataSourceImpl {
  _Servers(AppDatabase database) : super(database: database, deepLinkManager: _UnusedDecoder());

  @override
  Future<ServerData> getServerByBase64({required String base64, required String routingProfileId}) async {
    expect(base64, 'tt://?AQAB');
    return ServerData.empty(domain: 'example.org', ipAddress: '192.0.2.1', routingProfileId: routingProfileId);
  }
}

class _Dependencies extends Fake implements DependencyFactory {
  @override
  final database = AppDatabase.inMemory(NativeDatabase.memory());
  @override
  late final serverDataSource = _Servers(database);
  @override
  late final routingDataSource = RoutingDataSourceImpl(database: database);
  @override
  final AutoConnectOnLaunchSettingsDataSourceImpl autoConnectOnLaunchSettingsDataSource;

  _Dependencies(SharedPreferences preferences)
      : autoConnectOnLaunchSettingsDataSource = AutoConnectOnLaunchSettingsDataSourceImpl(preferences: preferences);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('import selects one server and persists the complete RU policy on repeated paste', () async {
    SharedPreferences.setMockInitialValues({});
    final deps = _Dependencies(await SharedPreferences.getInstance());
    addTearDown(deps.database.close);
    const source = '{"version":1,"name":"Fixture","routing":"ru-direct","endpoint":"tt://?AQAB"}';
    await importProfileJson(source, deps);
    await importProfileJson(source, deps);
    await expectLater(importProfileJson('{"version":2}', deps), throwsFormatException);

    final server = (await deps.serverDataSource.getAllServers()).single;
    expect(server.serverData.name, 'Fixture');
    expect(server.serverData.selected, isTrue);
    expect(await deps.autoConnectOnLaunchSettingsDataSource.getLastServerId(), server.id);
    final policy = (await deps.routingDataSource.getProfileById(id: server.serverData.routingProfileId)).data;
    expect(policy.defaultMode, RoutingMode.vpn);
    expect(policy.bypassRules, containsAll(['ru', 'su', 'xn--p1ai', '2.56.24.0/22']));
    expect(policy.bypassRules.length, greaterThan(10000));
    expect(policy.vpnRules, isEmpty);
  });
}
