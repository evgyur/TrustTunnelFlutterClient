import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:trusttunnel/common/utils/routing_profile_utils.dart';
import 'package:trusttunnel/data/model/routing_mode.dart';
import 'package:trusttunnel/data/model/routing_profile_data.dart';
import 'package:trusttunnel/di/model/dependency_factory.dart';
import 'package:trusttunnel/feature/routing/routing_details/model/routing_profile_name.dart';

/// Import an endpoint together with the routing policy it needs.
Future<String> importProfileJson(String source, DependencyFactory deps) async {
  final json = jsonDecode(source);
  if (json is! Map<String, dynamic> ||
      json['version'] != 1 ||
      json['routing'] != 'ru-direct' ||
      json['name'] is! String ||
      json['endpoint'] is! String) {
    throw const FormatException('Unknown profile format');
  }
  final name = (json['name'] as String).trim();
  final endpoint = json['endpoint'] as String;
  if (name.isEmpty || name.length > 128 || !RegExp(r'^tt://\?[A-Za-z0-9_+/=-]+$').hasMatch(endpoint)) {
    throw const FormatException('Invalid endpoint or name');
  }

  final servers = deps.serverDataSource;
  final routing = deps.routingDataSource;
  final decoded = await servers.getServerByBase64(
    base64: endpoint,
    routingProfileId: RoutingProfileUtils.defaultRoutingProfileId,
  );
  final rules = const LineSplitter().convert(await rootBundle.loadString('assets/routing/ru.txt'));
  final policy = RoutingProfileData(
    name: RoutingProfileName.custom('RU direct'),
    defaultMode: RoutingMode.vpn,
    bypassRules: rules,
    vpnRules: const [],
  );

  final id = await deps.database.transaction(() async {
    final profiles = await routing.getAllProfiles();
    final existing = profiles.where((p) => p.data == policy).firstOrNull;
    final profileId = existing?.id ?? (await routing.addNewProfile(policy)).id;
    final data = decoded.copyWith(name: name, routingProfileId: profileId);
    final matches = (await servers.getAllServers()).where((s) => s.serverData.copyWith(selected: false) == data);
    final server = matches.firstOrNull ?? await servers.addNewServer(request: data);
    await servers.setSelectedServerId(id: server.id);
    return server.id;
  });
  await deps.autoConnectOnLaunchSettingsDataSource.setLastServerId(id);
  return name;
}
