import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:trusttunnel/common/utils/routing_profile_utils.dart';
import 'package:trusttunnel/common/utils/server_name_utils.dart';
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
  final server = await deps.database.transaction(() async {
    final profiles = await routing.getAllProfiles();
    final existing = profiles.where((p) =>
        p.data.defaultMode == RoutingMode.vpn && p.data.vpnRules.isEmpty && listEquals(p.data.bypassRules, rules)).firstOrNull;
    final policy = RoutingProfileData(
      name: RoutingProfileName.custom(_availableName('RU direct', profiles.map((p) => p.data.name.value))),
      defaultMode: RoutingMode.vpn,
      bypassRules: rules,
      vpnRules: const [],
    );
    final profileId = existing?.id ?? (await routing.addNewProfile(policy)).id;
    final data = decoded.copyWith(name: name, routingProfileId: profileId);
    final configured = await servers.getAllServers();
    final matches = configured.where((s) => s.serverData.copyWith(name: name, selected: false) == data);
    final server = matches.firstOrNull ?? await servers.addNewServer(
      request: data.copyWith(name: _availableName(name, configured.map((s) => s.serverData.name))),
    );
    await servers.setSelectedServerId(id: server.id);
    return server;
  });
  await deps.autoConnectOnLaunchSettingsDataSource.setLastServerId(server.id);
  return server.serverData.name;
}

String _availableName(String name, Iterable<String> names) => ServerNameUtils.findAvailable(
  baseName: name,
  otherNames: names,
  numberedName: (base, number) => '$base ($number)',
);
